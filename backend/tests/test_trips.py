from collections.abc import Iterator
from datetime import time

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.config import Settings
from app.database import get_connection
from app.main import create_app
from app.migrations import DEMO_SEED_FILE, SHOWCASE_SEED_FILE, load_seed, main
from tests.conftest import make_bookable

REGISTERED_MAPS_URLS = {
    f"https://maps.app.goo.gl/{link}"
    for link in (
        "MQQBzPQXJHTsX6Jx8", "j2wEkC1s78FQTEAR9", "DqnPCpgzVtGydgf47", "RpzYXemDptRBxDXD9", "s1VHHcHcKKXpShqH8",
        "eVGhHm43v7ui621EA", "yZduoYxR5MpdB4r48",
    )
}


@pytest.fixture
def client(db: psycopg.Connection) -> Iterator[TestClient]:
    application = create_app()
    application.dependency_overrides[get_connection] = lambda: db
    with TestClient(application) as test_client:
        yield test_client


@pytest.fixture
def showcase(db: psycopg.Connection) -> psycopg.Connection:
    load_seed(db, DEMO_SEED_FILE)
    load_seed(db, SHOWCASE_SEED_FILE)
    return db


def insert_listing(db: psycopg.Connection, status: str, start: time | None, end: time | None) -> int:
    owner_id = db.execute("SELECT min(owner_id) FROM boat_owners").fetchone()[0]
    return db.execute(
        """
        INSERT INTO trip_listings (owner_id, title, description, trip_type, booking_type, price, capacity,
                                   marina_id, status, start_time, end_time)
        VALUES (%s, 'Owner listing', 'A complete owner listing for the test.', 'fishing', 'shared', 100, 4,
                1, %s, %s, %s)
        RETURNING listing_id
        """,
        (owner_id, status, start, end),
    ).fetchone()[0]


def test_empty_database_lists_no_trips(client: TestClient) -> None:
    response = client.get("/trips")

    assert response.status_code == 200
    assert response.json() == []


def test_lists_the_six_showcase_trips(client: TestClient, showcase: psycopg.Connection) -> None:
    trips = client.get("/trips").json()

    assert len(trips) == 6
    assert all(trip["is_showcase"] for trip in trips)
    assert all(trip["title"] and trip["marina_name_en"] and "title_en" not in trip for trip in trips)
    assert {trip["trip_type"] for trip in trips} == {"leisure_cruise", "fishing", "diving"}
    assert trips[0]["price_sar"] == "150.00"
    assert "description" not in trips[0]


def test_schedules_are_consistent(client: TestClient, showcase: psycopg.Connection) -> None:
    for trip in client.get("/trips").json():
        start = time.fromisoformat(trip["start_time"])
        end = time.fromisoformat(trip["end_time"])
        assert end > start
        assert trip["duration_minutes"] == (end.hour - start.hour) * 60 + end.minute - start.minute

    sunset = client.get("/trips").json()[0]
    assert (sunset["start_time"], sunset["end_time"], sunset["duration_minutes"]) == ("17:00:00", "20:00:00", 180)


def test_trip_details_include_operator_and_registered_map_link(
    client: TestClient, showcase: psycopg.Connection
) -> None:
    details = [client.get(f"/trips/{trip['id']}").json() for trip in client.get("/trips").json()]

    assert {trip["operator_name_en"] for trip in details} == {"Horizon Sail", "Coral Depths"}
    assert all("تجريبي" not in trip["operator_name"] for trip in details)
    assert all(trip["description"] and "description_en" not in trip for trip in details)
    assert all(trip["amenities"] for trip in details)
    assert {trip["marina_maps_url"] for trip in details} <= REGISTERED_MAPS_URLS
    assert all(trip["marina_id"] for trip in details)
    assert len({trip["marina_maps_url"] for trip in details}) == 6


def test_responses_exclude_confidential_owner_data(client: TestClient, showcase: psycopg.Connection) -> None:
    trip_id = client.get("/trips").json()[0]["id"]
    texts = client.get("/trips").text + client.get(f"/trips/{trip_id}").text

    for private_value in ["example.com", "showcase-owner", "Showcase Operator", "firebase", "email", "user_id"]:
        assert private_value not in texts


def test_showcase_seed_is_idempotent_and_owned_by_showcase_operators(showcase: psycopg.Connection) -> None:
    load_seed(showcase, SHOWCASE_SEED_FILE)

    rows = showcase.execute(
        """
        SELECT u.firebase_uid, count(*)
        FROM trip_listings l
        JOIN boat_owners o ON o.owner_id = l.owner_id
        JOIN users u ON u.user_id = o.user_id
        WHERE l.is_showcase
        GROUP BY u.firebase_uid
        ORDER BY u.firebase_uid
        """
    ).fetchall()
    assert rows == [("showcase-owner-001", 4), ("showcase-owner-002", 2)]


def test_showcase_seed_does_not_change_other_listings(db: psycopg.Connection) -> None:
    load_seed(db, DEMO_SEED_FILE)
    before = db.execute("SELECT * FROM trip_listings ORDER BY listing_id").fetchall()

    load_seed(db, SHOWCASE_SEED_FILE)

    after = db.execute("SELECT * FROM trip_listings WHERE NOT is_showcase ORDER BY listing_id").fetchall()
    assert [row[:8] for row in after] == [row[:8] for row in before]


def test_only_published_scheduled_eligible_listings_are_visible(
    client: TestClient, showcase: psycopg.Connection
) -> None:
    unverified = insert_listing(showcase, "published", time(9), time(12))
    hidden = [
        insert_listing(showcase, "draft", time(9), time(12)),
        insert_listing(showcase, "archived", time(9), time(12)),
        insert_listing(showcase, "published", None, None),
        unverified,
    ]
    visible = insert_listing(showcase, "published", time(16), time(18))
    for listing_id in (*hidden[:3], visible):
        make_bookable(showcase, listing_id)

    listed_ids = {trip["id"] for trip in client.get("/trips").json()}

    assert visible in listed_ids
    assert not listed_ids & set(hidden)
    for listing_id in hidden:
        assert client.get(f"/trips/{listing_id}").status_code == 404
    assert client.get(f"/trips/{visible}").json()["is_showcase"] is False


def test_unknown_trip_returns_404(client: TestClient) -> None:
    response = client.get("/trips/999999")

    assert response.status_code == 404
    assert response.json() == {"detail": "Trip not found"}


@pytest.mark.parametrize("trip_id", ["0", "-1", "abc", "9223372036854775808"])
def test_invalid_trip_id_is_rejected(client: TestClient, trip_id: str) -> None:
    response = client.get(f"/trips/{trip_id}")

    assert response.status_code == 422
    assert response.json()["errors"][0]["field"] == "path.trip_id"


def test_unavailable_database_returns_503() -> None:
    def broken_connection() -> Iterator[psycopg.Connection]:
        raise psycopg.OperationalError("connection to server failed: password=secret")
        yield

    application = create_app()
    application.dependency_overrides[get_connection] = broken_connection
    with TestClient(application) as test_client:
        response = test_client.get("/trips")

    assert response.status_code == 503
    assert response.json() == {"detail": "Service temporarily unavailable"}


def test_showcase_listings_cannot_be_booked(showcase: psycopg.Connection) -> None:
    customer_id = showcase.execute("SELECT min(user_id) FROM users WHERE role = 'customer'").fetchone()[0]
    listing_id = showcase.execute("SELECT min(listing_id) FROM trip_listings WHERE is_showcase").fetchone()[0]

    with pytest.raises(psycopg.errors.CheckViolation, match="showcase"):
        showcase.execute(
            """
            INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count)
            VALUES (%s, %s, 'shared', '2027-03-01 17:00+03', 1)
            """,
            (customer_id, listing_id),
        )


@pytest.mark.parametrize(("start", "end"), [(time(12), time(9)), (time(9), time(9)), (time(9), None)])
def test_invalid_schedules_are_rejected(db: psycopg.Connection, start: time, end: time | None) -> None:
    load_seed(db, DEMO_SEED_FILE)

    with pytest.raises(psycopg.errors.CheckViolation):
        insert_listing(db, "draft", start, end)


def test_maps_url_must_be_a_google_maps_short_link(db: psycopg.Connection) -> None:
    with pytest.raises(psycopg.errors.CheckViolation):
        db.execute("UPDATE marinas SET maps_url = 'https://example.com/map' WHERE marina_id = 1")


def test_registered_listing_cannot_also_keep_typed_marina_text(showcase: psycopg.Connection) -> None:
    with pytest.raises(psycopg.errors.CheckViolation):
        showcase.execute("UPDATE trip_listings SET marina_location = 'Typed marina'")


def test_seed_command_refuses_outside_development(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("FIREBASE_AUTH_EMULATOR_HOST", raising=False)
    settings = Settings(_env_file=None, database_url="postgresql://test-only@localhost/none", app_env="production")
    monkeypatch.setattr("app.migrations.get_settings", lambda: settings)

    assert main(["seed"]) == 1
