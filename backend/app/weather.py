"""Marine weather assessment of a trip departure (Issue #10).

Cache-aside with a three-hour TTL. A request first reads the cached forecast of the trip's forecast location from
PostgreSQL. The provider is called only when that copy is missing, older than the TTL, or does not reach the trip's
hours (and a new forecast would). The new forecast is stored for the next request. Nothing refreshes forecasts in the
background, and an expired copy only means it is downloaded again, not that the provider has issued a newer one.

If the provider fails, a cached forecast up to `STALE_LIMIT` old is still used, marked `stale`; otherwise the result
is UNKNOWN with status WEATHER_UNAVAILABLE.

The risk level comes only from the MarineGo AI service (`app.marine_ai`). It is asked only when every trip hour has
wind, gusts and waves; otherwise, or when the service fails, the result is UNKNOWN. The forecast is returned either
way. Assessments are decision support only: they never change bookings, listings or approvals.
"""

import logging
import ssl
import threading
from collections.abc import Callable, Iterator, Sequence
from dataclasses import dataclass
from datetime import UTC, date, datetime, timedelta
from functools import lru_cache
from typing import Annotated, Any, Literal

import httpx
import psycopg
from fastapi import Depends
from psycopg.types.json import Jsonb
from pydantic import BaseModel, ValidationError, computed_field

from app import trips
from app.bookings import SAUDI_TIME, TripNotFound, booking_window, departure_times, utc_now
from app.config import Settings, get_settings
from app.marine_ai import AiAssessment, Language, MarineAi, MarineAiClient, MarineAiUnavailable, Risk
from app.open_meteo import OpenMeteoWeatherAdapter
from app.weather_provider import (
    MEASUREMENT_UNITS,
    Forecast,
    ForecastLocation,
    GridPoint,
    HourlyConditions,
    WeatherProvider,
    WeatherProviderError,
    distance_km,
)

logger = logging.getLogger(__name__)

HOUR = timedelta(hours=1)
DEFAULT_CACHE_TTL = timedelta(hours=3)
# Beyond this age a stale forecast is no longer shown even when the provider is down.
STALE_LIMIT = timedelta(hours=24)

# The AI classifier needs these in every trip hour.
ESSENTIAL_VARIABLES = ("wind_speed_kmh", "wind_gusts_kmh", "wave_height_m")

LocationBasis = Literal["exact_marina", "nearby_marina"]


class Notice(BaseModel):
    """A stable `code` for the app to translate, and an English `message`."""

    code: str
    message: str


class Coverage(BaseModel):
    hours_expected: int
    hours_with_forecast: int

    @computed_field
    @property
    def complete(self) -> bool:
        return self.hours_expected > 0 and self.hours_with_forecast == self.hours_expected


def hourly_times(start: datetime, end: datetime) -> list[datetime]:
    """Whole UTC hours from the hour containing `start` to the first whole hour at or after `end`, inclusive."""
    times = [start.astimezone(UTC).replace(minute=0, second=0, microsecond=0)]
    while times[-1] < end:
        times.append(times[-1] + HOUR)
    return times


@dataclass(frozen=True)
class MarinaLocation:
    """A registered marina and the reference point of its weather zone; `point.key` keys the zone's forecast."""

    marina_id: int
    marina_name_en: str
    zone_name: str
    point: ForecastLocation
    is_reference: bool
    distance_km: float | None

    @property
    def basis(self) -> LocationBasis:
        return "exact_marina" if self.is_reference else "nearby_marina"


# Each zone is forecast from its reference marina's verified pin, so all marinas in a zone share one cached forecast.
MARINA_LOCATION = """
    SELECT m.marina_id, m.name_en, m.latitude, m.longitude, z.zone_key, z.name, r.name_en, r.latitude, r.longitude,
        r.marina_id = m.marina_id
    FROM marinas m
    JOIN weather_zones z ON z.zone_key = m.zone_key
    JOIN marinas r ON r.zone_key = m.zone_key AND r.is_zone_reference
    WHERE m.marina_id = %s
"""


def marina_location(connection: psycopg.Connection, marina_id: int | None) -> MarinaLocation | None:
    row = None if marina_id is None else connection.execute(MARINA_LOCATION, (marina_id,)).fetchone()
    if row is None:
        return None
    marina_id, name_en, latitude, longitude, zone_key, zone_name, reference, ref_latitude, ref_longitude, same = row
    point = ForecastLocation(zone_key, reference, ref_latitude, ref_longitude)
    distance = None if latitude is None else round(distance_km(latitude, longitude, ref_latitude, ref_longitude), 1)
    return MarinaLocation(marina_id, name_en, zone_name, point, same, distance)


Status = Literal[
    "ASSESSED", "LOCATION_UNAVAILABLE", "FORECAST_UNAVAILABLE", "WEATHER_UNAVAILABLE", "INSUFFICIENT_DATA",
    "AI_UNAVAILABLE",
]
STATUS_REASONS: dict[Status, str] = {
    "LOCATION_UNAVAILABLE": "The departure marina is not a registered marina with a weather zone.",
    "FORECAST_UNAVAILABLE": "The selected date is beyond the period the weather forecast currently covers.",
    "WEATHER_UNAVAILABLE": "The weather provider could not be reached and no usable forecast is cached. "
    "Try again later.",
    "INSUFFICIENT_DATA": "Wind, gust or wave forecasts are missing for part of the trip, so the risk cannot be "
    "assessed.",
    "AI_UNAVAILABLE": "The AI risk assessment is not available right now. The forecast is shown without a risk "
    "level. Try again later.",
}
GENERAL_LIMITATIONS = (
    Notice(
        code="EXPERIMENTAL_AI",
        message="Experimental AI assessment by a fine-tuned Qwen3-8B model, trained on provisional labels. It is "
        "not an official maritime safety rating or sailing permission, and lower risk does not mean safe. Official "
        "weather warnings were not checked; follow official warnings, the authorities and the boat's captain.",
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


class InvalidWeatherDate(ValueError):
    """422: the date is in the past or after the booking window."""


class ForecastLocationInfo(BaseModel):
    """`key` identifies the zone's forecast; the coordinates are its reference point, not the listing's marina."""

    key: str
    zone: str
    reference_name: str
    latitude: float
    longitude: float
    basis: LocationBasis
    approximate: bool
    marina_id: int
    marina_name: str
    marina_name_en: str | None
    distance_from_reference_km: float | None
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
    ai: AiAssessment | None
    reasons: list[Notice]
    missing_variables: list[str]
    forecast_coverage: Coverage
    measurements: list[HourlyConditions]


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


def save_cached_forecast(
    connection: psycopg.Connection, location_key: str, forecast: Forecast, now: datetime
) -> None:
    connection.execute(
        SAVE_FORECAST,
        (location_key, forecast.retrieved_at, forecast.hours[-1].time, Jsonb(forecast.model_dump(mode="json"))),
    )
    # One row per location, replaced on refresh; rows whose forecast has fully passed are dropped here. `now` is the
    # service clock, the same one that decides whether a cached copy is fresh.
    connection.execute("DELETE FROM weather_forecasts WHERE last_hour < %s - interval '1 day'", (now,))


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
    trip: trips.TripDetail
    location: MarinaLocation | None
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
        ai: MarineAi,
        cache_ttl: timedelta = DEFAULT_CACHE_TTL,
        clock: Callable[[], datetime] = utc_now,
    ) -> None:
        self._provider = provider
        self._ai = ai
        self._cache_ttl = cache_ttl
        self._clock = clock

    def assess_trip(
        self,
        connection: psycopg.Connection,
        trip_id: int,
        day: date | None,
        language: Language = "en",
        recommend: bool = True,
    ) -> WeatherAssessment:
        """The forecast from departure to return on `day` (the first bookable day when None) and its AI risk, with
        the AI recommendation when `recommend`."""
        context = self._context(connection, trip_id, day)
        expected = hourly_times(context.departure_at, context.return_at)
        by_time = {hour.time: hour for hour in context.hours}
        measurements = [by_time[time] for time in expected if time in by_time]
        missing = _missing_variables(measurements, len(expected))
        status = self._status(context, expected)
        if status == "ASSESSED" and any(variable in missing for variable in ESSENTIAL_VARIABLES):
            status = "INSUFFICIENT_DATA"
        ai = None
        if status == "ASSESSED":
            try:
                ai = self._ai.assess(measurements, language, recommend)
            except MarineAiUnavailable as error:
                logger.warning("AI risk assessment unavailable: %s", error)
                status = "AI_UNAVAILABLE"
        report = self._report(context, status)
        report["retryable"] = report["retryable"] or status == "AI_UNAVAILABLE"
        return WeatherAssessment(
            **report,
            overall_risk=ai.risk if ai else Risk.UNKNOWN,
            ai=ai,
            reasons=[] if ai else [Notice(code=status, message=STATUS_REASONS[status])],
            missing_variables=missing,
            forecast_coverage=Coverage(hours_expected=len(expected), hours_with_forecast=len(measurements)),
            measurements=measurements,
        )

    def _context(self, connection: psycopg.Connection, trip_id: int, day: date | None) -> _Context:
        trip = trips.get_trip(connection, trip_id)
        if trip is None:
            raise TripNotFound
        now = self._clock()
        today = now.astimezone(SAUDI_TIME).date()
        window = booking_window(now)
        day = day or window.first
        last = window.last
        if not today <= day <= last:
            raise InvalidWeatherDate(f"Choose a date between {today.isoformat()} and {last.isoformat()}")
        departure_at, return_at = departure_times(day, trip.start_time, trip.end_time)
        location = marina_location(connection, trip.marina_id)
        retrieved = (
            self._forecast_for(connection, location.point, hourly_times(departure_at, return_at), now)
            if location
            else _Retrieved(None, provider_failed=False)
        )
        return _Context(trip.id, day, departure_at, return_at, trip, location, retrieved, now)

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
            save_cached_forecast(connection, location.key, fresh, now)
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
            "forecast_location": _location_info(context, forecast),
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
            notices.append(_location_notice(context.location, forecast))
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


def _missing_variables(measurements: Sequence[HourlyConditions], hours_expected: int) -> list[str]:
    """Variables without a value in some trip hour; every variable when trip hours are missing altogether."""
    return [
        variable
        for variable in MEASUREMENT_UNITS
        if len(measurements) < hours_expected or any(getattr(hour, variable) is None for hour in measurements)
    ]


def _location_notice(location: MarinaLocation, forecast: Forecast) -> Notice:
    point = location.point
    grids = (
        f"The model grid points are {forecast.marine_grid.distance_km:g} km (waves) and "
        f"{forecast.atmosphere_grid.distance_km:g} km (wind and weather) from {point.name}."
    )
    if location.is_reference:
        return Notice(
            code="MARINA_AREA_FORECAST",
            message=f"Forecast for the area of {point.name}, the departure marina. {grids} Conditions along the route "
            "and further offshore may differ.",
        )
    where = (
        f"is about {location.distance_km:g} km from {point.name}"
        if location.distance_km is not None
        else f"has no verified coordinates of its own and is in the same area as {point.name}"
    )
    return Notice(
        code="NEARBY_MARINA_FORECAST",
        message=f"{location.marina_name_en} {where}. This forecast is for {point.name}, the reference point of "
        f"{location.zone_name}. {grids} Conditions at the departure marina, along the route and further offshore "
        "may differ.",
    )


def _location_info(context: _Context, forecast: Forecast | None) -> ForecastLocationInfo | None:
    location = context.location
    if location is None:
        return None
    point = location.point
    return ForecastLocationInfo(
        key=point.key,
        zone=location.zone_name,
        reference_name=point.name,
        latitude=point.latitude,
        longitude=point.longitude,
        basis=location.basis,
        approximate=not location.is_reference,
        marina_id=location.marina_id,
        marina_name=context.trip.marina_name,
        marina_name_en=context.trip.marina_name_en,
        distance_from_reference_km=location.distance_km,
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
            MarineAiClient(client, settings.marine_ai_url, settings.marine_ai_timeout_seconds),
            cache_ttl=timedelta(minutes=settings.weather_cache_ttl_minutes),
        )
