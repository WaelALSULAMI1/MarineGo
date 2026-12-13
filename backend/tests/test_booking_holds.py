"""Issue #14: unpaid booking holds that run out lazily, and listing edits that would break upcoming bookings.

API tests against a real PostgreSQL schema with signed Firebase-style tokens, and races between independent
connections. The server's clock is moved by replacing `utc_now`, so a hold runs out without waiting.
"""

from collections.abc import Callable
from datetime import datetime, timedelta
from typing import Any

import psycopg
import pytest
from fastapi.testclient import TestClient

from app import bookings, fleet, listings
from app.booking_strategies import DepartureUnavailable
from app.config import get_settings
from app.escrow import REFUSALS, EscrowRefused
from app.fleet import BoatInput, BookedCapacity
from app.listings import BookedListingChange, ListingInput
from app.routers.owner import BOAT_CAPACITY_BOOKED, BOOKED_CHANGE, IN_USE, WRONG_STATUS
from tests.conftest import ConnectionFactory, make_eligible
from tests.test_auth import CUSTOMER_UID, OWNER_UID
from tests.test_bookings import (  # noqa: F401  (client and trusted_certificates are fixtures)
    CUSTOMER,
    OTHER_CUSTOMER,
    OTHER_CUSTOMER_UID,
    OWNER,
    client,
    insert_customer,
    race,
    trusted_certificates,
)
from tests.test_bookings import book as booking_attempt
from tests.test_escrow import PEOPLE, booked, clock, end_trip, paid, payment  # noqa: F401  (clock is a fixture)
from tests.test_owner_listings import OTHER_OWNER, valid_body
from tests.test_passengers import book, owned_listing, owners, save, user_id  # noqa: F401  (owners is a fixture)

HOLD = timedelta(minutes=10)
HOLD_EXPIRED = REFUSALS["hold_expired"]
OTHER_MARINA_ID = 2  # Al Lulua Marina, inserted by migration 0009 after the Red Sea Marina


@pytest.fixture(autouse=True)
def ten_minute_hold(monkeypatch: pytest.MonkeyPatch) -> None:
    """The default hold, whatever a local .env says."""
    monkeypatch.setattr(get_settings(), "booking_hold_minutes", 10)


def hold_end(db: psycopg.Connection, booking_id: int) -> datetime:
    return db.execute("SELECT created_at FROM bookings WHERE booking_id = %s", (booking_id,)).fetchone()[0] + HOLD


def stored(db: psycopg.Connection, booking_id: int) -> tuple[Any, ...]:
    """The booking's stored status, payment status and cancellation time."""
    return db.execute(
        "SELECT b.status, p.payment_status, b.cancelled_at FROM bookings b JOIN payment_protections p USING "
        "(booking_id) WHERE b.booking_id = %s",
        (booking_id,),
    ).fetchone()


def notified(db: psycopg.Connection, booking_id: int) -> list[tuple[str, str]]:
    """(firebase uid, notification type) of every notification about the booking."""
    return db.execute(
        "SELECT u.firebase_uid, n.notification_type FROM notifications n JOIN users u USING (user_id) "
        "WHERE n.booking_id = %s ORDER BY n.notification_id",
        (booking_id,),
    ).fetchall()


def remaining(client: TestClient, trip: int) -> int:
    return client.get(f"/trips/{trip}/availability").json()["remaining_seats"]


def reserved(db: psycopg.Connection, trip: int) -> int:
    return db.execute(
        "SELECT coalesce(sum(seat_count), 0) FROM bookings WHERE listing_id = %s AND status <> 'cancelled'", (trip,)
    ).fetchone()[0]


# === Unpaid holds ================================================================================


def test_a_new_booking_shows_when_its_unpaid_hold_ends(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, owned_listing(db))
    booking = client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()

    assert (booking["status"], booking["hold_expired"]) == ("pending", False)
    assert datetime.fromisoformat(booking["hold_expires_at"]) == hold_end(db, booking_id)
    assert booking["hold_seconds_left"] in (599, 600)


def test_the_seconds_left_come_from_the_server_clock(
    client: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    booking_id = book(client, owned_listing(db))
    end = hold_end(db, booking_id)

    clock(end - timedelta(seconds=30, milliseconds=800))
    assert client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()["hold_seconds_left"] == 31
    clock(end)
    view = client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()
    assert (view["status"], view["hold_seconds_left"]) == ("cancelled", None)


def test_an_expired_hold_releases_its_seats_without_any_background_job(
    client: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    trip = owned_listing(db, capacity=4)
    first = book(client, trip, seats=4)
    assert remaining(client, trip) == 0

    clock(hold_end(db, first))
    assert remaining(client, trip) == 4
    assert stored(db, first)[:2] == ("pending", "pending")  # nothing was written yet
    view = client.get(f"/bookings/{first}", headers=CUSTOMER).json()
    assert (view["status"], view["payment"]["status"], view["hold_expired"]) == ("cancelled", "cancelled", True)
    assert not (view["can_pay"] or view["can_cancel"] or view["can_edit_passengers"])
    assert view["hold_expires_at"] is None

    second = book(client, trip, seats=4, headers=OTHER_CUSTOMER)

    assert stored(db, first) == ("cancelled", "cancelled", hold_end(db, first))
    assert reserved(db, trip) == 4
    assert (OWNER_UID, "booking_cancelled") in notified(db, first)
    assert client.get(f"/bookings/{second}", headers=OTHER_CUSTOMER).json()["status"] == "pending"


def test_paying_at_the_end_of_the_hold_is_refused_and_the_expiry_is_kept(
    client: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    _, booking_id = booked(client, db)
    clock(hold_end(db, booking_id))

    response = client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER)
    assert (response.status_code, response.json()["detail"]) == (409, HOLD_EXPIRED)
    assert stored(db, booking_id)[:2] == ("cancelled", "cancelled")

    again = client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER)
    assert (again.status_code, again.json()["detail"]) == (409, HOLD_EXPIRED)
    assert notified(db, booking_id).count((OWNER_UID, "booking_cancelled")) == 1


def test_paying_just_before_the_end_of_the_hold_keeps_the_booking_for_good(
    client: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    trip, booking_id = booked(client, db)
    clock(hold_end(db, booking_id) - timedelta(milliseconds=1))
    assert client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER).status_code == 200

    clock(hold_end(db, booking_id) + timedelta(hours=1))
    book(client, trip, seats=2, headers=OTHER_CUSTOMER)  # releases expired holds of this trip, if any

    view = client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()
    assert (view["status"], view["hold_expires_at"], view["hold_expired"]) == ("confirmed", None, False)
    assert payment(db, booking_id)[:2] == ("confirmed", "held")
    assert reserved(db, trip) == 4


def test_passenger_details_cannot_change_after_the_hold_ends(
    client: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    booking_id = book(client, owned_listing(db))
    clock(hold_end(db, booking_id))

    response = save(client, booking_id, PEOPLE[:2])
    assert (response.status_code, response.json()["detail"]) == (409, HOLD_EXPIRED)
    listing = client.get(f"/bookings/{booking_id}/passengers", headers=CUSTOMER).json()
    assert (listing["status"], listing["can_edit"], listing["submitted"]) == ("cancelled", False, 0)


def test_cancelling_an_expired_hold_keeps_it_reported_as_expired(
    client: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    expired = book(client, owned_listing(db))
    clock(hold_end(db, expired) + timedelta(minutes=1))

    response = client.post(f"/bookings/{expired}/cancel", headers=CUSTOMER)

    assert (response.status_code, response.json()["hold_expired"]) == (200, True)
    assert stored(db, expired) == ("cancelled", "cancelled", hold_end(db, expired))
    assert notified(db, expired).count((OWNER_UID, "booking_cancelled")) == 1


def test_a_cancellation_within_the_hold_is_not_an_expiry(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, owned_listing(db))
    response = client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER)
    assert (response.json()["status"], response.json()["hold_expired"]) == ("cancelled", False)


def test_the_owner_sees_expired_holds_disappear_and_cannot_notify_the_customer_about_them(
    client: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    trip, kept = paid(client, db)
    expired = book(client, trip, seats=1, headers=OTHER_CUSTOMER)
    clock(hold_end(db, expired))

    manifest = client.get(f"/owner/listings/{trip}/manifest", headers=OWNER).json()
    assert [booking["booking_id"] for departure in manifest["departures"] for booking in departure["bookings"]] == [kept]

    cancelled = client.post(f"/owner/bookings/{expired}/cancel", headers=OWNER, json={"reason": "Engine fault"})
    assert cancelled.status_code == 200
    assert stored(db, expired)[:2] == ("cancelled", "cancelled")
    assert notified(db, expired) == [(OWNER_UID, "new_booking"), (OWNER_UID, "booking_cancelled")]


@pytest.mark.parametrize("at_hold_end", [False, True])
def test_a_payment_and_a_booking_for_the_same_seats_at_the_end_of_the_hold(
    client: TestClient,
    db: psycopg.Connection,
    connect: ConnectionFactory,
    clock: Callable[[datetime], None],
    at_hold_end: bool,
) -> None:
    trip, holder = booked(client, db, seats=2, capacity=2)
    end = hold_end(db, holder)
    clock(end if at_hold_end else end - timedelta(milliseconds=1))
    customer = user_id(db, CUSTOMER_UID)

    result = race(connect, [
        lambda c: bookings.pay_booking(c, customer, holder).id,
        booking_attempt(trip, user_id(db, OTHER_CUSTOMER_UID), seats=2),
    ])

    [refused] = result.refused
    if at_hold_end:
        assert isinstance(refused, EscrowRefused) and refused.reason == "hold_expired"
        assert stored(db, holder)[:2] == ("cancelled", "cancelled")
    else:
        assert isinstance(refused, DepartureUnavailable)
        assert payment(db, holder)[:2] == ("confirmed", "held")
    assert reserved(db, trip) == 2


def test_bookings_compete_for_the_seats_an_expired_hold_releases(
    client: TestClient, db: psycopg.Connection, connect: ConnectionFactory, clock: Callable[[datetime], None]
) -> None:
    trip = owned_listing(db, capacity=4)
    holder = book(client, trip, seats=4)
    clock(hold_end(db, holder))

    result = race(connect, [booking_attempt(trip, insert_customer(db), seats=2) for _ in range(6)])

    assert len(result.created) == 2
    assert len(result.refused) == 4 and all(isinstance(error, DepartureUnavailable) for error in result.refused)
    assert reserved(db, trip) == 4
    assert stored(db, holder)[:2] == ("cancelled", "cancelled")
    assert notified(db, holder).count((OWNER_UID, "booking_cancelled")) == 1


# === Listing edits while bookings exist ==========================================================


def owner_id(db: psycopg.Connection) -> int:
    return db.execute("SELECT owner_id FROM boat_owners WHERE user_id = %s", (user_id(db, OWNER_UID),)).fetchone()[0]


def listing_body(db: psycopg.Connection, trip: int, **changes: Any) -> dict[str, Any]:
    """The listing as owned_listing created it (17:00-19:00, shared, 10 seats, Red Sea Marina), with `changes`."""
    boat_id, captain_id = db.execute(
        "SELECT boat_id, captain_id FROM trip_listings WHERE listing_id = %s", (trip,)
    ).fetchone()
    return valid_body(**({"boat_id": boat_id, "captain_id": captain_id} | changes))


def edit(client: TestClient, db: psycopg.Connection, trip: int, headers: dict[str, str] = OWNER, **changes: Any):
    return client.put(f"/owner/listings/{trip}", headers=headers, json=listing_body(db, trip, **changes))


def unpublish(client: TestClient, trip: int) -> None:
    assert client.post(f"/owner/listings/{trip}/unpublish", headers=OWNER).status_code == 200


@pytest.mark.parametrize("change", [
    {"start_time": "16:00"},
    {"end_time": "20:00"},
    {"booking_type": "full_charter"},
    {"marina_id": OTHER_MARINA_ID},
    {"capacity": 2},
    {"trip_type": "fishing"},
    {"boat_id": "another verified boat"},
    {"captain_id": "another verified captain"},
    {"amenities": ["meals"]},  # drinks were offered when the customer booked
])
def test_upcoming_bookings_keep_what_they_were_made_for(
    client: TestClient, db: psycopg.Connection, change: dict[str, Any]
) -> None:
    trip = owned_listing(db)
    db.execute("UPDATE trip_listings SET amenities = '{meals,drinks}' WHERE listing_id = %s", (trip,))
    book(client, trip, seats=3)
    unpublish(client, trip)
    other_boat, other_captain = make_eligible(db, owner_id(db))
    change = {key: {"boat_id": other_boat, "captain_id": other_captain}.get(key, value) if isinstance(value, str)
              and value.startswith("another") else value for key, value in change.items()}
    change.setdefault("amenities", ["meals", "drinks"])

    response = edit(client, db, trip, **change)

    assert (response.status_code, response.json()["detail"]) == (409, BOOKED_CHANGE)
    assert db.execute(
        "SELECT start_time::text, end_time::text, booking_type, marina_id, capacity FROM trip_listings "
        "WHERE listing_id = %s", (trip,),
    ).fetchone() == ("17:00:00", "19:00:00", "shared", 1, 10)


def test_edits_that_keep_what_was_booked_are_allowed_and_the_trip_can_be_published_again(
    client: TestClient, db: psycopg.Connection
) -> None:
    trip = owned_listing(db)
    booking_id = book(client, trip, seats=3)
    before = client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()
    unpublish(client, trip)

    response = edit(client, db, trip, capacity=3, title="Sunset cruise, new route", price_sar="199.00",
                    amenities=["meals"])  # an amenity may be added
    assert response.status_code == 200, response.text
    assert client.post(f"/owner/listings/{trip}/publish", headers=OWNER).status_code == 200

    after = client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()
    for field in ("departure_at", "return_at", "seat_count", "unit_price_sar", "total_price_sar", "booking_type"):
        assert after[field] == before[field], field
    assert after["payment"]["amount_sar"] == before["payment"]["amount_sar"]


def test_a_published_listing_with_bookings_still_reports_that_it_must_be_unpublished(
    client: TestClient, db: psycopg.Connection
) -> None:
    trip = owned_listing(db)
    book(client, trip)
    response = edit(client, db, trip, start_time="16:00")
    assert (response.status_code, response.json()["detail"]) == (409, WRONG_STATUS)


@pytest.mark.parametrize("ended", ["cancelled", "expired", "departed"])
def test_cancelled_expired_and_departed_bookings_do_not_block_an_edit(
    client: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None], ended: str
) -> None:
    if ended == "departed":
        trip, booking_id = paid(client, db)
        end_trip(db, booking_id)
    else:
        trip = owned_listing(db)
        booking_id = book(client, trip, seats=3)
        if ended == "cancelled":
            assert client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER).status_code == 200
        else:
            clock(hold_end(db, booking_id))
    unpublish(client, trip)

    response = edit(client, db, trip, start_time="16:00", booking_type="full_charter", capacity=2)

    assert response.status_code == 200, response.text


def test_other_owners_and_customers_still_cannot_reach_a_booked_listing(
    owners: TestClient, db: psycopg.Connection
) -> None:
    trip = owned_listing(db)
    book(owners, trip)
    unpublish(owners, trip)

    # Without the first owner's boat and captain, which the other owner could not use anyway (422).
    moved = valid_body(start_time="16:00")
    assert owners.put(f"/owner/listings/{trip}", headers=OTHER_OWNER, json=moved).status_code == 404
    assert owners.put(f"/owner/listings/{trip}", headers=CUSTOMER, json=moved).status_code == 403


def test_a_listing_edit_and_a_booking_never_both_succeed_for_a_changed_schedule(
    client: TestClient, db: psycopg.Connection, connect: ConnectionFactory
) -> None:
    owner = owner_id(db)
    for _ in range(5):
        trip = owned_listing(db)
        moved = ListingInput(**listing_body(db, trip, start_time="16:00"))

        def unpublish_and_move(connection: psycopg.Connection, trip: int = trip, moved: ListingInput = moved) -> int:
            listings.change_status(connection, owner, trip, "unpublish")
            listing = listings.update_listing(connection, owner, trip, moved)
            assert listing is not None
            return listing.id

        result = race(connect, [unpublish_and_move, booking_attempt(trip, insert_customer(db), seats=2)])

        start = db.execute("SELECT start_time::text FROM trip_listings WHERE listing_id = %s", (trip,)).fetchone()[0]
        if reserved(db, trip):
            assert start == "17:00:00"
            assert [type(error) for error in result.refused] == [BookedListingChange]
        else:
            assert start == "16:00:00"
            assert [type(error) for error in result.refused] == [bookings.TripNotFound]



# === Boats and captains used by upcoming bookings ================================================


def boat_of(db: psycopg.Connection, trip: int) -> dict[str, Any]:
    boat_id = db.execute("SELECT boat_id FROM trip_listings WHERE listing_id = %s", (trip,)).fetchone()[0]
    name, registration, capacity = db.execute(
        "SELECT name, registration_number, capacity FROM boats WHERE boat_id = %s", (boat_id,)
    ).fetchone()
    return {"id": boat_id, "name": name, "registration_number": registration, "capacity": capacity}


@pytest.mark.parametrize("resource", ["boats", "captains"])
def test_a_boat_or_captain_with_upcoming_bookings_cannot_be_archived(
    client: TestClient, db: psycopg.Connection, resource: str
) -> None:
    trip = owned_listing(db)
    booking_id = book(client, trip)
    unpublish(client, trip)  # no published trip uses it any more, but the booking does
    column = "boat_id" if resource == "boats" else "captain_id"
    item = db.execute(f"SELECT {column} FROM trip_listings WHERE listing_id = %s", (trip,)).fetchone()[0]

    refused = client.post(f"/owner/{resource}/{item}/archive", headers=OWNER)
    assert (refused.status_code, refused.json()["detail"]) == (409, IN_USE)

    assert client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER).status_code == 200
    assert client.post(f"/owner/{resource}/{item}/archive", headers=OWNER).status_code == 204


def test_a_boat_capacity_cannot_drop_below_the_seats_booked_on_it(client: TestClient, db: psycopg.Connection) -> None:
    trip = owned_listing(db)
    book(client, trip, seats=3)
    boat = boat_of(db, trip)
    body = {key: boat[key] for key in ("name", "registration_number")}

    refused = client.put(f"/owner/boats/{boat['id']}", headers=OWNER, json=body | {"capacity": 2})
    assert (refused.status_code, refused.json()["detail"]) == (409, BOAT_CAPACITY_BOOKED)
    assert boat_of(db, trip)["capacity"] == boat["capacity"]

    assert client.put(f"/owner/boats/{boat['id']}", headers=OWNER, json=body | {"capacity": 3}).status_code == 200


def test_a_boat_capacity_change_and_a_booking_never_leave_more_seats_booked_than_the_boat_takes(
    client: TestClient, db: psycopg.Connection, connect: ConnectionFactory
) -> None:
    owner = owner_id(db)
    for _ in range(5):
        trip = owned_listing(db)
        book(client, trip, seats=2)
        boat = boat_of(db, trip)
        smaller = BoatInput(name=boat["name"], registration_number=boat["registration_number"], capacity=3)

        def shrink(connection: psycopg.Connection, boat_id: int = boat["id"], data: BoatInput = smaller) -> int:
            assert fleet.update_boat(connection, owner, boat_id, data) is not None
            return boat_id

        result = race(connect, [shrink, booking_attempt(trip, insert_customer(db), seats=4)])

        assert boat_of(db, trip)["capacity"] >= reserved(db, trip)
        if reserved(db, trip) == 6:
            assert [type(error) for error in result.refused] == [BookedCapacity]
        else:
            # The new capacity sends the boat back to review, so the trip cannot be booked until it is approved.
            assert boat_of(db, trip)["capacity"] == 3
            assert [type(error) for error in result.refused] == [bookings.TripNotFound]
