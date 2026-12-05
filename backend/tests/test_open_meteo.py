import json
from collections.abc import Callable
from datetime import UTC, datetime
from typing import Any

import httpx
import pytest

from app.open_meteo import FORECAST_URL, MARINE_URL, OpenMeteoWeatherAdapter
from app.weather_provider import ForecastLocation, WeatherProvider, WeatherProviderError

LOCATION = ForecastLocation("red_sea_marina", "Red Sea Marina", 21.72466, 39.10533)
START = 1796256000  # 2026-12-03T00:00Z
TIMES = [START, START + 3600, START + 7200]


def marine_body(**hourly: Any) -> dict[str, Any]:
    return {
        "latitude": 21.708336,
        "longitude": 39.125015,
        "hourly_units": {"time": "unixtime", "wave_height": "m", "wave_direction": "°", "wave_period": "s"},
        "hourly": {
            "time": TIMES,
            "wave_height": [0.5, 0.6, 0.7],
            "wave_direction": [310, 320, 330],
            "wave_period": [5.0, 5.1, 5.2],
            **hourly,
        },
    }


def forecast_body(**hourly: Any) -> dict[str, Any]:
    return {
        "latitude": 21.757467,
        "longitude": 39.046154,
        "hourly_units": {
            "time": "unixtime",
            "wind_speed_10m": "km/h",
            "wind_gusts_10m": "km/h",
            "wind_direction_10m": "°",
            "precipitation": "mm",
            "visibility": "m",
            "temperature_2m": "°C",
        },
        "hourly": {
            "time": TIMES,
            "wind_speed_10m": [12.0, 14.5, 16.0],
            "wind_gusts_10m": [20.0, 22.0, 25.0],
            "wind_direction_10m": [300, 310, 320],
            "precipitation": [0.0, 0.0, 0.2],
            "visibility": [24000.0, 23000.0, 22000.0],
            "temperature_2m": [27.5, 27.0, -0.5],
            **hourly,
        },
    }


Handler = Callable[[httpx.Request], httpx.Response]


def adapter_for(marine: Any = None, forecast: Any = None, handler: Handler | None = None) -> OpenMeteoWeatherAdapter:
    def respond(request: httpx.Request) -> httpx.Response:
        body = marine_body() if marine is None else marine
        if request.url.host == "api.open-meteo.com":
            body = forecast_body() if forecast is None else forecast
        return httpx.Response(200, json=body)

    return OpenMeteoWeatherAdapter(httpx.Client(transport=httpx.MockTransport(handler or respond)))


def test_adapter_satisfies_the_provider_interface() -> None:
    provider: WeatherProvider = adapter_for()

    assert provider.forecast_days == 7


def test_requests_each_variable_from_the_right_api() -> None:
    requests: list[httpx.Request] = []

    def handler(request: httpx.Request) -> httpx.Response:
        requests.append(request)
        marine = request.url.host == "marine-api.open-meteo.com"
        return httpx.Response(200, json=marine_body() if marine else forecast_body())

    adapter_for(handler=handler).fetch_forecast(LOCATION)

    marine, forecast = (dict(r.url.params) for r in requests)
    assert str(requests[0].url).startswith(MARINE_URL) and str(requests[1].url).startswith(FORECAST_URL)
    assert marine["hourly"] == "wave_height,wave_direction,wave_period"
    assert forecast["hourly"] == (
        "wind_speed_10m,wind_gusts_10m,wind_direction_10m,precipitation,visibility,temperature_2m"
    )
    assert (forecast["wind_speed_unit"], forecast["precipitation_unit"], forecast["temperature_unit"]) == (
        "kmh", "mm", "celsius",
    )
    # The models the AI classifier was trained on.
    assert (marine["models"], forecast["models"]) == ("meteofrance_wave", "ecmwf_ifs")
    for params in (marine, forecast):
        assert (params["latitude"], params["longitude"]) == ("21.72466", "39.10533")
        assert (params["timeformat"], params["timezone"], params["cell_selection"]) == ("unixtime", "GMT", "sea")
        assert params["forecast_days"] == "7"


def test_normalises_both_apis_into_utc_hours() -> None:
    forecast = adapter_for().fetch_forecast(LOCATION)

    first = forecast.hours[0]
    assert [hour.time for hour in forecast.hours] == [
        datetime(2026, 12, 3, h, tzinfo=UTC) for h in range(3)
    ]
    assert first.model_dump() == {
        "time": datetime(2026, 12, 3, tzinfo=UTC),
        "wind_speed_kmh": 12.0,
        "wind_gusts_kmh": 20.0,
        "wind_direction_deg": 300.0,
        "wave_height_m": 0.5,
        "wave_direction_deg": 310.0,
        "wave_period_s": 5.0,
        "precipitation_mm": 0.0,
        "visibility_m": 24000.0,
        "temperature_c": 27.5,
    }
    assert forecast.hours[2].temperature_c == -0.5
    assert forecast.provider == "Open-Meteo"
    assert "Open-Meteo.com" in forecast.attribution
    assert forecast.retrieved_at.tzinfo is not None


def test_keeps_both_grid_cells_and_their_distance_from_the_marina() -> None:
    forecast = adapter_for().fetch_forecast(LOCATION)

    assert (forecast.marine_grid.latitude, forecast.marine_grid.longitude) == (21.708336, 39.125015)
    assert forecast.marine_grid.distance_km == 2.7
    assert forecast.atmosphere_grid.distance_km == 7.1


def test_nulls_stay_missing_and_are_never_zero() -> None:
    forecast = adapter_for(marine=marine_body(wave_height=[None, 0.6, None])).fetch_forecast(LOCATION)

    assert [hour.wave_height_m for hour in forecast.hours] == [None, 0.6, None]


@pytest.mark.parametrize("bad", ["1.5", True, -1.0, float("inf"), {"value": 1}])
def test_invalid_values_become_missing(bad: Any) -> None:
    body = forecast_body(wind_speed_10m=[bad, 14.5, 16.0])
    content = json.dumps(body).replace("Infinity", "1e999")

    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.open-meteo.com":
            return httpx.Response(200, content=content, headers={"content-type": "application/json"})
        return httpx.Response(200, json=marine_body())

    forecast = adapter_for(handler=handler).fetch_forecast(LOCATION)

    assert [hour.wind_speed_kmh for hour in forecast.hours] == [None, 14.5, 16.0]


def test_directions_above_360_degrees_are_rejected() -> None:
    forecast = adapter_for(marine=marine_body(wave_direction=[361, 0, 360])).fetch_forecast(LOCATION)

    assert [hour.wave_direction_deg for hour in forecast.hours] == [None, 0.0, 360.0]


def test_a_truncated_series_is_dropped_without_shifting_other_variables() -> None:
    forecast = adapter_for(forecast=forecast_body(wind_gusts_10m=[20.0, 22.0])).fetch_forecast(LOCATION)

    assert [hour.wind_gusts_kmh for hour in forecast.hours] == [None, None, None]
    assert [hour.wind_speed_kmh for hour in forecast.hours] == [12.0, 14.5, 16.0]


def test_a_missing_variable_or_unexpected_unit_is_missing_not_guessed() -> None:
    body = forecast_body()
    del body["hourly"]["visibility"]
    body["hourly_units"]["wind_speed_10m"] = "mph"

    forecast = adapter_for(forecast=body).fetch_forecast(LOCATION)

    assert {hour.visibility_m for hour in forecast.hours} == {None}
    assert {hour.wind_speed_kmh for hour in forecast.hours} == {None}
    assert forecast.hours[0].wind_gusts_kmh == 20.0


def test_hours_from_only_one_api_keep_the_other_api_fields_empty() -> None:
    longer = {
        "time": [*TIMES, START + 10800],
        "wave_height": [0.5, 0.6, 0.7, 0.8],
        "wave_direction": [310, 320, 330, 340],
        "wave_period": [5.0, 5.1, 5.2, 5.3],
    }

    forecast = adapter_for(marine=marine_body(**longer)).fetch_forecast(LOCATION)

    last = forecast.hours[-1]
    assert len(forecast.hours) == 4
    assert (last.wave_height_m, last.wind_speed_kmh, last.visibility_m) == (0.8, None, None)


@pytest.mark.parametrize(
    "times",
    [[], [START, START + 1800], [START, START + 7200], [START + 60, START + 3660], ["2026-12-03T00:00"], None],
)
def test_malformed_times_are_rejected(times: Any) -> None:
    with pytest.raises(WeatherProviderError, match="times"):
        adapter_for(marine=marine_body(time=times)).fetch_forecast(LOCATION)


@pytest.mark.parametrize("body", [{"latitude": 1}, {"hourly": "none", "latitude": 1, "longitude": 1}, ["list"]])
def test_responses_without_usable_hourly_data_are_rejected(body: Any) -> None:
    with pytest.raises(WeatherProviderError):
        adapter_for(marine=body).fetch_forecast(LOCATION)


def test_missing_grid_coordinates_are_rejected() -> None:
    body = marine_body()
    del body["latitude"]

    with pytest.raises(WeatherProviderError, match="grid"):
        adapter_for(marine=body).fetch_forecast(LOCATION)


def test_invalid_json_is_a_provider_error() -> None:
    adapter = adapter_for(handler=lambda request: httpx.Response(200, content=b"<html>busy</html>"))

    with pytest.raises(WeatherProviderError, match="invalid JSON"):
        adapter.fetch_forecast(LOCATION)


def test_timeouts_are_retried_a_bounded_number_of_times() -> None:
    attempts = []

    def handler(request: httpx.Request) -> httpx.Response:
        attempts.append(request)
        raise httpx.ReadTimeout("slow", request=request)

    with pytest.raises(WeatherProviderError, match="unavailable"):
        adapter_for(handler=handler).fetch_forecast(LOCATION)
    assert len(attempts) == 2


def test_a_server_error_is_retried_once() -> None:
    statuses = iter([503, 200, 200])

    def handler(request: httpx.Request) -> httpx.Response:
        code = next(statuses)
        body = marine_body() if request.url.host.startswith("marine") else forecast_body()
        return httpx.Response(code, json=body if code == 200 else {"error": True})

    assert len(adapter_for(handler=handler).fetch_forecast(LOCATION).hours) == 3


def test_a_client_error_is_reported_with_the_provider_reason_and_not_retried() -> None:
    attempts = []

    def handler(request: httpx.Request) -> httpx.Response:
        attempts.append(request)
        return httpx.Response(400, json={"error": True, "reason": "Latitude must be in range of -90 to 90°."})

    with pytest.raises(WeatherProviderError, match="HTTP 400: Latitude must be in range"):
        adapter_for(handler=handler).fetch_forecast(LOCATION)
    assert len(attempts) == 1


def test_rate_limiting_is_not_retried() -> None:
    attempts = []

    def handler(request: httpx.Request) -> httpx.Response:
        attempts.append(request)
        return httpx.Response(429, json={"error": True, "reason": "Too many requests"})

    with pytest.raises(WeatherProviderError, match="429"):
        adapter_for(handler=handler).fetch_forecast(LOCATION)
    assert len(attempts) == 1


@pytest.mark.parametrize(("latitude", "longitude"), [(91, 39), (-91, 39), (21, 181), (21, -181)])
def test_invalid_coordinates_are_refused_before_any_request(latitude: float, longitude: float) -> None:
    with pytest.raises(ValueError, match="Invalid coordinates"):
        ForecastLocation("bad", "Bad", latitude, longitude)
