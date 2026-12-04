"""Adapter from the Open-Meteo Marine and Forecast APIs to MarineGo's provider-independent `Forecast`.

Waves come from the Marine API (MFWAM) and wind, rain, visibility and temperature from the Forecast API (ECMWF
IFS), the models the MarineGo AI classifier was trained on. The two use different model grids, so each grid cell is
kept with its distance from the marina. Times are requested as Unix seconds (UTC).

Licence: Open-Meteo data are CC BY 4.0 and must be credited next to where they are shown. The free API is for
non-commercial use (fewer than 10,000 calls a day); a commercial deployment needs an Open-Meteo API subscription.
"""

import math
from datetime import UTC, datetime
from itertools import pairwise
from typing import Any

import httpx

from app.weather_provider import Forecast, ForecastLocation, GridPoint, WeatherProviderError, distance_km

MARINE_URL = "https://marine-api.open-meteo.com/v1/marine"
FORECAST_URL = "https://api.open-meteo.com/v1/forecast"
ATTRIBUTION = "Weather data by Open-Meteo.com (CC BY 4.0), https://open-meteo.com/"

# Open-Meteo variable -> (MarineGo field, unit Open-Meteo must report). A variable in another unit is dropped
# rather than guessed at.
MARINE_VARIABLES = {
    "wave_height": ("wave_height_m", "m"),
    "wave_direction": ("wave_direction_deg", "°"),
    "wave_period": ("wave_period_s", "s"),
}
ATMOSPHERE_VARIABLES = {
    "wind_speed_10m": ("wind_speed_kmh", "km/h"),
    "wind_gusts_10m": ("wind_gusts_kmh", "km/h"),
    "wind_direction_10m": ("wind_direction_deg", "°"),
    "precipitation": ("precipitation_mm", "mm"),
    "visibility": ("visibility_m", "m"),
    "temperature_2m": ("temperature_c", "°C"),
}
DIRECTION_FIELDS = {"wind_direction_deg", "wave_direction_deg"}
SIGNED_FIELDS = {"temperature_c"}
MARINE_MODEL = "meteofrance_wave"
ATMOSPHERE_MODEL = "ecmwf_ifs"
HOUR_SECONDS = 3600

Variables = dict[str, tuple[str, str]]


class OpenMeteoWeatherAdapter:
    def __init__(self, client: httpx.Client, forecast_days: int = 7, max_attempts: int = 2) -> None:
        self._client = client
        self.forecast_days = forecast_days
        self._max_attempts = max_attempts

    def fetch_forecast(self, location: ForecastLocation) -> Forecast:
        # Over-sea grid cells for both APIs: the trip is on the water, and land cells understate coastal wind.
        common = {
            "latitude": location.latitude,
            "longitude": location.longitude,
            "timeformat": "unixtime",
            "timezone": "GMT",
            "forecast_days": self.forecast_days,
            "cell_selection": "sea",
        }
        marine = self._get(MARINE_URL, {**common, "models": MARINE_MODEL, "hourly": ",".join(MARINE_VARIABLES)})
        atmosphere = self._get(
            FORECAST_URL,
            {
                **common,
                "models": ATMOSPHERE_MODEL,
                "hourly": ",".join(ATMOSPHERE_VARIABLES),
                "wind_speed_unit": "kmh",
                "precipitation_unit": "mm",
                "temperature_unit": "celsius",
            },
        )
        rows = _parse_hourly(marine, MARINE_VARIABLES)
        for time, values in _parse_hourly(atmosphere, ATMOSPHERE_VARIABLES).items():
            rows.setdefault(time, {}).update(values)
        return Forecast(
            provider="Open-Meteo",
            attribution=ATTRIBUTION,
            retrieved_at=datetime.now(UTC),
            marine_grid=_grid_point(marine, location),
            atmosphere_grid=_grid_point(atmosphere, location),
            hours=[{"time": time, **values} for time, values in sorted(rows.items())],
        )

    def _get(self, url: str, params: dict[str, Any]) -> dict[str, Any]:
        """One GET with a bounded number of attempts. Only network errors and 5xx responses are retried."""
        failure: Exception | None = None
        for _ in range(self._max_attempts):
            try:
                response = self._client.get(url, params=params)
            except httpx.HTTPError as error:
                failure = error
                continue
            if response.status_code < 500:
                break
            failure = WeatherProviderError(f"{url} returned HTTP {response.status_code}")
        else:
            raise WeatherProviderError(f"{url} unavailable: {failure}") from failure
        body = _json_object(response)
        if response.status_code != 200:
            reason = body.get("reason", "no reason given")
            raise WeatherProviderError(f"{url} returned HTTP {response.status_code}: {reason}")
        return body


def _json_object(response: httpx.Response) -> dict[str, Any]:
    try:
        body = response.json()
    except ValueError as error:
        raise WeatherProviderError(f"{response.request.url.host} returned invalid JSON") from error
    if not isinstance(body, dict):
        raise WeatherProviderError(f"{response.request.url.host} returned an unexpected JSON value")
    return body


def _parse_times(hourly: dict[str, Any]) -> list[datetime]:
    times = hourly.get("time")
    if (
        not isinstance(times, list)
        or not times
        or not all(type(t) is int and t % HOUR_SECONDS == 0 for t in times)
        or any(later - earlier != HOUR_SECONDS for earlier, later in pairwise(times))
    ):
        raise WeatherProviderError("Hourly times are missing or not consecutive whole hours")
    try:
        return [datetime.fromtimestamp(t, UTC) for t in times]
    except (OverflowError, OSError, ValueError) as error:
        raise WeatherProviderError("Hourly times are out of range") from error


def _parse_hourly(body: dict[str, Any], variables: Variables) -> dict[datetime, dict[str, float | None]]:
    hourly = body.get("hourly")
    if not isinstance(hourly, dict):
        raise WeatherProviderError("Response has no hourly data")
    times = _parse_times(hourly)
    units = body.get("hourly_units") if isinstance(body.get("hourly_units"), dict) else {}
    rows: dict[datetime, dict[str, float | None]] = {time: {} for time in times}
    for variable, (field, unit) in variables.items():
        values = hourly.get(variable)
        # A series of the wrong length cannot be aligned to the hours, so the whole variable counts as missing.
        if not isinstance(values, list) or len(values) != len(times) or units.get(variable) != unit:
            continue
        for time, value in zip(times, values, strict=True):
            rows[time][field] = _measurement(value, field)
    return rows


def _measurement(value: object, field: str) -> float | None:
    if isinstance(value, bool) or not isinstance(value, int | float) or not math.isfinite(value):
        return None
    if value < 0 and field not in SIGNED_FIELDS:
        return None
    if field in DIRECTION_FIELDS and value > 360:
        return None
    return float(value)


def _grid_point(body: dict[str, Any], location: ForecastLocation) -> GridPoint:
    latitude, longitude = body.get("latitude"), body.get("longitude")
    if type(latitude) not in (int, float) or type(longitude) not in (int, float):
        raise WeatherProviderError("Response has no grid coordinates")
    return GridPoint(
        latitude=latitude,
        longitude=longitude,
        distance_km=round(distance_km(location.latitude, location.longitude, latitude, longitude), 1),
    )
