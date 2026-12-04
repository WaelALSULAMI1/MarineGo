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
    get_weather_service,
    load_cached_forecast,
    marina_location,
    save_cached_forecast,
)
from app.weather_provider import Forecast, ForecastLocation, GridPoint, HourlyConditions, WeatherProviderError
from tests.conftest import ConnectionFactory, make_bookable
from tests.test_marine_risk import CALM

NOW = datetime(2026, 12, 3, 9, tzinfo=UTC)  # 12:00 in Saudi Arabia
TOMORROW = "2026-12-04"
RED_SEA_LINK = "https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8"
RED_SEA_KEY = "jeddah_obhur"
BUDAI_KEY = "jeddah_south_corniche"
SUNSET = "Sunset Sailboat Cruise"  # Red Sea Marina (Obhur reference point), 17:00-20:00
FISHING = "Deep Sea Fishing Morning"  # Al Budai Marina (South Corniche reference point), 05:00-10:00
YACHT = "Yacht Day Trip"  # Al Lulua Marina: Obhur, no verified pin
SNORKELLING = "Reef Snorkelling Trip"  # Al Ahlam Marina: Obhur, no verified pin
DIVING = "Coral Reef Diving Trip"  # Jeddah Yacht Club & Marina: Obhur, verified pin
COASTAL = "Coastal Fishing Trip"  # Jeddah Municipality Marina: Obhur, verified pin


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
    names = {
        "leisure_sunset_sailboat.jpg": SUNSET, "leisure_yacht_marina.jpg": YACHT,
        "fishing_trawler_open_sea.jpg": FISHING, "fishing_boat_offshore.jpg": COASTAL,
        "diving_boats_island.jpg": DIVING, "diving_reef_yacht.jpg": SNORKELLING,
    }
    rows = db.execute("SELECT cover_image, listing_id FROM trip_listings WHERE is_showcase").fetchall()
    return {names[cover]: listing_id for cover, listing_id in rows}


def marina_id(db: psycopg.Connection, link: str = RED_SEA_LINK) -> int:
    return db.execute("SELECT marina_id FROM marinas WHERE maps_url = %s", (link,)).fetchone()[0]


def insert_listing(
    db: psycopg.Connection, status: str = "published", link: str = RED_SEA_LINK, legacy_marina: str | None = None
) -> int:
    """A listing of a verified owner, boat and captain at the registered marina with `link`, or one whose marina
    was typed before the registry."""
    owner_id = db.execute("SELECT min(owner_id) FROM boat_owners").fetchone()[0]
    registered = None if legacy_marina else marina_id(db, link)
    listing_id = db.execute(
        """
        INSERT INTO trip_listings (owner_id, title, description, trip_type, booking_type, price, capacity, marina_id,
                                   marina_location, status, start_time, end_time)
        VALUES (%s, 'Owner trip', 'A complete owner trip for the test.', 'fishing', 'shared', 100, 4, %s, %s, %s,
                '09:00', '12:00')
        RETURNING listing_id
        """,
        (owner_id, registered, legacy_marina, status),
    ).fetchone()[0]
    make_bookable(db, listing_id)
    return listing_id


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


def test_source_location_and_timestamps_are_reported(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int]
) -> None:
    body = weather(client, trips[SUNSET]).json()

    assert (body["provider"], body["source_attribution"]) == ("Fake", "Fake weather data")
    assert body["retrieved_at"] == body["assessed_at"] == "2026-12-03T09:00:00Z"
    assert body["forecast_available_until"] == "2026-12-09T23:00:00Z"
    location = body["forecast_location"]
    assert location.pop("marine_grid")["distance_km"] == location.pop("atmosphere_grid")["distance_km"] == 2.1
    assert location == {
        "key": RED_SEA_KEY,
        "zone": "Obhur, north Jeddah",
        "reference_name": "Red Sea Marina, North Obhur, Jeddah",
        "latitude": 21.72466,
        "longitude": 39.10533,
        "basis": "exact_marina",
        "approximate": False,
        "marina_id": marina_id(db),
        "marina_name": "مرسى البحر الأحمر، أبحر الشمالية، جدة",
        "marina_name_en": "Red Sea Marina, North Obhur, Jeddah",
        "distance_from_reference_km": 0.0,
    }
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


@pytest.mark.parametrize("status", ["draft", "archived"])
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


def test_marina_without_a_verified_pin_uses_its_zone_forecast(
    client: TestClient, trips: dict[str, int], provider: FakeProvider
) -> None:
    body = weather(client, trips[YACHT]).json()

    assert (body["status"], body["overall_risk"]) == ("ASSESSED", "LOWER_RISK")
    location = body["forecast_location"]
    assert (location["key"], location["basis"], location["approximate"]) == (RED_SEA_KEY, "nearby_marina", True)
    assert (location["marina_name_en"], location["distance_from_reference_km"]) == (
        "Al Lulua Marina, South Obhur, Jeddah", None,
    )
    assert (location["reference_name"], location["latitude"]) == ("Red Sea Marina, North Obhur, Jeddah", 21.72466)
    notice = body["limitations"][-1]
    assert notice["code"] == "NEARBY_MARINA_FORECAST"
    assert notice["message"].startswith(
        "Al Lulua Marina, South Obhur, Jeddah has no verified coordinates of its own and is in the same area as "
        "Red Sea Marina, North Obhur, Jeddah."
    )
    assert provider.calls == [RED_SEA_KEY]


@pytest.mark.parametrize(("trip", "distance"), [(DIVING, 4.4), (COASTAL, 0.8)])
def test_marina_with_a_verified_pin_reports_its_distance_from_the_reference(
    client: TestClient, trips: dict[str, int], trip: str, distance: float
) -> None:
    body = weather(client, trips[trip]).json()

    location = body["forecast_location"]
    assert (location["key"], location["basis"], location["distance_from_reference_km"]) == (
        RED_SEA_KEY, "nearby_marina", distance,
    )
    assert f"is about {distance:g} km from Red Sea Marina" in body["limitations"][-1]["message"]


def test_listing_without_a_registered_marina_is_not_public_and_gets_no_forecast(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int], provider: FakeProvider
) -> None:
    # Typed marina text is never matched, even when it names a registered marina; such a listing cannot be published.
    for marina in ("Red Sea Marina, North Obhur, Jeddah", "Private jetty"):
        assert weather(client, insert_listing(db, legacy_marina=marina)).status_code == 404
    assert provider.calls == []


def test_zone_without_a_reference_point_is_unknown(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int], provider: FakeProvider
) -> None:
    db.execute("UPDATE marinas SET is_zone_reference = false WHERE zone_key = %s", (BUDAI_KEY,))

    assert weather(client, trips[FISHING]).json()["status"] == "LOCATION_UNAVAILABLE"
    assert provider.calls == []


def test_inactive_marina_still_forecasts_existing_listings(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int]
) -> None:
    db.execute("UPDATE marinas SET is_active = false")

    assert weather(client, trips[YACHT]).json()["status"] == "ASSESSED"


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


def test_trips_in_the_same_zone_share_one_forecast(
    client: TestClient, db: psycopg.Connection, trips: dict[str, int], provider: FakeProvider
) -> None:
    other_trip = insert_listing(db)
    obhur = (trips[SUNSET], other_trip, trips[YACHT], trips[SNORKELLING], trips[DIVING], trips[COASTAL])

    bodies = [weather(client, trip_id).json() for trip_id in (*obhur, trips[FISHING])]

    assert provider.calls == [RED_SEA_KEY, BUDAI_KEY]
    assert [body["forecast_location"]["key"] for body in bodies] == [RED_SEA_KEY] * 6 + [BUDAI_KEY]
    assert {body["retrieved_at"] for body in bodies} == {"2026-12-03T09:00:00Z"}
    assert db.execute("SELECT location_key FROM weather_forecasts ORDER BY 1").fetchall() == [
        (RED_SEA_KEY,), (BUDAI_KEY,),
    ]


def test_zone_forecast_expires_for_every_marina_in_it(
    client: TestClient, trips: dict[str, int], provider: FakeProvider, clock: Clock
) -> None:
    weather(client, trips[SUNSET])
    clock.now = NOW + timedelta(hours=3)

    assert weather(client, trips[YACHT]).json()["retrieved_at"] == "2026-12-03T12:00:00Z"
    assert weather(client, trips[SNORKELLING]).json()["retrieved_at"] == "2026-12-03T12:00:00Z"
    assert provider.calls == [RED_SEA_KEY, RED_SEA_KEY]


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


APPROVED_MARINAS = {
    # English name: (Google Maps link, weather zone, zone reference, verified pin)
    "Red Sea Marina, North Obhur, Jeddah": ("MQQBzPQXJHTsX6Jx8", RED_SEA_KEY, True, (21.72466, 39.10533)),
    "Al Lulua Marina, South Obhur, Jeddah": ("j2wEkC1s78FQTEAR9", RED_SEA_KEY, False, None),
    "Al Ahlam Marina, South Obhur, Jeddah": ("DqnPCpgzVtGydgf47", RED_SEA_KEY, False, None),
    "Jeddah Municipality Marina, Obhur, Jeddah": ("RpzYXemDptRBxDXD9", RED_SEA_KEY, False, (21.71714, 39.1048)),
    "Jeddah Yacht Club & Marina, Obhur, Jeddah": ("s1VHHcHcKKXpShqH8", RED_SEA_KEY, False, (21.75602, 39.13055)),
    "Samaco Marina, Obhur, Jeddah": ("eVGhHm43v7ui621EA", RED_SEA_KEY, False, (21.71727, 39.10188)),
    "Al Budai Marina, South Corniche, Jeddah": ("yZduoYxR5MpdB4r48", BUDAI_KEY, True, (21.27109, 39.12139)),
}


def test_registry_holds_the_approved_marinas_once(db: psycopg.Connection) -> None:
    rows = db.execute(
        "SELECT name_en, maps_url, zone_key, is_zone_reference, latitude, longitude, is_active FROM marinas"
    ).fetchall()

    registry = {
        name: (url.removeprefix("https://maps.app.goo.gl/"), zone, reference, None if lat is None else (lat, lon))
        for name, url, zone, reference, lat, lon, active in rows
        if active
    }
    assert registry == APPROVED_MARINAS
    assert len(rows) == len(APPROVED_MARINAS)


@pytest.mark.parametrize(
    ("column", "value"),
    [
        ("name_en", " red sea marina, north obhur, jeddah"),
        ("name", "مرسى البحر الأحمر، أبحر الشمالية، جدة"),
        ("maps_url", "https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8"),
    ],
)
def test_registry_refuses_duplicate_marinas(db: psycopg.Connection, column: str, value: str) -> None:
    marina = {"name": "مرسى جديد", "name_en": "New Marina", "maps_url": "https://maps.app.goo.gl/New1", column: value}

    with pytest.raises(psycopg.errors.UniqueViolation):
        db.execute(
            "INSERT INTO marinas (name, name_en, maps_url, zone_key) VALUES (%(name)s, %(name_en)s, %(maps_url)s, %(zone)s)",
            {**marina, "zone": RED_SEA_KEY},
        )


def test_zone_has_one_reference_point_with_coordinates(db: psycopg.Connection) -> None:
    with pytest.raises(psycopg.errors.UniqueViolation):
        db.execute("UPDATE marinas SET is_zone_reference = true WHERE latitude IS NOT NULL AND zone_key = %s",
                   (RED_SEA_KEY,))
    with pytest.raises(psycopg.errors.CheckViolation):
        db.execute("UPDATE marinas SET latitude = NULL, longitude = NULL WHERE is_zone_reference")


def test_every_seeded_listing_uses_a_registered_marina(db: psycopg.Connection) -> None:
    load_seed(db, DEMO_SEED_FILE)
    load_seed(db, SHOWCASE_SEED_FILE)

    assert db.execute(
        "SELECT count(*), count(marina_id), count(marina_location), count(marina_maps_url) FROM trip_listings"
    ).fetchone() == (9, 9, 0, 0)


@pytest.mark.parametrize("name_en", APPROVED_MARINAS)
def test_each_marina_is_forecast_from_its_zone_reference(db: psycopg.Connection, name_en: str) -> None:
    link, zone, reference, pin = APPROVED_MARINAS[name_en]
    location = marina_location(db, marina_id(db, f"https://maps.app.goo.gl/{link}"))

    assert location is not None
    assert (location.point.key, location.is_reference, location.basis) == (
        zone, reference, "exact_marina" if reference else "nearby_marina",
    )
    reference_pin = (21.72466, 39.10533) if zone == RED_SEA_KEY else (21.27109, 39.12139)
    assert (location.point.latitude, location.point.longitude) == reference_pin
    assert (location.distance_km is None) == (pin is None)


def test_unregistered_marina_has_no_forecast_location(db: psycopg.Connection) -> None:
    assert marina_location(db, None) is None
    assert marina_location(db, 999_999) is None


@pytest.mark.parametrize("values", [{"weather_forecast_days": 9}, {"weather_cache_ttl_minutes": 5}])
def test_weather_settings_are_bounded(values: dict[str, int]) -> None:
    with pytest.raises(ValidationError):
        Settings(database_url="postgresql://user@localhost/db", **values)  # type: ignore[arg-type]


def test_schedule_times_are_unchanged_by_weather(client: TestClient, trips: dict[str, int]) -> None:
    before = client.get(f"/trips/{trips[SUNSET]}").json()
    weather(client, trips[SUNSET])

    assert client.get(f"/trips/{trips[SUNSET]}").json() == before
    assert (before["start_time"], before["end_time"]) == (time(17).isoformat(), time(20).isoformat())
