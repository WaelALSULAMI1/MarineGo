"""Marine weather assessment of a trip departure (Issue #10, Phase A).

Cache-aside with a three-hour TTL. A request first reads the cached forecast of the trip's forecast location from
PostgreSQL. The provider is called only when that copy is missing, older than the TTL, or does not reach the trip's
hours (and a new forecast would). The new forecast is stored for the next request. Nothing refreshes forecasts in the
background, and an expired copy only means it is downloaded again, not that the provider has issued a newer one.

If the provider fails, a cached forecast up to `STALE_LIMIT` old is still used, marked `stale`; otherwise the result
is UNKNOWN with status WEATHER_UNAVAILABLE. Assessments are decision support only: they never change bookings,
listings or approvals.
"""

import logging
import ssl
import threading
from collections.abc import Callable, Iterator, Sequence
from dataclasses import dataclass
from datetime import UTC, date, datetime, time, timedelta
from functools import lru_cache
from typing import Annotated, Any, Literal

import httpx
import psycopg
from fastapi import Depends
from psycopg.types.json import Jsonb
from pydantic import BaseModel, ValidationError

from app import trips
from app.bookings import SAUDI_TIME, TripNotFound, booking_window, departure_times, utc_now
from app.config import Settings, get_settings
from app.marine_risk import HOUR, Coverage, Factor, MarineRiskEngine, Notice, Risk, TimeWindow, hourly_times
from app.open_meteo import OpenMeteoWeatherAdapter
from app.weather_provider import (
    Forecast,
    ForecastLocation,
    GridPoint,
    HourlyConditions,
    WeatherProvider,
    WeatherProviderError,
)

logger = logging.getLogger(__name__)

DEFAULT_CACHE_TTL = timedelta(hours=3)
# Beyond this age a stale forecast is no longer shown even when the provider is down.
STALE_LIMIT = timedelta(hours=24)

# Forecast points for marinas whose coordinates were verified (docs/marina-locations.md), keyed by the listing's
# Google Maps link without its query string. Marina names typed by owners are never matched loosely: a listing with
# any other link, or none, gets LOCATION_UNAVAILABLE.
FORECAST_LOCATIONS: dict[str, ForecastLocation] = {
    "https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8": ForecastLocation(
        "red_sea_marina_north_obhur", "Red Sea Marina, North Obhur, Jeddah", 21.72466, 39.10533
    ),
    "https://maps.app.goo.gl/yZduoYxR5MpdB4r48": ForecastLocation(
        "al_budai_marina_south_corniche", "Al Budai Marina, South Corniche, Jeddah", 21.27109, 39.12139
    ),
}

Status = Literal["ASSESSED", "LOCATION_UNAVAILABLE", "FORECAST_UNAVAILABLE", "WEATHER_UNAVAILABLE"]
STATUS_REASONS: dict[Status, str] = {
    "LOCATION_UNAVAILABLE": "No verified forecast coordinates are recorded for this trip's departure marina.",
    "FORECAST_UNAVAILABLE": "The selected date is beyond the period the weather forecast currently covers.",
    "WEATHER_UNAVAILABLE": "The weather provider could not be reached and no usable forecast is cached. "
    "Try again later.",
}
GENERAL_LIMITATIONS = (
    Notice(
        code="DECISION_SUPPORT_ONLY",
        message="Prototype decision support, not an official maritime safety rating or sailing permission. "
        "Lower risk does not mean safe. Official weather warnings were not checked; follow official warnings, "
        "the authorities and the boat's captain.",
    ),
    Notice(
        code="FORECAST_NOT_OBSERVATION",
        message="These are model forecasts, not observed real-time conditions.",
    ),
    Notice(
        code="NO_BOOKING_EFFECT",
        message="This assessment does not change, cancel or block any booking.",
    ),
)
WINDOWS_LIMITATION = Notice(
    code="WEATHER_INSIGHT_ONLY",
    message="Time-of-day comparisons describe forecast weather only. The trip departs at its scheduled time; "
    "they are not alternative departures or booking availability.",
)


class InvalidWeatherDate(ValueError):
    """422: the date is in the past or after the booking window."""


class ForecastLocationInfo(BaseModel):
    key: str
    name: str
    latitude: float
    longitude: float
    basis: Literal["departure_marina"] = "departure_marina"
    marine_grid: GridPoint | None = None
    atmosphere_grid: GridPoint | None = None


class WeatherReport(BaseModel):
    """Fields shared by every weather response. Times are UTC."""

    listing_id: int
    requested_date: date
    departure_at: datetime
    return_at: datetime
    status: Status
    retryable: bool
    forecast_location: ForecastLocationInfo | None
    provider: str | None
    source_attribution: str | None
    retrieved_at: datetime | None
    stale: bool
    forecast_available_until: datetime | None
    assessed_at: datetime
    limitations: list[Notice]


class WeatherAssessment(WeatherReport):
    overall_risk: Risk
    factors: list[Factor]
    reasons: list[Notice]
    missing_variables: list[str]
    forecast_coverage: Coverage
    measurements: list[HourlyConditions]


class TimeWindowComparison(WeatherReport):
    windows: list[TimeWindow]
    differences: list[Notice]


def forecast_location_for(maps_url: str | None) -> ForecastLocation | None:
    return None if maps_url is None else FORECAST_LOCATIONS.get(maps_url.split("?", 1)[0])


# --- Cache storage ---------------------------------------------------------------------------------

SAVE_FORECAST = """
    INSERT INTO weather_forecasts (location_key, retrieved_at, last_hour, forecast)
    VALUES (%s, %s, %s, %s)
    ON CONFLICT (location_key) DO UPDATE
    SET retrieved_at = EXCLUDED.retrieved_at, last_hour = EXCLUDED.last_hour, forecast = EXCLUDED.forecast
    WHERE weather_forecasts.retrieved_at < EXCLUDED.retrieved_at
"""


def load_cached_forecast(connection: psycopg.Connection, location_key: str) -> Forecast | None:
    query = "SELECT forecast FROM weather_forecasts WHERE location_key = %s"
    row = connection.execute(query, (location_key,)).fetchone()
    if row is None:
        return None
    try:
        return Forecast.model_validate(row[0])
    except ValidationError:
        logger.warning("Ignoring unreadable cached forecast for %s", location_key)
        return None


def save_cached_forecast(connection: psycopg.Connection, location_key: str, forecast: Forecast) -> None:
    connection.execute(
        SAVE_FORECAST,
        (location_key, forecast.retrieved_at, forecast.hours[-1].time, Jsonb(forecast.model_dump(mode="json"))),
    )
    # One row per location, replaced on refresh; rows whose forecast has fully passed are dropped here.
    connection.execute("DELETE FROM weather_forecasts WHERE last_hour < now() - interval '1 day'")


# Single-flight per forecast location within this process: concurrent requests wait for the one fetch in progress,
# then read what it stored. Only the HTTP call and one upsert run under the lock, never a database transaction.
# Separate worker processes each fetch at most once per location per TTL.
_fetch_locks: dict[str, threading.Lock] = {}
_fetch_locks_guard = threading.Lock()


def _fetch_lock(location_key: str) -> threading.Lock:
    with _fetch_locks_guard:
        return _fetch_locks.setdefault(location_key, threading.Lock())


# --- Service ---------------------------------------------------------------------------------------


@dataclass(frozen=True)
class _Retrieved:
    forecast: Forecast | None
    provider_failed: bool


@dataclass(frozen=True)
class _Context:
    listing_id: int
    day: date
    departure_at: datetime
    return_at: datetime
    location: ForecastLocation | None
    retrieved: _Retrieved
    now: datetime

    @property
    def hours(self) -> list[HourlyConditions]:
        return self.retrieved.forecast.hours if self.retrieved.forecast else []


class WeatherAssessmentService:
    """Weather assessments for the API, and later for the trip concierge, from one cached forecast per location."""

    def __init__(
        self,
        provider: WeatherProvider,
        engine: MarineRiskEngine | None = None,
        cache_ttl: timedelta = DEFAULT_CACHE_TTL,
        clock: Callable[[], datetime] = utc_now,
    ) -> None:
        self._provider = provider
        self._engine = engine or MarineRiskEngine()
        self._cache_ttl = cache_ttl
        self._clock = clock

    def assess_trip(self, connection: psycopg.Connection, trip_id: int, day: date) -> WeatherAssessment:
        """The most adverse forecast conditions from departure to return on `day`."""
        context = self._context(connection, trip_id, day)
        expected = hourly_times(context.departure_at, context.return_at)
        status = self._status(context, expected)
        result = self._engine.assess(context.hours, expected)
        reasons = result.reasons if status == "ASSESSED" else [Notice(code=status, message=STATUS_REASONS[status])]
        wanted = set(expected)
        return WeatherAssessment(
            **self._report(context, status),
            overall_risk=result.overall_risk,
            factors=result.factors,
            reasons=reasons,
            missing_variables=result.missing_variables,
            forecast_coverage=result.coverage,
            measurements=[hour for hour in context.hours if hour.time in wanted],
        )

    def compare_time_windows(self, connection: psycopg.Connection, trip_id: int, day: date) -> TimeWindowComparison:
        context = self._context(connection, trip_id, day)
        windows, differences = self._engine.compare_windows(
            context.hours, day, context.departure_at, context.return_at
        )
        start = datetime.combine(day, time(), SAUDI_TIME)
        status = self._status(context, hourly_times(start, start + 24 * HOUR - HOUR))
        report = self._report(context, status)
        report["limitations"].append(WINDOWS_LIMITATION)
        return TimeWindowComparison(**report, windows=windows, differences=differences)

    def _context(self, connection: psycopg.Connection, trip_id: int, day: date) -> _Context:
        trip = trips.get_trip(connection, trip_id)
        if trip is None:
            raise TripNotFound
        now = self._clock()
        today = now.astimezone(SAUDI_TIME).date()
        last = booking_window(now).last
        if not today <= day <= last:
            raise InvalidWeatherDate(f"Choose a date between {today.isoformat()} and {last.isoformat()}")
        departure_at, return_at = departure_times(day, trip.start_time, trip.end_time)
        location = forecast_location_for(trip.marina_maps_url)
        retrieved = (
            self._forecast_for(connection, location, hourly_times(departure_at, return_at), now)
            if location
            else _Retrieved(None, provider_failed=False)
        )
        return _Context(trip.id, day, departure_at, return_at, location, retrieved, now)

    def _forecast_for(
        self, connection: psycopg.Connection, location: ForecastLocation, expected: Sequence[datetime], now: datetime
    ) -> _Retrieved:
        cached = load_cached_forecast(connection, location.key)
        if self._can_serve(cached, expected, now):
            return _Retrieved(cached, provider_failed=False)
        with _fetch_lock(location.key):
            # Another request may have refreshed the cache while this one waited.
            cached = load_cached_forecast(connection, location.key)
            if self._can_serve(cached, expected, now):
                return _Retrieved(cached, provider_failed=False)
            try:
                fresh = self._provider.fetch_forecast(location)
            except WeatherProviderError as error:
                logger.warning("Weather forecast for %s unavailable: %s", location.key, error)
                usable = cached is not None and now - cached.retrieved_at <= STALE_LIMIT
                return _Retrieved(cached if usable else None, provider_failed=True)
            save_cached_forecast(connection, location.key, fresh)
            return _Retrieved(fresh, provider_failed=False)

    def _can_serve(self, cached: Forecast | None, expected: Sequence[datetime], now: datetime) -> bool:
        if cached is None or self._is_stale(cached, now):
            return False
        covered = set(expected) <= {hour.time for hour in cached.hours}
        # A fresh copy that misses hours beyond the provider's horizon is kept: fetching again cannot add them.
        today_utc = now.astimezone(UTC).replace(hour=0, minute=0, second=0, microsecond=0)
        fetchable_until = today_utc + timedelta(days=self._provider.forecast_days) - HOUR
        return covered or expected[-1] > fetchable_until

    def _is_stale(self, forecast: Forecast, now: datetime) -> bool:
        return now - forecast.retrieved_at >= self._cache_ttl

    def _status(self, context: _Context, expected: Sequence[datetime]) -> Status:
        if context.location is None:
            return "LOCATION_UNAVAILABLE"
        if context.retrieved.forecast is None:
            return "WEATHER_UNAVAILABLE"
        if not set(expected) & {hour.time for hour in context.hours}:
            return "FORECAST_UNAVAILABLE"
        return "ASSESSED"

    def _report(self, context: _Context, status: Status) -> dict[str, Any]:
        forecast = context.retrieved.forecast
        stale = forecast is not None and self._is_stale(forecast, context.now)
        return {
            "listing_id": context.listing_id,
            "requested_date": context.day,
            "departure_at": context.departure_at.astimezone(UTC),
            "return_at": context.return_at.astimezone(UTC),
            "status": status,
            "retryable": context.retrieved.provider_failed,
            "forecast_location": _location_info(context.location, forecast),
            "provider": forecast.provider if forecast else None,
            "source_attribution": forecast.attribution if forecast else None,
            "retrieved_at": forecast.retrieved_at if forecast else None,
            "stale": stale,
            "forecast_available_until": forecast.hours[-1].time if forecast else None,
            "assessed_at": context.now,
            "limitations": self._limitations(context, forecast, stale),
        }

    def _limitations(self, context: _Context, forecast: Forecast | None, stale: bool) -> list[Notice]:
        notices = list(GENERAL_LIMITATIONS)
        if context.location is not None and forecast is not None:
            notices.append(
                Notice(
                    code="MARINA_AREA_FORECAST",
                    message=f"Forecast for the area of {context.location.name}, the departure marina. The model grid "
                    f"points are {forecast.marine_grid.distance_km:g} km (waves) and "
                    f"{forecast.atmosphere_grid.distance_km:g} km (wind and weather) away. Conditions along the route "
                    "and further offshore may differ.",
                )
            )
        if stale and forecast is not None:
            notices.append(
                Notice(
                    code="STALE_FORECAST",
                    message="The weather provider could not be reached. This forecast was retrieved at "
                    f"{forecast.retrieved_at.isoformat()} and is older than the "
                    f"{self._cache_ttl.total_seconds() / 3600:g}-hour refresh period.",
                )
            )
        elif context.retrieved.provider_failed and forecast is not None:
            notices.append(
                Notice(
                    code="PROVIDER_UNAVAILABLE",
                    message="The weather provider could not be reached to extend the cached forecast.",
                )
            )
        return notices


def _location_info(location: ForecastLocation | None, forecast: Forecast | None) -> ForecastLocationInfo | None:
    if location is None:
        return None
    return ForecastLocationInfo(
        key=location.key,
        name=location.name,
        latitude=location.latitude,
        longitude=location.longitude,
        marine_grid=forecast.marine_grid if forecast else None,
        atmosphere_grid=forecast.atmosphere_grid if forecast else None,
    )


@lru_cache
def _tls_context() -> ssl.SSLContext:
    # The operating system's trust store, so HTTPS also works behind TLS-inspecting antivirus or proxies the OS
    # trusts (httpx would otherwise use only certifi's bundle).
    return ssl.create_default_context()


def get_weather_service(settings: Annotated[Settings, Depends(get_settings)]) -> Iterator[WeatherAssessmentService]:
    with httpx.Client(timeout=settings.weather_http_timeout_seconds, verify=_tls_context()) as client:
        yield WeatherAssessmentService(
            OpenMeteoWeatherAdapter(client, settings.weather_forecast_days),
            cache_ttl=timedelta(minutes=settings.weather_cache_ttl_minutes),
        )
