"""Issue #8: trip search, availability, the booking strategies, the booking API and concurrency.

Three kinds of tests live here:
- pure unit tests of the strategies and the schedule policy (no database),
- API tests through FastAPI against a real PostgreSQL schema, with real signed Firebase-style tokens,
- concurrency tests that open independent PostgreSQL connections in parallel threads.
"""

import threading
import uuid
from collections.abc import Callable, Iterator
from dataclasses import dataclass
from datetime import UTC, date, datetime, time, timedelta
from decimal import Decimal
from typing import Any

import psycopg
import pytest
from fastapi.testclient import TestClient
from psycopg.errors import CheckViolation

from app import bookings, eligibility
from app.booking_strategies import (
    Availability,
    BookingRuleError,
    BookingStrategy,
    BookingType,
    DepartureUnavailable,
    FullCharterBookingStrategy,
    Occupancy,
    PricingUnit,
    SharedSeatBookingStrategy,
    check_booking,
    strategy_for,
)
from app.bookings import SAUDI_TIME, BookingRequest, booking_window, departure_times
from app.database import get_connection
from app.grant_admin import grant_admin
from app.migrations import DEMO_SEED_FILE, SHOWCASE_SEED_FILE, load_seed
from tests.conftest import ConnectionFactory, make_bookable
from tests.test_auth import (  # noqa: F401  (trusted_certificates is an autouse fixture)
    CUSTOMER_UID,
    OWNER_UID,
    auth_settings,
    bearer,
    build_client,
    make_token,
    register,
    register_customer,
    register_owner,
    trusted_certificates,
)

CUSTOMER = bearer(make_token(CUSTOMER_UID, "customer.test@example.com"))
OTHER_CUSTOMER_UID = "customerUid0002"
OTHER_CUSTOMER = bearer(make_token(OTHER_CUSTOMER_UID, "customer.two@example.com"))
OWNER = bearer(make_token(OWNER_UID, "owner.test@example.com"))
ADMIN_UID = "adminUid0001"
ADMIN = bearer(make_token(ADMIN_UID, "admin.test@example.com"))
NO_PROFILE = bearer(make_token("noProfileUid01", "nobody@example.com"))

RED_SEA_MARINA = 1  # Registry rows are inserted by migration 0009 in a fixed order.
AL_BUDAI_MARINA = 7
SHARED = SharedSeatBookingStrategy()
CHARTER = FullCharterBookingStrategy()


# === Strategy unit tests (no database) ===========================================================


def occupancy(capacity: int = 10, reserved: int = 0, chartered: bool = False) -> Occupancy:
    return Occupancy(capacity=capacity, reserved_seats=reserved, has_full_charter=chartered)


def test_shared_price_is_per_seat_and_charter_price_is_per_boat() -> None:
    assert SHARED.total_price(Decimal("175.50"), 3) == Decimal("526.50")
    assert CHARTER.total_price(Decimal("1200.00"), 3) == Decimal("1200.00")
    assert CHARTER.total_price(Decimal("1200.00"), 9) == Decimal("1200.00")
    assert (SHARED.pricing_unit, CHARTER.pricing_unit) == ("per_seat", "per_boat")


def test_the_same_departure_gets_different_answers_from_each_strategy() -> None:
    """Why Strategy: one occupancy, two sets of rules. A partly sold boat still sells seats but cannot be chartered."""
    partly_sold = occupancy(capacity=10, reserved=4)

    assert SHARED.availability(partly_sold) == Availability(True, 6, 6)
    assert CHARTER.availability(partly_sold) == Availability(False, 6, 0, "has_shared_bookings")


@pytest.mark.parametrize(
    ("strategy", "state", "expected"),
    [
        (SHARED, occupancy(10, 0), Availability(True, 10, 10)),
        (SHARED, occupancy(10, 10), Availability(False, 0, 0, "sold_out")),
        (SHARED, occupancy(10, 2, chartered=True), Availability(False, 0, 0, "chartered")),
        (CHARTER, occupancy(10, 0), Availability(True, 10, 10)),
        (CHARTER, occupancy(10, 4, chartered=True), Availability(False, 0, 0, "chartered")),
    ],
)
def test_availability_rules(strategy: BookingStrategy, state: Occupancy, expected: Availability) -> None:
    assert strategy.availability(state) == expected


@pytest.mark.parametrize("strategy", [SHARED, CHARTER])
@pytest.mark.parametrize("seats", [0, -1, 11])
def test_party_size_must_fit_the_boat(strategy: BookingStrategy, seats: int) -> None:
    with pytest.raises(BookingRuleError):
        check_booking(strategy, occupancy(capacity=10), seats)


def test_shared_booking_cannot_take_more_than_the_seats_left() -> None:
    assert check_booking(SHARED, occupancy(10, 7), 3).remaining_seats == 3
    with pytest.raises(DepartureUnavailable) as refused:
        check_booking(SHARED, occupancy(10, 8), 3)
    assert refused.value.availability.reason == "not_enough_seats"
    assert refused.value.availability.remaining_seats == 2


def test_a_charter_party_may_be_smaller_than_the_boat() -> None:
    assert check_booking(CHARTER, occupancy(10), 4).available


def test_strategy_is_chosen_by_booking_type() -> None:
    assert isinstance(strategy_for("shared"), SharedSeatBookingStrategy)
    assert isinstance(strategy_for("full_charter"), FullCharterBookingStrategy)


def test_new_rules_plug_in_without_changing_the_checks() -> None:
    """Why Strategy: `check_booking` works with any object that follows the protocol."""

    class GroupsOfTwoOrMore:
        booking_type: BookingType = "shared"
        pricing_unit: PricingUnit = "per_seat"

        def availability(self, state: Occupancy) -> Availability:
            return SHARED.availability(state)

        def validate_party_size(self, seats: int, capacity: int) -> None:
            if seats < 2:
                raise BookingRuleError("Groups only")

        def total_price(self, unit_price: Decimal, seats: int) -> Decimal:
            return unit_price * seats

    with pytest.raises(BookingRuleError, match="Groups only"):
        check_booking(GroupsOfTwoOrMore(), occupancy(), 1)
    assert check_booking(GroupsOfTwoOrMore(), occupancy(), 2).available


# === Schedule policy (no database) ===============================================================


def test_departures_use_saudi_local_time() -> None:
    departure, back = departure_times(date(2030, 1, 1), time(17, 0), time(19, 30))
    assert departure.astimezone(UTC) == datetime(2030, 1, 1, 14, 0, tzinfo=UTC)
    assert back - departure == timedelta(hours=2, minutes=30)


def test_booking_window_follows_the_saudi_date() -> None:
    # 22:30 UTC on 29 November is already 01:30 on 30 November in Saudi Arabia.
    window = booking_window(datetime(2026, 11, 29, 22, 30, tzinfo=UTC))
    assert window.first == date(2026, 12, 1)
    assert window.last == date(2026, 11, 30) + timedelta(days=bookings.BOOKING_WINDOW_DAYS)
    assert not window.contains(date(2026, 11, 30))


# === Fixtures for API and database tests =========================================================


def first_day() -> date:
    return booking_window().first


def insert_listing(
    db: psycopg.Connection,
    *,
    booking_type: str | None = "shared",
    capacity: int = 10,
    price: str = "150.00",
    status: str = "published",
    title: str = "رحلة غروب",
    marina_id: int = RED_SEA_MARINA,
    trip_type: str = "leisure_cruise",
    showcase: bool = False,
) -> int:
    """A listing of a new owner whose account, boat and captain are verified."""
    user_id = db.execute(
        "INSERT INTO users (firebase_uid, full_name, email, role) VALUES (%s, 'Owner', %s, 'boat_owner') "
        "RETURNING user_id",
        (f"owner-{uuid.uuid4().hex[:12]}", f"{uuid.uuid4().hex}@example.com"),
    ).fetchone()[0]
    owner_id = db.execute(
        "INSERT INTO boat_owners (user_id, business_name) VALUES (%s, 'قوارب الاختبار') RETURNING owner_id", (user_id,)
    ).fetchone()[0]
    listing_id = db.execute(
        """
        INSERT INTO trip_listings (
            owner_id, title, trip_type, booking_type, price, capacity, marina_id, status, start_time,
            end_time, is_showcase, description
        )
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s, '17:00', '19:00', %s, 'وصف الرحلة')
        RETURNING listing_id
        """,
        (owner_id, title, trip_type, booking_type, price, capacity, marina_id, status, showcase),
    ).fetchone()[0]
    make_bookable(db, listing_id)
    return listing_id


def insert_customer(db: psycopg.Connection) -> int:
    token = uuid.uuid4().hex[:12]
    return db.execute(
        "INSERT INTO users (firebase_uid, full_name, email, role) VALUES (%s, 'Customer', %s, 'customer') "
        "RETURNING user_id",
        (f"customer-{token}", f"{token}@example.com"),
    ).fetchone()[0]


def active_seats(db: psycopg.Connection, listing_id: int) -> int:
    return db.execute(
        "SELECT coalesce(sum(seat_count), 0) FROM bookings WHERE listing_id = %s AND status <> 'cancelled'",
        (listing_id,),
    ).fetchone()[0]


def body(trip_id: int, seats: int = 2, booking_type: str = "shared", day: date | None = None, **extra: Any) -> dict:
    return {
        "trip_id": trip_id,
        "departure_date": (day or first_day()).isoformat(),
        "seat_count": seats,
        "booking_type": booking_type,
        "request_id": str(uuid.uuid4()),
        **extra,
    }


@pytest.fixture
def client(db: psycopg.Connection) -> Iterator[TestClient]:
    with build_client(db, auth_settings()) as test_client:
        register_customer(test_client)
        register_customer(test_client, OTHER_CUSTOMER_UID, "customer.two@example.com")
        register_owner(test_client)
        assert register(test_client, ADMIN_UID, "admin.test@example.com", full_name="Admin", role="customer").status_code == 201
        grant_admin(db, "admin.test@example.com")
        yield test_client


# === Search and filters ==========================================================================


@pytest.fixture
def catalogue(db: psycopg.Connection) -> dict[str, int]:
    return {
        "sunset": insert_listing(db, title="رحلة غروب Sunset cruise", price="150", capacity=12),
        "charter": insert_listing(
            db, booking_type="full_charter", title="يخت خاص Private yacht", price="2400", capacity=8,
            marina_id=AL_BUDAI_MARINA,
        ),
        "fishing": insert_listing(
            db, title="صيد 100% ممتع Fishing morning", price="300", capacity=6, trip_type="fishing",
        ),
        "draft": insert_listing(db, title="Draft sunset", status="draft"),
        "archived": insert_listing(db, title="Archived sunset", status="archived"),
    }


def ids(response: Any) -> set[int]:
    assert response.status_code == 200, response.text
    return {trip["id"] for trip in response.json()}


def test_browsing_without_filters_shows_only_published_trips(client: TestClient, catalogue: dict[str, int]) -> None:
    assert ids(client.get("/trips")) == {catalogue["sunset"], catalogue["charter"], catalogue["fishing"]}


@pytest.mark.parametrize(
    ("params", "expected"),
    [
        ({"q": "sunset"}, {"sunset"}),
        ({"q": "SUNSET"}, {"sunset"}),
        ({"q": "غروب"}, {"sunset"}),
        ({"q": "corniche"}, {"charter"}),
        ({"q": "100%"}, {"fishing"}),
        ({"q": "%"}, {"fishing"}),
        ({"q": "_"}, set()),
        ({"marina": "مرسى البضيع، الكورنيش الجنوبي، جدة"}, {"charter"}),
        ({"marina": "Red Sea Marina, North Obhur, Jeddah"}, {"sunset", "fishing"}),
        ({"booking_type": "full_charter"}, {"charter"}),
        ({"booking_type": "shared"}, {"sunset", "fishing"}),
        ({"trip_type": "fishing"}, {"fishing"}),
        ({"min_price": "200", "max_price": "500"}, {"fishing"}),
        ({"max_price": "150"}, {"sunset"}),
        ({"min_capacity": "8"}, {"sunset", "charter"}),
        ({"min_capacity": "8", "booking_type": "shared", "q": "cruise"}, {"sunset"}),
    ],
)
def test_search_and_filters(
    client: TestClient, catalogue: dict[str, int], params: dict[str, str], expected: set[str]
) -> None:
    assert ids(client.get("/trips", params=params)) == {catalogue[name] for name in expected}


@pytest.mark.parametrize(
    "params",
    [
        {"min_price": "500", "max_price": "100"},
        {"min_price": "-1"},
        {"min_capacity": "0"},
        {"booking_type": "group"},
        {"trip_type": "racing"},
        {"q": "x" * 101},
        {"min_price": "abc"},
    ],
)
def test_invalid_search_parameters_return_422(client: TestClient, params: dict[str, str]) -> None:
    assert client.get("/trips", params=params).status_code == 422


def test_hidden_trips_never_match_a_search(client: TestClient, catalogue: dict[str, int]) -> None:
    assert ids(client.get("/trips", params={"q": "Draft"})) == set()
    assert ids(client.get("/trips", params={"q": "Archived"})) == set()


def test_filter_options_come_from_visible_trips(client: TestClient, catalogue: dict[str, int]) -> None:
    options = client.get("/trips/filters").json()

    assert {marina["name"] for marina in options["marinas"]} == {
        "مرسى البحر الأحمر، أبحر الشمالية، جدة", "مرسى البضيع، الكورنيش الجنوبي، جدة",
    }
    assert (options["min_price_sar"], options["max_price_sar"], options["max_capacity"]) == ("150.00", "2400.00", 12)
    assert options["trip_types"] == ["fishing", "leisure_cruise"]


def test_filter_options_are_empty_without_visible_trips(client: TestClient) -> None:
    assert client.get("/trips/filters").json() == {
        "marinas": [], "trip_types": [], "min_price_sar": None, "max_price_sar": None, "max_capacity": None,
    }


def test_showcase_trips_are_listed_last_and_never_bookable(client: TestClient, db: psycopg.Connection) -> None:
    load_seed(db, DEMO_SEED_FILE)
    load_seed(db, SHOWCASE_SEED_FILE)
    real = insert_listing(db)

    trips = client.get("/trips").json()

    assert trips[0]["id"] == real and trips[0]["is_bookable"] is True
    assert all(trip["is_showcase"] and not trip["is_bookable"] for trip in trips[1:])
    showcase_id = trips[1]["id"]
    assert client.get(f"/trips/{showcase_id}/availability").status_code == 409
    response = client.post("/bookings", headers=CUSTOMER, json=body(showcase_id, booking_type="shared"))
    assert response.status_code == 409
    assert db.execute("SELECT count(*) FROM bookings WHERE listing_id = %s", (showcase_id,)).fetchone() == (0,)


# === Availability and price preview ==============================================================


def test_availability_defaults_to_the_first_bookable_day(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, capacity=12, price="175.50")

    data = client.get(f"/trips/{trip}/availability", params={"seats": 3}).json()

    window = booking_window()
    assert data["date"] == window.first.isoformat()
    assert (data["bookable_from"], data["bookable_until"]) == (window.first.isoformat(), window.last.isoformat())
    assert datetime.fromisoformat(data["departure_at"]) == datetime.combine(window.first, time(17), SAUDI_TIME)
    assert datetime.fromisoformat(data["return_at"]) == datetime.combine(window.first, time(19), SAUDI_TIME)
    assert (data["available"], data["remaining_seats"], data["pricing_unit"]) == (True, 12, "per_seat")
    assert data["quote"] == {"seat_count": 3, "total_price_sar": "526.50", "can_book": True}


def test_availability_counts_active_bookings_of_that_departure_only(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, capacity=10)
    assert client.post("/bookings", headers=CUSTOMER, json=body(trip, seats=7)).status_code == 201
    next_day = first_day() + timedelta(days=1)

    first = client.get(f"/trips/{trip}/availability", params={"seats": 4}).json()
    second = client.get(f"/trips/{trip}/availability", params={"date": next_day.isoformat()}).json()

    assert (first["remaining_seats"], first["quote"]["can_book"]) == (3, False)
    assert second["remaining_seats"] == 10


def test_charter_availability_prices_the_whole_boat(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, booking_type="full_charter", capacity=8, price="2400")

    data = client.get(f"/trips/{trip}/availability", params={"seats": 5}).json()

    assert (data["pricing_unit"], data["max_party_size"]) == ("per_boat", 8)
    assert data["quote"]["total_price_sar"] == "2400.00"


@pytest.mark.parametrize("offset", [-1, 0, bookings.BOOKING_WINDOW_DAYS + 1])
def test_availability_outside_the_booking_window_is_refused(
    client: TestClient, db: psycopg.Connection, offset: int
) -> None:
    trip = insert_listing(db)
    day = datetime.now(SAUDI_TIME).date() + timedelta(days=offset)

    response = client.get(f"/trips/{trip}/availability", params={"date": day.isoformat()})

    assert response.status_code == 422
    assert "Choose a departure date" in response.json()["detail"]


def test_availability_of_hidden_or_unknown_trips_is_404(client: TestClient, db: psycopg.Connection) -> None:
    for status in ("draft", "archived"):
        assert client.get(f"/trips/{insert_listing(db, status=status)}/availability").status_code == 404
    assert client.get("/trips/999999/availability").status_code == 404


def test_party_too_large_for_the_boat_is_a_validation_error(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, capacity=4)
    assert client.get(f"/trips/{trip}/availability", params={"seats": 5}).status_code == 422
    assert client.get(f"/trips/{trip}/availability", params={"seats": 0}).status_code == 422


# === Creating bookings ===========================================================================


def test_customer_books_shared_seats_at_the_server_price(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, price="175.50")

    response = client.post("/bookings", headers=CUSTOMER, json=body(trip, seats=3))

    assert response.status_code == 201, response.text
    booking = response.json()
    assert booking["status"] == "pending"
    assert (booking["seat_count"], booking["unit_price_sar"], booking["total_price_sar"]) == (3, "175.50", "526.50")
    assert booking["pricing_unit"] == "per_seat"
    assert booking["can_cancel"] is True
    assert datetime.fromisoformat(booking["departure_at"]) == datetime.combine(first_day(), time(17), SAUDI_TIME)
    assert "user_id" not in booking and "request_id" not in booking
    assert active_seats(db, trip) == 3


def test_charter_costs_the_boat_price_whatever_the_party_size(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, booking_type="full_charter", capacity=8, price="2400")

    booking = client.post("/bookings", headers=CUSTOMER, json=body(trip, 3, "full_charter")).json()

    assert (booking["total_price_sar"], booking["pricing_unit"], booking["seat_count"]) == ("2400.00", "per_boat", 3)
    second = client.post("/bookings", headers=OTHER_CUSTOMER, json=body(trip, 1, "full_charter"))
    assert second.status_code == 409
    assert second.json()["detail"] == "This departure has been chartered"


@pytest.mark.parametrize(
    "field",
    [{"status": "confirmed"}, {"total_price_sar": "1"}, {"user_id": 1}, {"payment_status": "held"}],
)
def test_client_cannot_set_server_owned_fields(client: TestClient, db: psycopg.Connection, field: dict) -> None:
    trip = insert_listing(db)
    assert client.post("/bookings", headers=CUSTOMER, json=body(trip, **field)).status_code == 422
    assert active_seats(db, trip) == 0


@pytest.mark.parametrize(
    "change",
    [
        {"seat_count": 0},
        {"seat_count": -2},
        {"seat_count": "many"},
        {"booking_type": "group"},
        {"departure_date": "2030-02-30"},
        {"request_id": "not-a-uuid"},
        {"trip_id": 0},
    ],
)
def test_invalid_booking_requests_return_422(client: TestClient, db: psycopg.Connection, change: dict) -> None:
    trip = insert_listing(db)
    response = client.post("/bookings", headers=CUSTOMER, json=body(trip) | change)
    assert response.status_code == 422


@pytest.mark.parametrize("offset", [-3, 0, bookings.BOOKING_WINDOW_DAYS + 1])
def test_past_today_and_too_distant_dates_are_refused(client: TestClient, db: psycopg.Connection, offset: int) -> None:
    trip = insert_listing(db)
    day = datetime.now(SAUDI_TIME).date() + timedelta(days=offset)

    response = client.post("/bookings", headers=CUSTOMER, json=body(trip, day=day))

    assert response.status_code == 422
    assert active_seats(db, trip) == 0


def test_last_day_of_the_window_can_be_booked(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    response = client.post("/bookings", headers=CUSTOMER, json=body(trip, day=booking_window().last))
    assert response.status_code == 201


def test_party_larger_than_the_boat_is_refused(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, capacity=6)
    response = client.post("/bookings", headers=CUSTOMER, json=body(trip, seats=7))
    assert response.status_code == 422
    assert response.json()["detail"] == "This boat takes at most 6 passengers"


def test_mismatched_booking_type_is_refused(client: TestClient, db: psycopg.Connection) -> None:
    shared = insert_listing(db, booking_type="shared")
    charter = insert_listing(db, booking_type="full_charter")

    assert client.post("/bookings", headers=CUSTOMER, json=body(shared, 2, "full_charter")).status_code == 409
    assert client.post("/bookings", headers=CUSTOMER, json=body(charter, 2, "shared")).status_code == 409
    assert active_seats(db, shared) + active_seats(db, charter) == 0


@pytest.mark.parametrize("status", ["draft", "archived"])
def test_unpublished_listings_cannot_be_booked(client: TestClient, db: psycopg.Connection, status: str) -> None:
    trip = insert_listing(db, status=status)
    assert client.post("/bookings", headers=CUSTOMER, json=body(trip)).status_code == 404


def test_listing_without_booking_type_is_not_public(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, booking_type=None)
    assert client.post("/bookings", headers=CUSTOMER, json=body(trip)).status_code == 404


def test_exact_capacity_then_sold_out(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, capacity=10)

    assert client.post("/bookings", headers=CUSTOMER, json=body(trip, seats=6)).status_code == 201
    too_many = client.post("/bookings", headers=OTHER_CUSTOMER, json=body(trip, seats=5))
    assert too_many.status_code == 409
    assert too_many.json()["detail"] == "Not enough seats are left on this departure"
    assert client.post("/bookings", headers=OTHER_CUSTOMER, json=body(trip, seats=4)).status_code == 201
    sold_out = client.post("/bookings", headers=CUSTOMER, json=body(trip, seats=1))
    assert sold_out.status_code == 409
    assert sold_out.json()["detail"] == "This departure is sold out"
    assert active_seats(db, trip) == 10
    assert client.get(f"/trips/{trip}/availability").json()["unavailable_reason"] == "sold_out"


def test_the_database_refuses_a_mismatched_type_even_without_the_api(db: psycopg.Connection) -> None:
    trip = insert_listing(db, booking_type="shared")
    with pytest.raises(CheckViolation, match="is booked as shared"):
        db.execute(
            "INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count) "
            "VALUES (%s, %s, 'full_charter', %s, 1)",
            (insert_customer(db), trip, datetime.combine(first_day(), time(17), SAUDI_TIME)),
        )


# === Repeated requests ===========================================================================


def test_repeating_a_request_returns_the_first_booking(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    request = body(trip, seats=2)

    first = client.post("/bookings", headers=CUSTOMER, json=request)
    retry = client.post("/bookings", headers=CUSTOMER, json=request)

    assert (first.status_code, retry.status_code) == (201, 200)
    assert first.json()["id"] == retry.json()["id"]
    assert active_seats(db, trip) == 2


def test_reusing_a_request_id_for_another_booking_is_refused(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    request = body(trip, seats=2)
    client.post("/bookings", headers=CUSTOMER, json=request)

    assert client.post("/bookings", headers=CUSTOMER, json=request | {"seat_count": 3}).status_code == 409
    assert active_seats(db, trip) == 2


def test_request_ids_are_scoped_to_the_customer(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    request = body(trip, seats=1)
    assert client.post("/bookings", headers=CUSTOMER, json=request).status_code == 201
    assert client.post("/bookings", headers=OTHER_CUSTOMER, json=request).status_code == 201


# === Authentication and isolation ================================================================


@pytest.mark.parametrize(
    ("method", "path"),
    [("get", "/bookings"), ("post", "/bookings"), ("get", "/bookings/1"), ("post", "/bookings/1/cancel")],
)
def test_booking_endpoints_require_a_token(client: TestClient, method: str, path: str) -> None:
    assert client.request(method, path, json={}).status_code == 401
    bad = {"Authorization": "Bearer not-a-real-token"}
    assert client.request(method, path, headers=bad, json={}).status_code == 401


@pytest.mark.parametrize("headers", [OWNER, ADMIN, NO_PROFILE])
def test_only_customers_can_book(client: TestClient, db: psycopg.Connection, headers: dict[str, str]) -> None:
    trip = insert_listing(db)
    assert client.post("/bookings", headers=headers, json=body(trip)).status_code == 403
    assert client.get("/bookings", headers=headers).status_code == 403
    assert active_seats(db, trip) == 0


def test_customers_only_see_their_own_bookings(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    mine = client.post("/bookings", headers=CUSTOMER, json=body(trip)).json()
    theirs = client.post("/bookings", headers=OTHER_CUSTOMER, json=body(trip)).json()

    assert [booking["id"] for booking in client.get("/bookings", headers=CUSTOMER).json()] == [mine["id"]]
    assert client.get(f"/bookings/{mine['id']}", headers=CUSTOMER).status_code == 200
    assert client.get(f"/bookings/{theirs['id']}", headers=CUSTOMER).status_code == 404
    assert client.post(f"/bookings/{theirs['id']}/cancel", headers=CUSTOMER).status_code == 404
    assert client.get(f"/bookings/{theirs['id']}", headers=OTHER_CUSTOMER).json()["status"] == "pending"


def test_history_lists_latest_departure_first_with_statuses(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    later = client.post("/bookings", headers=CUSTOMER, json=body(trip, day=first_day() + timedelta(days=5))).json()
    sooner = client.post("/bookings", headers=CUSTOMER, json=body(trip)).json()
    client.post(f"/bookings/{sooner['id']}/cancel", headers=CUSTOMER)

    history = client.get("/bookings", headers=CUSTOMER).json()

    assert [(item["id"], item["status"]) for item in history] == [(later["id"], "pending"), (sooner["id"], "cancelled")]
    assert history[0]["trip_title"] == "رحلة غروب" and "trip_title_en" not in history[0]


# === Cancellation ================================================================================


def test_cancelling_releases_the_seats_and_is_repeatable(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, capacity=4)
    booking = client.post("/bookings", headers=CUSTOMER, json=body(trip, seats=4)).json()
    assert client.post("/bookings", headers=OTHER_CUSTOMER, json=body(trip, seats=1)).status_code == 409

    cancelled = client.post(f"/bookings/{booking['id']}/cancel", headers=CUSTOMER)
    again = client.post(f"/bookings/{booking['id']}/cancel", headers=CUSTOMER)

    assert cancelled.status_code == again.status_code == 200
    assert cancelled.json()["status"] == "cancelled" and cancelled.json()["cancelled_at"] is not None
    assert cancelled.json()["can_cancel"] is False
    assert client.post("/bookings", headers=OTHER_CUSTOMER, json=body(trip, seats=4)).status_code == 201


def test_cancelling_a_charter_reopens_the_departure(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, booking_type="full_charter")
    booking = client.post("/bookings", headers=CUSTOMER, json=body(trip, 2, "full_charter")).json()
    client.post(f"/bookings/{booking['id']}/cancel", headers=CUSTOMER)
    assert client.post("/bookings", headers=OTHER_CUSTOMER, json=body(trip, 5, "full_charter")).status_code == 201


@pytest.mark.parametrize(("status", "days"), [("pending", -1), ("confirmed", -1), ("completed", -2)])
def test_departed_or_completed_bookings_cannot_be_cancelled(
    client: TestClient, db: psycopg.Connection, status: str, days: int
) -> None:
    trip = insert_listing(db)
    user_id = db.execute("SELECT user_id FROM users WHERE firebase_uid = %s", (CUSTOMER_UID,)).fetchone()[0]
    departed = datetime.now(UTC) + timedelta(days=days)
    booking_id = db.execute(
        "INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count, status) "
        "VALUES (%s, %s, 'shared', %s, 1, %s) RETURNING booking_id",
        (user_id, trip, departed, status),
    ).fetchone()[0]

    response = client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER)

    assert response.status_code == 409
    assert client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()["can_cancel"] is False


def test_unknown_booking_is_404_and_invalid_id_is_422(client: TestClient) -> None:
    assert client.get("/bookings/999999", headers=CUSTOMER).status_code == 404
    assert client.get("/bookings/0", headers=CUSTOMER).status_code == 422
    assert client.post("/bookings/abc/cancel", headers=CUSTOMER).status_code == 422


# === Concurrency against real PostgreSQL =========================================================
# Every worker opens its own connection, all start together behind a barrier, and the result is checked in
# the database. These would fail with a plain read-then-insert: several workers would see the same free seats.

WORKERS = 8


@dataclass
class RaceResult:
    created: list[int]
    refused: list[Exception]


def race(connect: ConnectionFactory, attempts: list[Callable[[psycopg.Connection], int]]) -> RaceResult:
    barrier = threading.Barrier(len(attempts))
    result = RaceResult([], [])
    lock = threading.Lock()

    def run(attempt: Callable[[psycopg.Connection], int]) -> None:
        with connect() as connection:
            barrier.wait()
            try:
                booking_id = attempt(connection)
            except Exception as error:  # noqa: BLE001  (collected and asserted on below)
                with lock:
                    result.refused.append(error)
            else:
                with lock:
                    result.created.append(booking_id)

    threads = [threading.Thread(target=run, args=(attempt,)) for attempt in attempts]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join(timeout=60)
    assert not any(thread.is_alive() for thread in threads), "a booking transaction never finished"
    return result


def book(trip_id: int, user_id: int, seats: int, booking_type: BookingType = "shared", request_id: uuid.UUID | None = None):
    request = BookingRequest(
        trip_id=trip_id,
        departure_date=first_day(),
        seat_count=seats,
        booking_type=booking_type,
        request_id=request_id or uuid.uuid4(),
    )

    def attempt(connection: psycopg.Connection) -> int:
        return bookings.create_booking(connection, user_id, request)[0].id

    return attempt


def assert_only_unavailable(result: RaceResult) -> None:
    assert all(isinstance(error, DepartureUnavailable) for error in result.refused), result.refused


def test_concurrent_shared_bookings_never_exceed_capacity(db: psycopg.Connection, connect: ConnectionFactory) -> None:
    trip = insert_listing(db, capacity=10)
    customers = [insert_customer(db) for _ in range(WORKERS)]

    result = race(connect, [book(trip, customer, 3) for customer in customers])

    assert len(result.created) == 3  # 3 × 3 = 9 seats; a fourth booking would need 12.
    assert len(result.refused) == WORKERS - 3
    assert_only_unavailable(result)
    assert active_seats(db, trip) == 9


def test_the_last_seat_goes_to_exactly_one_customer(db: psycopg.Connection, connect: ConnectionFactory) -> None:
    trip = insert_listing(db, capacity=5)
    first = insert_customer(db)
    book(trip, first, 4)(db)

    result = race(connect, [book(trip, insert_customer(db), 1) for _ in range(WORKERS)])

    assert len(result.created) == 1
    assert_only_unavailable(result)
    assert active_seats(db, trip) == 5


def test_two_customers_cannot_both_charter_a_departure(db: psycopg.Connection, connect: ConnectionFactory) -> None:
    trip = insert_listing(db, booking_type="full_charter", capacity=8)

    result = race(connect, [book(trip, insert_customer(db), 2, "full_charter") for _ in range(WORKERS)])

    assert len(result.created) == 1
    assert_only_unavailable(result)
    assert db.execute(
        "SELECT count(*) FROM bookings WHERE listing_id = %s AND status <> 'cancelled'", (trip,)
    ).fetchone() == (1,)


def test_shared_seats_and_a_charter_cannot_both_win_a_departure(
    db: psycopg.Connection, connect: ConnectionFactory
) -> None:
    """At database level, on a listing whose type does not restrict either kind of booking (created before
    Issue #6): whichever commits first wins, the trigger refuses the other kind."""
    trip = insert_listing(db, booking_type=None, capacity=10)
    departure = datetime.combine(first_day(), time(17), SAUDI_TIME)

    def insert(booking_type: str, seats: int) -> Callable[[psycopg.Connection], int]:
        def attempt(connection: psycopg.Connection) -> int:
            with connection.transaction():
                return connection.execute(
                    "INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count) "
                    "VALUES (%s, %s, %s, %s, %s) RETURNING booking_id",
                    (insert_customer(db), trip, booking_type, departure, seats),
                ).fetchone()[0]

        return attempt

    result = race(connect, [insert("full_charter", 4), insert("shared", 2), insert("full_charter", 3), insert("shared", 1)])

    kinds = {row[0] for row in db.execute("SELECT booking_type FROM bookings WHERE listing_id = %s", (trip,))}
    assert len(kinds) == 1, "a charter and shared seats were both booked on one departure"
    if kinds == {"full_charter"}:
        assert len(result.created) == 1
    assert all(isinstance(error, CheckViolation) for error in result.refused)


def test_repeated_request_sent_in_parallel_books_once(db: psycopg.Connection, connect: ConnectionFactory) -> None:
    trip = insert_listing(db, capacity=10)
    customer = insert_customer(db)
    request_id = uuid.uuid4()

    result = race(connect, [book(trip, customer, 2, request_id=request_id) for _ in range(WORKERS)])

    assert result.refused == []
    assert len(set(result.created)) == 1
    assert active_seats(db, trip) == 2


def test_cancelling_while_others_book_never_oversells(db: psycopg.Connection, connect: ConnectionFactory) -> None:
    trip = insert_listing(db, capacity=4)
    holder = insert_customer(db)
    held = book(trip, holder, 4)(db)

    def cancel(connection: psycopg.Connection) -> int:
        return bookings.cancel_booking(connection, holder, held).id

    result = race(connect, [cancel, *[book(trip, insert_customer(db), 2) for _ in range(WORKERS - 1)]])

    assert active_seats(db, trip) <= 4
    assert held in result.created  # The cancellation itself always succeeds.
    assert_only_unavailable(result)


def test_concurrent_http_requests_cannot_oversell(
    db: psycopg.Connection, connect: ConnectionFactory, database_url: str
) -> None:
    """The whole API path: each request gets its own PostgreSQL connection, as in production."""

    def own_connection() -> Iterator[psycopg.Connection]:
        with connect() as connection:
            yield connection

    with build_client(db, auth_settings()) as setup:
        register_customer(setup)
    trip = insert_listing(db, capacity=5)
    barrier = threading.Barrier(WORKERS)
    statuses: list[int] = []
    lock = threading.Lock()

    def post() -> None:
        with build_client(None, auth_settings()) as client:
            client.app.dependency_overrides[get_connection] = own_connection
            barrier.wait()
            response = client.post("/bookings", headers=CUSTOMER, json=body(trip, seats=2))
        with lock:
            statuses.append(response.status_code)

    threads = [threading.Thread(target=post) for _ in range(WORKERS)]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join(timeout=60)

    assert sorted(statuses) == [201, 201] + [409] * (WORKERS - 2)
    assert active_seats(db, trip) == 4


# === Verification requirements ===================================================================

INVALIDATIONS = {
    "owner suspended": "UPDATE boat_owners SET suspended_at = now(), suspension_note = 'Fraud check' "
    "WHERE owner_id = (SELECT owner_id FROM trip_listings WHERE listing_id = %(trip)s)",
    "boat suspended": "UPDATE boats SET suspended_at = now(), suspension_note = 'Failed inspection' "
    "WHERE boat_id = (SELECT boat_id FROM trip_listings WHERE listing_id = %(trip)s)",
    "boat sent back to review": "UPDATE boats SET review_status = 'pending_review', reviewed_by_admin_id = NULL, "
    "reviewed_at = NULL WHERE boat_id = (SELECT boat_id FROM trip_listings WHERE listing_id = %(trip)s)",
    "captain license expired": "UPDATE documents SET expiry_date = current_date - 1 "
    "WHERE captain_id = (SELECT captain_id FROM trip_listings WHERE listing_id = %(trip)s)",
    "identity document revoked": "UPDATE documents SET validation_status = 'revoked', review_note = 'Forged' "
    "WHERE document_type = 'owner_id' AND owner_id = (SELECT owner_id FROM trip_listings WHERE listing_id = %(trip)s)",
    "listing suspended": "UPDATE trip_listings SET status = 'suspended', moderation_note = 'Complaints' "
    "WHERE listing_id = %(trip)s",
}


@pytest.mark.parametrize("change", INVALIDATIONS)
def test_trip_whose_requirements_lapse_is_hidden_and_unbookable_but_bookings_stay(
    client: TestClient, db: psycopg.Connection, change: str
) -> None:
    trip = insert_listing(db)
    booking = client.post("/bookings", headers=CUSTOMER, json=body(trip))
    assert booking.status_code == 201

    db.execute(INVALIDATIONS[change], {"trip": trip})

    assert trip not in ids(client.get("/trips"))
    assert client.get(f"/trips/{trip}").status_code == 404
    assert client.get(f"/trips/{trip}/availability").status_code == 404
    assert client.post("/bookings", headers=OTHER_CUSTOMER, json=body(trip)).status_code == 404
    kept = client.get(f"/bookings/{booking.json()['id']}", headers=CUSTOMER)
    assert (kept.status_code, kept.json()["status"]) == (200, "pending")


def test_published_listing_of_an_unverified_owner_is_not_bookable(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    db.execute("UPDATE trip_listings SET boat_id = NULL WHERE listing_id = %s", (trip,))

    assert client.post("/bookings", headers=CUSTOMER, json=body(trip)).status_code == 404


def test_booking_waiting_on_a_suspension_in_progress_is_refused(
    db: psycopg.Connection, connect: ConnectionFactory
) -> None:
    trip = insert_listing(db)
    owner = db.execute("SELECT owner_id FROM trip_listings WHERE listing_id = %s", (trip,)).fetchone()[0]
    outcome: list[object] = []

    with connect() as admin:
        with admin.transaction():
            eligibility.lock_listings(admin, "owner_id", owner)
            admin.execute(
                "UPDATE boat_owners SET suspended_at = now(), suspension_note = 'Fraud check' WHERE owner_id = %s",
                (owner,),
            )

            def attempt() -> None:
                with connect() as connection:
                    try:
                        outcome.append(book(trip, insert_customer(connection), 1)(connection))
                    except Exception as error:  # noqa: BLE001  (asserted on below)
                        outcome.append(error)

            thread = threading.Thread(target=attempt)
            thread.start()
            thread.join(timeout=1)
            assert thread.is_alive(), "the booking should wait for the suspension to commit"
        thread.join(timeout=30)

    assert len(outcome) == 1 and isinstance(outcome[0], bookings.TripNotFound)
    assert db.execute("SELECT count(*) FROM bookings").fetchone() == (0,)
