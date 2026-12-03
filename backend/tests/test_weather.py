import sys
import threading
from collections.abc import Iterator
from datetime import UTC, date, datetime, time, timedelta
from typing import Any

import psycopg
import pytest
from fastapi.testclient import TestClient
from psycopg.types.json import Jsonb
from pydantic import ValidationError

from app.config import Settings
from app.database import get_connection
from app.main import create_app
from app.marine_risk import HOUR
from app.migrations import DEMO_SEED_FILE, SHOWCASE_SEED_FILE, load_seed
from app.weather import (
    WeatherAssessmentService,
    forecast_location_for,
    get_weather_service,
    load_cached_forecast,
    save_cached_forecast,
)
from app.weather_provider import Forecast, ForecastLocation, GridPoint, HourlyConditions, WeatherProviderError
from tests.conftest import ConnectionFactory
from tests.test_marine_risk import CALM

NOW = datetime(2026, 12, 3, 9, tzinfo=UTC)  # 12:00 in Saudi Arabia
TOMORROW = "2026-12-04"
RED_SEA_LINK = "https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8?g_st=iw"
RED_SEA_KEY = "red_sea_marina_north_obhur"
SUNSET = "Sunset Sailboat Cruise"  # Red Sea Marina, 17:00-20:00
FISHING = "Deep Sea Fishing Morning"  # Al Budai Marina, 05:00-10:00
YACHT = "Yacht Day Trip"  # Al Lulua Marina: no verified coordinates


class Clock:
    def __init__(self) -> None:
        self.now = NOW

    def __call__(self) -> datetime:
        return self.now


class FakeProvider:
    """Returns calm hourly forecasts from 00:00 UTC today for `forecast_days`, like Open-Meteo."""

    def __init__(self, clock: Clock) -> None:
        self.clock = clock
        self.forecast_days = 7
        self.calls: list[str] = []
        self.fail = False
        self.values: dict[str, float | None] = {}
        self.delay = 0.0

    def fetch_forecast(self, location: ForecastLocation) -> Forecast:
        self.calls.append(location.key)
        threading.Event().wait(self.delay)
        if self.fail:
            raise WeatherProviderError("provider down")
        start = self.clock().replace(hour=0, minute=0, second=0, microsecond=0)
        hours = [
            HourlyConditions(time=start + i * HOUR, **{**CALM, **self.values}) for i in range(24 * self.forecast_days)
        ]
        grid = GridPoint(latitude=location.latitude, longitude=location.longitude + 0.02, distance_km=2.1)
        return Forecast(
            provider="Fake",
            attribution="Fake weather data",
            retrieved_at=self.clock(),
            marine_grid=grid,
            atmosphere_grid=grid,
            hours=hours,
        )


@pytest.fixture
def clock() -> Clock:
    return Clock()


@pytest.fixture
def provider(clock: Clock) -> FakeProvider:
    return FakeProvider(clock)


@pytest.fixture
def service(provider: FakeProvider, clock: Clock) -> WeatherAssessmentService:
    return WeatherAssessmentService(provider, clock=clock)


@pytest.fixture
def client(db: psycopg.Connection, service: WeatherAssessmentService) -> Iterator[TestClient]:
    application = create_app()
    application.dependency_overrides[get_connection] = lambda: db
    application.dependency_overrides[get_weather_service] = lambda: service
    with TestClient(application) as test_client:
        yield test_client


@pytest.fixture
def trips(db: psycopg.Connection) -> dict[str, int]:
    load_seed(db, DEMO_SEED_FILE)
    load_seed(db, SHOWCASE_SEED_FILE)
    rows = db.execute("SELECT title_en, listing_id FROM trip_listings WHERE is_showcase").fetchall()
    return dict(rows)


def insert_listing(db: psycopg.Connection, status: str = "approved", maps_url: str | None = RED_SEA_LINK) -> int:
    owner_id = db.execute("SELECT min(owner_id) FROM boat_owners").fetchone()[0]
    return db.execute(
        """
        INSERT INTO trip_listings (owner_id, title, trip_type, booking_type, price, capacity, marina_location,
                                   marina_maps_url, status, start_time, end_time)
        VALUES (%s, 'Owner trip', 'fishing', 'shared', 100, 4, 'Red Sea Marina', %s, %s, '09:00', '12:00')
        RETURNING listing_id
        """,
        (owner_id, maps_url, status),
    ).fetchone()[0]


def weather(client: TestClient, trip_id: int, day: str = TOMORROW, path: str = "weather") -> Any:
    return client.get(f"/trips/{trip_id}/{path}", params={"date": day})


# --- API -------------------------------------------------------------------------------------------


def test_assessment_of_a_public_trip(client: TestClient, trips: dict[str, int], provider: FakeProvider) -> None:
    response = weather(client, trips[SUNSET])

    assert response.status_code == 200
    body = response.json()
    assert (body["status"], body["overall_risk"], body["retryable"], body["stale"]) == (
        "ASSESSED", "LOWER_RISK", False, False,
    )
    assert body["listing_id"] == trips[SUNSET]
    assert body["requested_date"] == TOMORROW
    assert (body["departure_at"], body["return_at"]) == ("2026-12-04T14:00:00Z", "2026-12-04T17:00:00Z")
    assert [hour["time"] for hour in body["measurements"]] == [f"2026-12-04T{h}:00:00Z" for h in range(14, 18)]
    assert body["forecast_coverage"] == {"hours_expected": 4, "hours_with_forecast": 4, "complete": True}
    assert body["missing_variables"] == []
    assert {factor["variable"] for factor in body["factors"]} == {
        "wind_speed_kmh", "wind_gusts_kmh", "wave_height_m", "precipitation_mm", "visibility_m",
    }
    assert provider.calls == [RED_SEA_KEY]


def test_source_location_and_timestamps_are_reported(client: TestClient, trips: dict[str, int]) -> None:
    body = weather(client, trips[SUNSET]).json()

    assert (body["provider"], body["source_attribution"]) == ("Fake", "Fake weather data")
    assert body["retrieved_at"] == body["assessed_at"] == "2026-12-03T09:00:00Z"
    assert body["forecast_available_until"] == "2026-12-09T23:00:00Z"
    location = body["forecast_location"]
    assert (location["key"], location["basis"], location["latitude"]) == (RED_SEA_KEY, "departure_marina", 21.72466)
    assert location["marine_grid"]["distance_km"] == 2.1
    codes = [notice["code"] for notice in body["limitations"]]
    assert codes == ["DECISION_SUPPORT_ONLY", "FORECAST_NOT_OBSERVATION", "NO_BOOKING_EFFECT", "MARINA_AREA_FORECAST"]


def test_adverse_forecast_is_explained(client: TestClient, trips: dict[str, int], provider: FakeProvider) -> None:
    provider.values = {"wave_height_m": 2.2, "visibility_m": None}

    body = weather(client, trips[SUNSET]).json()

    assert body["overall_risk"] == "HIGH_RISK"
    assert [reason["code"] for reason in body["reasons"]] == [
        "HIGH_RISK_FACTOR", "WAVE_HEIGHT_HIGH_RISK", "VISIBILITY_MISSING",
    ]
    assert body["missing_variables"] == ["visibility_m"]
    assert all(hour["visibility_m"] is None for hour in body["measurements"])


def test_showcase_trips_get_weather_but_stay_unbookable(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int]
) -> None:
    assert weather(client, trips[FISHING]).json()["status"] == "ASSESSED"
    assert client.get(f"/trips/{trips[FISHING]}/availability").status_code == 409
    assert db.execute("SELECT count(*) FROM bookings WHERE listing_id = %s", (trips[FISHING],)).fetchone() == (0,)


@pytest.mark.parametrize("status", ["draft", "pending_review", "rejected", "archived"])
def test_trips_customers_cannot_see_are_not_found(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int], provider: FakeProvider, status: str
) -> None:
    listing_id = insert_listing(db, status)

    for path in ("weather", "weather/windows"):
        response = weather(client, listing_id, path=path)
        assert response.status_code == 404
        assert response.json() == {"detail": "Trip not found"}
    assert provider.calls == []


def test_missing_trip_is_not_found(client: TestClient) -> None:
    assert weather(client, 999_999).status_code == 404


@pytest.mark.parametrize("day", ["2026-12-02", "2027-02-02", "04-12-2026", "tomorrow", ""])
def test_invalid_dates_are_rejected(client: TestClient, trips: dict[str, int], day: str) -> None:
    assert weather(client, trips[SUNSET], day).status_code == 422


def test_date_is_required(client: TestClient, trips: dict[str, int]) -> None:
    assert client.get(f"/trips/{trips[SUNSET]}/weather").status_code == 422


def test_today_and_the_last_bookable_day_are_accepted(client: TestClient, trips: dict[str, int]) -> None:
    assert weather(client, trips[SUNSET], "2026-12-03").json()["status"] == "ASSESSED"
    assert weather(client, trips[SUNSET], "2027-02-01").json()["status"] == "FORECAST_UNAVAILABLE"


def test_unknown_marina_location_is_unknown_without_calling_the_provider(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int], provider: FakeProvider
) -> None:
    for listing_id in (trips[YACHT], insert_listing(db, maps_url=None)):
        body = weather(client, listing_id).json()
        assert (body["status"], body["overall_risk"], body["retryable"]) == ("LOCATION_UNAVAILABLE", "UNKNOWN", False)
        assert body["forecast_location"] is None and body["provider"] is None
        assert body["reasons"][0]["code"] == "LOCATION_UNAVAILABLE"
    assert provider.calls == []


def test_dates_beyond_the_forecast_are_unknown(
    client: TestClient, trips: dict[str, int], provider: FakeProvider
) -> None:
    body = weather(client, trips[SUNSET], "2026-12-10").json()

    assert (body["status"], body["overall_risk"], body["retryable"]) == ("FORECAST_UNAVAILABLE", "UNKNOWN", False)
    assert body["measurements"] == []
    assert body["forecast_coverage"]["hours_with_forecast"] == 0
    # The fresh cached copy already reaches as far as the provider can; asking again does not re-fetch.
    weather(client, trips[SUNSET], "2026-12-11")
    assert provider.calls == [RED_SEA_KEY]


def test_no_private_data_is_exposed(client: TestClient, db: psycopg.Connection, trips: dict[str, int]) -> None:
    response = weather(client, trips[SUNSET])

    assert set(response.json()) == {
        "listing_id", "requested_date", "departure_at", "return_at", "status", "retryable", "forecast_location",
        "provider", "source_attribution", "retrieved_at", "stale", "forecast_available_until", "assessed_at",
        "limitations", "overall_risk", "factors", "reasons", "missing_variables", "forecast_coverage", "measurements",
    }
    assert "example.com" not in response.text and "showcase-owner" not in response.text
    cached = db.execute("SELECT forecast FROM weather_forecasts").fetchone()[0]
    assert set(cached) == {"provider", "attribution", "retrieved_at", "marine_grid", "atmosphere_grid", "hours"}


def test_time_windows(client: TestClient, trips: dict[str, int]) -> None:
    body = weather(client, trips[SUNSET], path="weather/windows").json()

    assert body["status"] == "ASSESSED"
    assert [(w["name"], w["overlaps_trip"], w["overall_risk"]) for w in body["windows"]] == [
        ("morning", False, "LOWER_RISK"), ("afternoon", False, "LOWER_RISK"), ("evening", True, "LOWER_RISK"),
    ]
    assert body["windows"][0]["starts_at"] == "2026-12-04T02:00:00Z"
    assert not any(w["relatively_lower_risk"] for w in body["windows"])
    assert body["differences"] == []
    assert "WEATHER_INSIGHT_ONLY" in [notice["code"] for notice in body["limitations"]]


def test_time_windows_beyond_the_forecast(client: TestClient, trips: dict[str, int]) -> None:
    body = weather(client, trips[SUNSET], "2026-12-12", path="weather/windows").json()

    assert body["status"] == "FORECAST_UNAVAILABLE"
    assert {w["overall_risk"] for w in body["windows"]} == {"UNKNOWN"}


# --- Cache-aside -----------------------------------------------------------------------------------


def test_cache_miss_then_hit(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int], provider: FakeProvider
) -> None:
    weather(client, trips[SUNSET])
    cached = load_cached_forecast(db, RED_SEA_KEY)
    second = weather(client, trips[SUNSET]).json()

    assert provider.calls == [RED_SEA_KEY]
    assert cached is not None and cached.retrieved_at == NOW
    assert second["retrieved_at"] == "2026-12-03T09:00:00Z" and second["stale"] is False


def test_trips_from_the_same_marina_share_one_forecast(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int], provider: FakeProvider
) -> None:
    other_trip = insert_listing(db, maps_url="https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8")

    weather(client, trips[SUNSET])
    weather(client, other_trip)
    weather(client, trips[FISHING])

    assert provider.calls == [RED_SEA_KEY, "al_budai_marina_south_corniche"]
    assert db.execute("SELECT count(*) FROM weather_forecasts").fetchone() == (2,)


def test_cache_expires_after_three_hours(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int], provider: FakeProvider, clock: Clock
) -> None:
    weather(client, trips[SUNSET])
    clock.now = NOW + timedelta(hours=2, minutes=59)
    weather(client, trips[SUNSET])
    assert len(provider.calls) == 1

    clock.now = NOW + timedelta(hours=3)
    body = weather(client, trips[SUNSET]).json()

    assert len(provider.calls) == 2
    assert body["retrieved_at"] == "2026-12-03T12:00:00Z"
    assert db.execute("SELECT count(*) FROM weather_forecasts").fetchone() == (1,)


def test_a_fresh_copy_that_misses_fetchable_hours_is_refreshed(
    client: TestClient, trips: dict[str, int], provider: FakeProvider, clock: Clock
) -> None:
    provider.forecast_days = 2
    clock.now = datetime(2026, 12, 2, 23, tzinfo=UTC)  # 02:00 on 3 December in Saudi Arabia
    assert weather(client, trips[SUNSET], "2026-12-03").json()["status"] == "ASSESSED"

    clock.now = datetime(2026, 12, 3, 0, 30, tzinfo=UTC)
    weather(client, trips[SUNSET], "2026-12-03")
    assert len(provider.calls) == 1
    body = weather(client, trips[SUNSET], "2026-12-04").json()

    assert len(provider.calls) == 2
    assert body["status"] == "ASSESSED"


def test_failure_to_extend_a_fresh_forecast_is_retryable(
    client: TestClient, trips: dict[str, int], provider: FakeProvider, clock: Clock
) -> None:
    provider.forecast_days = 2
    clock.now = datetime(2026, 12, 2, 23, tzinfo=UTC)
    weather(client, trips[SUNSET], "2026-12-03")
    clock.now = datetime(2026, 12, 3, 0, 30, tzinfo=UTC)
    provider.fail = True

    body = weather(client, trips[SUNSET], "2026-12-04").json()

    assert (body["status"], body["overall_risk"], body["retryable"], body["stale"]) == (
        "FORECAST_UNAVAILABLE", "UNKNOWN", True, False,
    )
    assert "PROVIDER_UNAVAILABLE" in [notice["code"] for notice in body["limitations"]]


def test_provider_failure_without_cache_is_unknown_and_retryable(
    client: TestClient, trips: dict[str, int], provider: FakeProvider
) -> None:
    provider.fail = True

    body = weather(client, trips[SUNSET]).json()

    assert (body["status"], body["overall_risk"], body["retryable"]) == ("WEATHER_UNAVAILABLE", "UNKNOWN", True)
    assert body["retrieved_at"] is None and body["measurements"] == []
    assert body["reasons"] == [
        {
            "code": "WEATHER_UNAVAILABLE",
            "message": "The weather provider could not be reached and no usable forecast is cached. Try again later.",
        }
    ]


def test_stale_forecast_is_labelled_then_replaced_after_recovery(
    client: TestClient, trips: dict[str, int], provider: FakeProvider, clock: Clock
) -> None:
    weather(client, trips[SUNSET])
    clock.now = NOW + timedelta(hours=4)
    provider.fail = True

    stale = weather(client, trips[SUNSET]).json()

    assert (stale["status"], stale["stale"], stale["retryable"]) == ("ASSESSED", True, True)
    assert stale["retrieved_at"] == "2026-12-03T09:00:00Z"
    assert stale["assessed_at"] == "2026-12-03T13:00:00Z"
    assert "STALE_FORECAST" in [notice["code"] for notice in stale["limitations"]]

    provider.fail = False
    recovered = weather(client, trips[SUNSET]).json()

    assert (recovered["stale"], recovered["retryable"]) == (False, False)
    assert recovered["retrieved_at"] == "2026-12-03T13:00:00Z"
    assert len(provider.calls) == 3


def test_a_forecast_older_than_a_day_is_not_served_even_as_stale(
    client: TestClient, trips: dict[str, int], provider: FakeProvider, clock: Clock
) -> None:
    weather(client, trips[SUNSET], "2026-12-05")
    clock.now = NOW + timedelta(hours=25)
    provider.fail = True

    assert weather(client, trips[SUNSET], "2026-12-05").json()["status"] == "WEATHER_UNAVAILABLE"


def test_concurrent_identical_requests_fetch_once(
    connect: ConnectionFactory, trips: dict[str, int], service: WeatherAssessmentService, provider: FakeProvider
) -> None:
    provider.delay = 0.3
    workers = 5
    start = threading.Barrier(workers)
    statuses: list[str] = []

    def request() -> None:
        with connect() as connection:
            start.wait()
            statuses.append(service.assess_trip(connection, trips[SUNSET], date(2026, 12, 4)).status)

    threads = [threading.Thread(target=request) for _ in range(workers)]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join(timeout=10)

    assert statuses == ["ASSESSED"] * workers
    assert provider.calls == [RED_SEA_KEY]


def test_forecasts_are_only_fetched_by_requests(
    client: TestClient, trips: dict[str, int], provider: FakeProvider, clock: Clock
) -> None:
    weather(client, trips[SUNSET])
    clock.now = NOW + timedelta(hours=12)
    threading.Event().wait(0.2)

    assert provider.calls == [RED_SEA_KEY]
    assert not any(module.split(".")[0] in {"apscheduler", "celery", "schedule"} for module in sys.modules)


def test_unreadable_cache_row_is_a_miss(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int], provider: FakeProvider
) -> None:
    db.execute(
        "INSERT INTO weather_forecasts VALUES (%s, %s, %s, %s)",
        (RED_SEA_KEY, NOW, NOW + timedelta(days=7), Jsonb({"format": "old"})),
    )

    assert weather(client, trips[SUNSET]).json()["status"] == "ASSESSED"
    assert provider.calls == [RED_SEA_KEY]


def test_saving_drops_forecasts_that_have_ended(db: psycopg.Connection, provider: FakeProvider) -> None:
    db.execute(
        "INSERT INTO weather_forecasts VALUES ('old_marina', %s, %s, '{}')",
        (NOW - timedelta(days=10), NOW - timedelta(days=3)),
    )
    location = ForecastLocation(RED_SEA_KEY, "Red Sea Marina", 21.7, 39.1)

    save_cached_forecast(db, RED_SEA_KEY, provider.fetch_forecast(location))

    assert db.execute("SELECT location_key FROM weather_forecasts").fetchall() == [(RED_SEA_KEY,)]


def test_an_older_download_never_replaces_a_newer_one(db: psycopg.Connection, provider: FakeProvider) -> None:
    location = ForecastLocation(RED_SEA_KEY, "Red Sea Marina", 21.7, 39.1)
    newer = provider.fetch_forecast(location)
    older = newer.model_copy(update={"retrieved_at": NOW - HOUR})

    save_cached_forecast(db, RED_SEA_KEY, newer)
    save_cached_forecast(db, RED_SEA_KEY, older)

    cached = load_cached_forecast(db, RED_SEA_KEY)
    assert cached is not None and cached.retrieved_at == NOW


# --- Locations and settings ------------------------------------------------------------------------


def test_locations_match_only_exact_verified_maps_links() -> None:
    assert forecast_location_for(RED_SEA_LINK).key == RED_SEA_KEY  # type: ignore[union-attr]
    assert forecast_location_for("https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8").key == RED_SEA_KEY  # type: ignore[union-attr]
    assert forecast_location_for("https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx9") is None
    assert forecast_location_for("https://maps.app.goo.gl/j2wEkC1s78FQTEAR9?g_st=iw") is None
    assert forecast_location_for(None) is None


@pytest.mark.parametrize("values", [{"weather_forecast_days": 9}, {"weather_cache_ttl_minutes": 5}])
def test_weather_settings_are_bounded(values: dict[str, int]) -> None:
    with pytest.raises(ValidationError):
        Settings(database_url="postgresql://user@localhost/db", **values)  # type: ignore[arg-type]


def test_schedule_times_are_unchanged_by_weather(client: TestClient, trips: dict[str, int]) -> None:
    before = client.get(f"/trips/{trips[SUNSET]}").json()
    weather(client, trips[SUNSET])

    assert client.get(f"/trips/{trips[SUNSET]}").json() == before
    assert (before["start_time"], before["end_time"]) == (time(17).isoformat(), time(20).isoformat())
