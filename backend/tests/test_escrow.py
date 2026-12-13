"""Issue #11: simulated payment protection (escrow) — paying, completion by both parties, disputes, cancellations
and refunds.

Unit tests of the rules in app/escrow.py, API tests against a real PostgreSQL schema with signed Firebase-style
tokens, database tests of the constraints and trigger, and races between independent connections. The clock is
moved by replacing `utc_now`, so trips can end without waiting. No real money exists anywhere.
"""

from collections.abc import Callable
from datetime import UTC, date, datetime, time, timedelta
from decimal import Decimal

import psycopg
import pytest
from fastapi.testclient import TestClient
from psycopg.errors import CheckViolation

from app import admin_review, bookings, passengers
from app.bookings import SAUDI_TIME
from app.config import get_settings
from app.escrow import (
    Escrow,
    EscrowRefused,
    customer_confirm_refusal,
    dispute_refusal,
    owner_confirm_refusal,
    pay_refusal,
    status_after_cancellation,
)
from app.migrations import apply_migrations, discover_migrations, load_seed
from tests.conftest import ConnectionFactory
from tests.test_auth import OWNER_UID
from tests.test_bookings import (  # noqa: F401  (client and trusted_certificates are fixtures)
    ADMIN,
    CUSTOMER,
    CUSTOMER_UID,
    OTHER_CUSTOMER,
    OWNER,
    client,
    first_day,
    insert_listing,
    race,
    trusted_certificates,
)
from tests.test_migrations import OLD_DEMO_SEED
from tests.test_passengers import (  # noqa: F401  (owners is a fixture)
    OTHER_OWNER,
    book,
    owned_listing,
    owners,
    person,
    save,
    user_id,
)

DEPARTURE = time(17)  # insert_listing's schedule: 17:00-19:00 Saudi time
TRIP_END = time(19)
PEOPLE = [person("Sara Demo", "DEMO000101"), person("Omar Demo", "DEMO000102"), person("Lina Demo", "DEMO000103")]


# === Rules (no database) =========================================================================

NOW = datetime(2027, 1, 10, 12, tzinfo=UTC)


def escrow(status: str = "held", released: bool = False, *, ends: datetime | None = NOW, owner: bool = False,
           customer: bool = False, disputed: bool = False) -> Escrow:
    return Escrow(
        payment_status=status,  # type: ignore[arg-type]
        release_status="released" if released else "not_released",
        amount=Decimal("300.00"),
        trip_ends_at=ends,
        owner_confirmed_at=NOW if owner else None,
        customer_confirmed_at=NOW if customer else None,
        disputed_at=NOW if disputed else None,
        dispute_reason="Boat never left" if disputed else None,
    )


def test_paying_needs_a_pending_upcoming_booking_with_every_passenger() -> None:
    later = NOW + timedelta(days=1)
    assert pay_refusal(escrow("pending"), "pending", later, True, NOW) is None
    assert pay_refusal(escrow("pending"), "pending", later, False, NOW) == "passengers_incomplete"
    assert pay_refusal(escrow("pending"), "pending", NOW, True, NOW) == "departed"
    assert pay_refusal(escrow("held"), "confirmed", later, True, NOW) == "not_pending"
    assert pay_refusal(escrow("cancelled"), "cancelled", later, True, NOW) == "not_pending"
    assert pay_refusal(None, "pending", later, True, NOW) == "no_payment"


def test_completion_needs_a_held_payment_after_the_trip_and_no_dispute() -> None:
    before_end = NOW - timedelta(minutes=1)
    assert owner_confirm_refusal(escrow(), "confirmed", NOW) is None
    assert owner_confirm_refusal(escrow(), "confirmed", before_end) == "trip_not_ended"
    assert owner_confirm_refusal(escrow(ends=None), "confirmed", NOW) == "trip_not_ended"
    assert owner_confirm_refusal(escrow("pending"), "pending", NOW) == "not_held"
    assert owner_confirm_refusal(escrow("refunded"), "cancelled", NOW) == "not_held"
    assert owner_confirm_refusal(escrow(released=True, owner=True, customer=True), "completed", NOW) == "not_held"
    assert owner_confirm_refusal(escrow(disputed=True), "confirmed", NOW) == "disputed"


def test_the_customer_confirms_only_after_the_owner() -> None:
    assert customer_confirm_refusal(escrow(), "confirmed", NOW) == "awaiting_owner"
    assert customer_confirm_refusal(escrow(owner=True), "confirmed", NOW) is None
    assert customer_confirm_refusal(escrow(owner=True, disputed=True), "confirmed", NOW) == "disputed"


def test_a_dispute_is_possible_until_the_customer_confirms() -> None:
    assert dispute_refusal(escrow(), "confirmed", NOW) is None
    assert dispute_refusal(escrow(owner=True), "confirmed", NOW) is None
    assert dispute_refusal(escrow(owner=True, customer=True, released=True), "completed", NOW) == "not_held"
    assert dispute_refusal(escrow(), "confirmed", NOW - timedelta(hours=1)) == "trip_not_ended"


def test_cancelling_refunds_a_held_payment_and_never_a_released_one() -> None:
    assert status_after_cancellation(escrow("pending")) == "cancelled"
    assert status_after_cancellation(escrow("held")) == "refunded"
    for final in (escrow(released=True, owner=True, customer=True), escrow("refunded"), escrow("cancelled")):
        with pytest.raises(ValueError):
            status_after_cancellation(final)


# === API helpers =================================================================================


@pytest.fixture
def clock(monkeypatch: pytest.MonkeyPatch) -> Callable[[datetime], None]:
    """Moves the server's clock. Bookings are made at the real time first; this moves only later requests."""

    def move_to(moment: datetime) -> None:
        monkeypatch.setattr(bookings, "utc_now", lambda: moment)
        monkeypatch.setattr(passengers, "utc_now", lambda: moment)

    return move_to


def trip_end() -> datetime:
    return datetime.combine(first_day(), TRIP_END, SAUDI_TIME)


def end_trip(db: psycopg.Connection, booking_id: int, ago: timedelta = timedelta(minutes=5)) -> None:
    """Moves a booking into the real past, so its trip ended `ago` by the database's clock as well as the server's.

    The trigger that keeps a payment's trip end fixed is switched off for this test-only change."""
    shift = db.execute(
        "SELECT trip_ends_at - (now() - %s) FROM payment_protections WHERE booking_id = %s", (ago, booking_id)
    ).fetchone()[0]
    db.execute("ALTER TABLE payment_protections DISABLE TRIGGER payment_protections_enforce_transitions")
    db.execute(
        "UPDATE payment_protections SET trip_ends_at = trip_ends_at - %s WHERE booking_id = %s", (shift, booking_id)
    )
    db.execute("ALTER TABLE payment_protections ENABLE TRIGGER payment_protections_enforce_transitions")
    db.execute("UPDATE bookings SET departure_at = departure_at - %s WHERE booking_id = %s", (shift, booking_id))


def payment(db: psycopg.Connection, booking_id: int) -> tuple:
    return db.execute(
        "SELECT b.status, p.payment_status, p.release_status, p.owner_confirmed_at IS NOT NULL, "
        "p.customer_confirmed_at IS NOT NULL, p.disputed_at IS NOT NULL "
        "FROM bookings b JOIN payment_protections p USING (booking_id) WHERE b.booking_id = %s",
        (booking_id,),
    ).fetchone()


def booked(client: TestClient, db: psycopg.Connection, seats: int = 2, **listing: object) -> tuple[int, int]:
    """A pending booking of the registered owner's listing, with every passenger's details saved."""
    trip = owned_listing(db, **listing)
    booking_id = book(client, trip, seats=seats)
    assert save(client, booking_id, PEOPLE[:seats]).status_code == 200
    return trip, booking_id


def paid(client: TestClient, db: psycopg.Connection, seats: int = 2) -> tuple[int, int]:
    trip, booking_id = booked(client, db, seats)
    response = client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER)
    assert response.status_code == 200, response.text
    return trip, booking_id


def owner_confirms(client: TestClient, booking_id: int, headers: dict[str, str] = OWNER):
    return client.post(f"/owner/bookings/{booking_id}/confirm-completion", headers=headers)


def customer_confirms(client: TestClient, booking_id: int, headers: dict[str, str] = CUSTOMER):
    return client.post(f"/bookings/{booking_id}/confirm-completion", headers=headers)


def dispute(client: TestClient, booking_id: int, reason: str = "The trip did not take place"):
    return client.post(f"/bookings/{booking_id}/dispute", headers=CUSTOMER, json={"reason": reason})


def owner_cancels(client: TestClient, booking_id: int, headers: dict[str, str] = OWNER, reason: str = "Engine fault"):
    return client.post(f"/owner/bookings/{booking_id}/cancel", headers=headers, json={"reason": reason})


# === Paying ======================================================================================


def test_a_new_booking_has_a_pending_simulated_payment(client: TestClient, db: psycopg.Connection) -> None:
    trip = owned_listing(db, price="150.00")
    booking_id = book(client, trip, seats=2)

    booking = client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()

    assert booking["payment"]["simulated"] is True
    assert (booking["payment"]["status"], booking["payment"]["amount_sar"]) == ("pending", "300.00")
    assert datetime.fromisoformat(booking["payment"]["trip_ends_at"]) == trip_end()
    assert (booking["can_pay"], booking["can_confirm_completion"], booking["can_dispute"]) == (False, False, False)
    assert payment(db, booking_id) == ("pending", "pending", "not_released", False, False, False)


def test_paying_holds_the_payment_and_confirms_the_booking(client: TestClient, db: psycopg.Connection) -> None:
    _, booking_id = booked(client, db)
    assert client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()["can_pay"] is True

    response = client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER)

    assert response.status_code == 200, response.text
    booking = response.json()
    assert (booking["status"], booking["payment"]["status"], booking["can_pay"]) == ("confirmed", "held", False)
    assert booking["can_cancel"] is True
    assert payment(db, booking_id) == ("confirmed", "held", "not_released", False, False, False)


def test_paying_needs_every_passengers_details(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, owned_listing(db), seats=3)
    save(client, booking_id, PEOPLE[:2])

    response = client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER)

    assert response.status_code == 409
    assert response.json()["detail"] == "Add every passenger's details before paying"
    assert payment(db, booking_id)[:2] == ("pending", "pending")


def test_paying_twice_holds_one_payment(client: TestClient, db: psycopg.Connection) -> None:
    _, booking_id = paid(client, db)

    again = client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER)

    assert again.status_code == 200 and again.json()["payment"]["status"] == "held"
    rows = db.execute("SELECT count(*) FROM payment_protections WHERE booking_id = %s", (booking_id,)).fetchone()
    assert rows == (1,)


def test_a_customer_cannot_pay_another_customers_booking(client: TestClient, db: psycopg.Connection) -> None:
    _, booking_id = booked(client, db)

    assert client.post(f"/bookings/{booking_id}/pay", headers=OTHER_CUSTOMER).status_code == 404
    for headers in (OWNER, ADMIN):
        assert client.post(f"/bookings/{booking_id}/pay", headers=headers).status_code == 403
    assert payment(db, booking_id)[:2] == ("pending", "pending")


def test_a_departed_or_cancelled_booking_cannot_be_paid(
    client: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None], monkeypatch: pytest.MonkeyPatch
) -> None:
    # A hold longer than the wait, so the departure rule is what refuses (an unpaid hold normally runs out first).
    monkeypatch.setattr(get_settings(), "booking_hold_minutes", 3 * 24 * 60)
    _, cancelled = booked(client, db)
    client.post(f"/bookings/{cancelled}/cancel", headers=CUSTOMER)
    _, departed = booked(client, db)
    clock(datetime.combine(first_day(), DEPARTURE, SAUDI_TIME) + timedelta(minutes=1))

    assert client.post(f"/bookings/{cancelled}/pay", headers=CUSTOMER).status_code == 409
    response = client.post(f"/bookings/{departed}/pay", headers=CUSTOMER)
    assert response.status_code == 409 and response.json()["detail"] == "This trip has already departed"
    assert payment(db, cancelled)[:2] == ("cancelled", "cancelled")


@pytest.mark.parametrize(
    "lapse",
    [
        "UPDATE trip_listings SET status = 'suspended', moderation_note = 'Fake trip' WHERE listing_id = %s",
        "UPDATE trip_listings SET status = 'archived' WHERE listing_id = %s",
        "UPDATE boat_owners SET suspended_at = now(), suspension_note = 'Fraud check' "
        "WHERE owner_id = (SELECT owner_id FROM trip_listings WHERE listing_id = %s)",
    ],
)
def test_a_trip_that_is_no_longer_bookable_cannot_be_paid(
    client: TestClient, db: psycopg.Connection, lapse: str
) -> None:
    trip, booking_id = booked(client, db)
    db.execute(lapse, (trip,))

    response = client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER)

    assert response.status_code == 409
    assert response.json()["detail"] == "This trip can no longer be booked, so it cannot be paid"
    assert payment(db, booking_id)[:2] == ("pending", "pending")


def test_a_paid_booking_keeps_a_passenger_for_every_seat(client: TestClient, db: psycopg.Connection) -> None:
    _, booking_id = paid(client, db)

    response = save(client, booking_id, PEOPLE[:1])

    assert response.status_code == 409
    assert len(client.get(f"/bookings/{booking_id}/passengers", headers=CUSTOMER).json()["passengers"]) == 2


def test_no_request_can_set_a_status(client: TestClient, db: psycopg.Connection) -> None:
    _, booking_id = paid(client, db)

    for extra in ({"payment_status": "released"}, {"release_status": "released"}, {"status": "completed"}):
        response = client.post(
            f"/bookings/{booking_id}/dispute", headers=CUSTOMER, json={"reason": "Not happy", **extra}
        )
        assert response.status_code == 422
    assert client.post(f"/owner/bookings/{booking_id}/release", headers=OWNER).status_code == 404
    assert payment(db, booking_id)[:3] == ("confirmed", "held", "not_released")


# === Cancellation and refunds ====================================================================


def test_cancelling_an_unpaid_booking_records_no_refund(client: TestClient, db: psycopg.Connection) -> None:
    _, booking_id = booked(client, db)

    response = client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER)

    assert response.status_code == 200 and response.json()["payment"]["status"] == "cancelled"
    assert payment(db, booking_id)[:2] == ("cancelled", "cancelled")


def test_cancelling_a_paid_booking_before_departure_refunds_it_in_full(
    client: TestClient, db: psycopg.Connection
) -> None:
    _, booking_id = paid(client, db)

    response = client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER)
    again = client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER)

    assert response.status_code == again.status_code == 200
    assert (response.json()["payment"]["status"], response.json()["payment"]["amount_sar"]) == ("refunded", "300.00")
    assert payment(db, booking_id)[:3] == ("cancelled", "refunded", "not_released")


def test_cancelling_after_departure_is_refused(
    client: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    _, booking_id = paid(client, db)
    clock(datetime.combine(first_day(), DEPARTURE, SAUDI_TIME))

    assert client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER).status_code == 409
    assert owner_cancels(client, booking_id).status_code == 409
    assert payment(db, booking_id)[:2] == ("confirmed", "held")


def test_the_owner_can_cancel_a_paid_booking_only_with_a_full_refund_and_a_notice(
    owners: TestClient, db: psycopg.Connection
) -> None:
    client = owners
    trip, booking_id = paid(client, db)

    assert owner_cancels(client, booking_id, reason="  ").status_code == 422
    assert owner_cancels(client, booking_id, headers=OTHER_OWNER).status_code == 404
    as_customer = client.post(f"/owner/bookings/{booking_id}/cancel", headers=CUSTOMER, json={"reason": "x" * 5})
    assert as_customer.status_code == 403
    response = owner_cancels(client, booking_id, reason="Engine fault on the boat")

    assert response.status_code == 200, response.text
    assert response.json()["listing_id"] == trip
    assert payment(db, booking_id)[:2] == ("cancelled", "refunded")
    notices = db.execute(
        "SELECT notification_type, message FROM notifications WHERE user_id = %s "
        "AND notification_type = 'booking_cancelled'",
        (user_id(db, CUSTOMER_UID),),
    ).fetchall()
    assert len(notices) == 1 and notices[0][0] == "booking_cancelled"
    assert notices[0][1] == "Engine fault on the boat"  # the reason as written; the app words the refund
    assert owner_cancels(client, booking_id).status_code == 200  # repeating changes nothing
    notices = db.execute("SELECT count(*) FROM notifications WHERE notification_type = 'booking_cancelled'")
    assert notices.fetchone() == (1,)


# === Completion and release ======================================================================


def test_completion_cannot_be_confirmed_before_the_trip_ends(
    owners: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    _, booking_id = paid(owners, db)
    clock(trip_end() - timedelta(minutes=1))

    response = owner_confirms(owners, booking_id)

    assert response.status_code == 409
    assert response.json()["detail"] == "The trip can be confirmed as completed only after its scheduled end"
    assert payment(db, booking_id) == ("confirmed", "held", "not_released", False, False, False)


def test_a_schedule_edit_after_booking_does_not_bring_completion_forward(
    owners: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    trip, booking_id = paid(owners, db)
    db.execute("UPDATE trip_listings SET start_time = '06:00', end_time = '07:00' WHERE listing_id = %s", (trip,))
    clock(datetime.combine(first_day(), time(8), SAUDI_TIME))

    assert owner_confirms(owners, booking_id).status_code == 409


def test_only_the_trips_owner_confirms_and_that_never_releases_the_payment(
    owners: TestClient, db: psycopg.Connection
) -> None:
    client = owners
    trip, booking_id = paid(client, db)
    end_trip(db, booking_id)

    assert owner_confirms(client, booking_id, headers=OTHER_OWNER).status_code == 404
    assert owner_confirms(client, booking_id, headers=CUSTOMER).status_code == 403
    response = owner_confirms(client, booking_id)
    again = owner_confirms(client, booking_id)

    assert response.status_code == again.status_code == 200
    entry = response.json()["departures"][0]["bookings"][0]
    assert (entry["payment"]["status"], entry["can_confirm_completion"]) == ("held", False)
    assert entry["payment"]["owner_confirmed_at"] is not None
    assert payment(db, booking_id) == ("confirmed", "held", "not_released", True, False, False)


def test_the_customer_cannot_confirm_before_the_owner(
    client: TestClient, db: psycopg.Connection
) -> None:
    _, booking_id = paid(client, db)
    end_trip(db, booking_id)

    response = customer_confirms(client, booking_id)

    assert response.status_code == 409 and response.json()["detail"] == "The boat owner has not confirmed the trip yet"
    assert payment(db, booking_id)[2] == "not_released"


def test_both_confirmations_release_the_payment_once(
    owners: TestClient, db: psycopg.Connection
) -> None:
    client = owners
    _, booking_id = paid(client, db)
    end_trip(db, booking_id, timedelta(hours=1))
    owner_confirms(client, booking_id)
    assert client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()["can_confirm_completion"] is True

    assert customer_confirms(client, booking_id, headers=OTHER_CUSTOMER).status_code == 404
    response = customer_confirms(client, booking_id)
    again = customer_confirms(client, booking_id)

    assert response.status_code == again.status_code == 200
    booking = response.json()
    assert (booking["status"], booking["payment"]["status"]) == ("completed", "released")
    assert (booking["can_confirm_completion"], booking["can_dispute"], booking["can_cancel"]) == (False, False, False)
    assert again.json()["payment"]["customer_confirmed_at"] == booking["payment"]["customer_confirmed_at"]
    assert payment(db, booking_id) == ("completed", "held", "released", True, True, False)


def test_a_released_payment_cannot_be_refunded_or_disputed(
    owners: TestClient, db: psycopg.Connection
) -> None:
    client = owners
    _, booking_id = paid(client, db)
    end_trip(db, booking_id)
    owner_confirms(client, booking_id)
    customer_confirms(client, booking_id)

    assert client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER).status_code == 409
    assert owner_cancels(client, booking_id).status_code == 409
    assert dispute(client, booking_id).status_code == 409
    assert payment(db, booking_id)[:3] == ("completed", "held", "released")


def test_a_dispute_keeps_the_payment_held(
    owners: TestClient, db: psycopg.Connection
) -> None:
    client = owners
    _, booking_id = paid(client, db)
    end_trip(db, booking_id)
    assert dispute(client, booking_id, reason="x").status_code == 422
    owner_confirms(client, booking_id)

    response = dispute(client, booking_id, reason="The boat never left the marina")
    again = dispute(client, booking_id, reason="A different reason")

    assert response.status_code == again.status_code == 200
    booking = response.json()
    assert (booking["status"], booking["payment"]["status"]) == ("confirmed", "held")
    reason = "The boat never left the marina"
    assert booking["payment"]["dispute_reason"] == again.json()["payment"]["dispute_reason"] == reason
    assert customer_confirms(client, booking_id).status_code == 409
    assert client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER).status_code == 409
    manifest = client.get(f"/owner/listings/{booking['trip_id']}/manifest", headers=OWNER).json()
    assert manifest["departures"][0]["bookings"][0]["payment"]["disputed"] is True
    assert payment(db, booking_id) == ("confirmed", "held", "not_released", True, False, True)


def test_a_disputed_trip_cannot_be_confirmed_by_the_owner(
    owners: TestClient, db: psycopg.Connection
) -> None:
    _, booking_id = paid(owners, db)
    end_trip(db, booking_id)
    dispute(owners, booking_id)

    response = owner_confirms(owners, booking_id)

    assert response.status_code == 409
    assert payment(db, booking_id) == ("confirmed", "held", "not_released", False, False, True)


def test_nothing_is_released_when_nobody_responds(
    owners: TestClient, db: psycopg.Connection
) -> None:
    trip, booking_id = paid(owners, db)
    end_trip(db, booking_id, timedelta(days=90))

    manifest = owners.get(f"/owner/listings/{trip}/manifest", headers=OWNER).json()

    entry = manifest["departures"][0]["bookings"][0]
    assert (entry["booking_id"], entry["can_confirm_completion"], entry["can_cancel"]) == (booking_id, True, False)
    assert payment(db, booking_id)[:3] == ("confirmed", "held", "not_released")


def test_an_unpaid_booking_cannot_be_completed(
    owners: TestClient, db: psycopg.Connection
) -> None:
    _, booking_id = booked(owners, db)
    end_trip(db, booking_id)

    assert owner_confirms(owners, booking_id).status_code == 409
    assert customer_confirms(owners, booking_id).status_code == 409
    assert payment(db, booking_id)[:2] == ("pending", "pending")


# === The database refuses forbidden transitions on its own =======================================


@pytest.fixture
def released(owners: TestClient, db: psycopg.Connection) -> int:
    _, booking_id = paid(owners, db)
    end_trip(db, booking_id)
    owner_confirms(owners, booking_id)
    customer_confirms(owners, booking_id)
    return booking_id


@pytest.mark.parametrize(
    "change",
    [
        "payment_status = 'refunded'",
        "release_status = 'not_released'",
        "customer_confirmed_at = now() + interval '1 day'",
        "amount = 0",
    ],
)
def test_a_released_payment_is_final_in_the_database(db: psycopg.Connection, released: int, change: str) -> None:
    with pytest.raises(CheckViolation):
        db.execute(f"UPDATE payment_protections SET {change} WHERE booking_id = %s", (released,))


def test_the_database_refuses_release_without_both_confirmations(
    client: TestClient, db: psycopg.Connection
) -> None:
    _, booking_id = paid(client, db)

    with pytest.raises(CheckViolation):
        db.execute("UPDATE payment_protections SET release_status = 'released' WHERE booking_id = %s", (booking_id,))
    with pytest.raises(CheckViolation):
        db.execute("UPDATE payment_protections SET customer_confirmed_at = now() WHERE booking_id = %s", (booking_id,))
    db.execute("UPDATE payment_protections SET payment_status = 'refunded' WHERE booking_id = %s", (booking_id,))
    for change in ("payment_status = 'held'", "release_status = 'released'", "owner_confirmed_at = now()"):
        with pytest.raises(CheckViolation):
            db.execute(f"UPDATE payment_protections SET {change} WHERE booking_id = %s", (booking_id,))


def test_the_database_refuses_skipping_the_held_state(client: TestClient, db: psycopg.Connection) -> None:
    _, booking_id = booked(client, db)

    for change in ("payment_status = 'refunded'", "owner_confirmed_at = now()"):
        with pytest.raises(CheckViolation):
            db.execute(f"UPDATE payment_protections SET {change} WHERE booking_id = %s", (booking_id,))


# === The database itself refuses completion before the trip's end (no API involved) ==================


def test_the_database_refuses_an_owner_confirmation_before_the_trip_ends(
    client: TestClient, db: psycopg.Connection
) -> None:
    _, booking_id = paid(client, db)

    for value in ("now()", "trip_ends_at", "trip_ends_at + interval '1 hour'"):
        with pytest.raises(CheckViolation):
            db.execute(
                f"UPDATE payment_protections SET owner_confirmed_at = {value} WHERE booking_id = %s", (booking_id,)
            )
    assert payment(db, booking_id) == ("confirmed", "held", "not_released", False, False, False)


def test_the_database_refuses_a_customer_confirmation_before_the_trip_ends(
    client: TestClient, db: psycopg.Connection
) -> None:
    _, booking_id = paid(client, db)

    for change in (
        "customer_confirmed_at = trip_ends_at",
        "owner_confirmed_at = trip_ends_at, customer_confirmed_at = trip_ends_at",
    ):
        with pytest.raises(CheckViolation):
            db.execute(f"UPDATE payment_protections SET {change} WHERE booking_id = %s", (booking_id,))
    assert payment(db, booking_id) == ("confirmed", "held", "not_released", False, False, False)


@pytest.mark.parametrize("confirmed_at", ["now()", "trip_ends_at", "trip_ends_at + interval '1 day'"])
def test_the_database_refuses_confirming_and_releasing_at_once_before_the_trip_ends(
    client: TestClient, db: psycopg.Connection, confirmed_at: str
) -> None:
    _, booking_id = paid(client, db)

    with pytest.raises(CheckViolation):
        db.execute(
            f"UPDATE payment_protections SET payment_status = 'held', owner_confirmed_at = {confirmed_at}, "
            f"customer_confirmed_at = {confirmed_at}, release_status = 'released' WHERE booking_id = %s",
            (booking_id,),
        )
    assert payment(db, booking_id) == ("confirmed", "held", "not_released", False, False, False)


def test_the_database_refuses_a_released_payment_inserted_before_its_trip_ends(
    client: TestClient, db: psycopg.Connection
) -> None:
    trip = owned_listing(db)
    booking_id = book(client, trip)
    db.execute("DELETE FROM payment_protections WHERE booking_id = %s", (booking_id,))

    for trip_ends in ("now() + interval '1 day'", "NULL"):
        with pytest.raises(CheckViolation):
            db.execute(
                "INSERT INTO payment_protections (booking_id, amount, payment_status, release_status, trip_ends_at, "
                f"owner_confirmed_at, customer_confirmed_at) VALUES (%s, 300, 'held', 'released', {trip_ends}, now(), "
                "now())",
                (booking_id,),
            )


def test_the_database_refuses_confirmations_dated_in_the_future(client: TestClient, db: psycopg.Connection) -> None:
    _, booking_id = paid(client, db)
    end_trip(db, booking_id)

    with pytest.raises(CheckViolation):
        db.execute(
            "UPDATE payment_protections SET owner_confirmed_at = now() + interval '1 day' WHERE booking_id = %s",
            (booking_id,),
        )
    db.execute("UPDATE payment_protections SET owner_confirmed_at = now() WHERE booking_id = %s", (booking_id,))
    with pytest.raises(CheckViolation):
        db.execute(
            "UPDATE payment_protections SET customer_confirmed_at = clock_timestamp() + interval '1 hour', "
            "release_status = 'released' WHERE booking_id = %s",
            (booking_id,),
        )
    assert payment(db, booking_id) == ("confirmed", "held", "not_released", True, False, False)


@pytest.mark.parametrize("in_one_statement", [False, True])
def test_the_database_allows_release_after_the_trip_ends(
    client: TestClient, db: psycopg.Connection, in_one_statement: bool
) -> None:
    _, booking_id = paid(client, db)
    end_trip(db, booking_id)

    if in_one_statement:
        db.execute(
            "UPDATE payment_protections SET owner_confirmed_at = now(), customer_confirmed_at = now(), "
            "release_status = 'released' WHERE booking_id = %s",
            (booking_id,),
        )
    else:
        db.execute("UPDATE payment_protections SET owner_confirmed_at = now() WHERE booking_id = %s", (booking_id,))
        db.execute(
            "UPDATE payment_protections SET customer_confirmed_at = now(), release_status = 'released' "
            "WHERE booking_id = %s",
            (booking_id,),
        )
    assert payment(db, booking_id)[1:] == ("held", "released", True, True, False)


def test_a_clock_difference_at_the_trip_end_is_a_refusal_not_a_server_error(
    owners: TestClient, db: psycopg.Connection, clock: Callable[[datetime], None]
) -> None:
    """The server's clock says the trip has ended; the database's (authoritative) clock says it has not."""
    _, booking_id = paid(owners, db)
    clock(trip_end() + timedelta(minutes=1))

    response = owner_confirms(owners, booking_id)

    assert response.status_code == 409
    assert response.json()["detail"] == "The trip can be confirmed as completed only after its scheduled end"
    assert payment(db, booking_id) == ("confirmed", "held", "not_released", False, False, False)


# === Races between independent connections ======================================================


def _ids(db: psycopg.Connection) -> tuple[int, int]:
    customer = user_id(db, CUSTOMER_UID)
    owner = db.execute(
        "SELECT owner_id FROM boat_owners WHERE user_id = %s", (user_id(db, OWNER_UID),)
    ).fetchone()[0]
    return customer, owner


def test_paying_and_cancelling_at_once_never_leaves_a_cancelled_booking_held(
    client: TestClient, db: psycopg.Connection, connect: ConnectionFactory
) -> None:
    for _ in range(4):
        _, booking_id = booked(client, db)
        customer, _ = _ids(db)

        result = race(connect, [
            lambda c, b=booking_id: bookings.pay_booking(c, customer, b).id,
            lambda c, b=booking_id: bookings.cancel_booking(c, customer, b).id,
        ])

        state = payment(db, booking_id)[:2]
        assert state in {("cancelled", "refunded"), ("cancelled", "cancelled")}
        assert all(isinstance(error, EscrowRefused) for error in result.refused), result.refused
        assert (state == ("cancelled", "refunded")) == (len(result.created) == 2)


def test_repeated_payments_in_parallel_hold_once(
    client: TestClient, db: psycopg.Connection, connect: ConnectionFactory
) -> None:
    _, booking_id = booked(client, db)
    customer, _ = _ids(db)

    result = race(connect, [lambda c: bookings.pay_booking(c, customer, booking_id).id] * 6)

    assert len(result.created) == 6 and not result.refused
    assert payment(db, booking_id)[:3] == ("confirmed", "held", "not_released")


def test_owner_confirmation_and_dispute_at_once_never_release(
    owners: TestClient, db: psycopg.Connection, connect: ConnectionFactory
) -> None:
    _, booking_id = paid(owners, db)
    customer, owner = _ids(db)
    end_trip(db, booking_id)

    result = race(connect, [
        lambda c: bookings.confirm_by_owner(c, owner, booking_id),
        lambda c: bookings.dispute_completion(c, customer, booking_id, "Never sailed").id,
    ])

    status, held, released_state, owner_confirmed, customer_confirmed, disputed = payment(db, booking_id)
    assert (status, held, released_state) == ("confirmed", "held", "not_released")
    assert (customer_confirmed, disputed) == (False, True)
    assert owner_confirmed == (len(result.created) == 2)


def test_parallel_customer_confirmations_release_once(
    owners: TestClient, db: psycopg.Connection, connect: ConnectionFactory
) -> None:
    _, booking_id = paid(owners, db)
    customer, _ = _ids(db)
    end_trip(db, booking_id)
    owner_confirms(owners, booking_id)

    result = race(connect, [lambda c: bookings.confirm_completion(c, customer, booking_id).id] * 6)

    assert len(result.created) == 6 and not result.refused
    assert payment(db, booking_id) == ("completed", "held", "released", True, True, False)


# === Migration 0012 ==============================================================================


def test_escrow_migration_keeps_existing_payments_and_adds_missing_ones(connect: ConnectionFactory) -> None:
    migrations = discover_migrations()
    with connect() as connection:
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0009"])
        load_seed(connection, OLD_DEMO_SEED)
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0012"])
        before = connection.execute(
            "SELECT booking_id, amount, payment_status, release_status FROM payment_protections ORDER BY 1"
        ).fetchall()
        listing_id = insert_listing(connection)
        customer = connection.execute("SELECT user_id FROM users WHERE role = 'customer' LIMIT 1").fetchone()[0]
        made = {}
        for status in ("pending", "cancelled"):
            made[status] = connection.execute(
                """
                INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count, status, unit_price,
                                      total_price, request_id, cancelled_at)
                VALUES (%s, %s, 'shared', TIMESTAMPTZ '2027-03-01 17:00+03', 1, %s, 150, 150, gen_random_uuid(),
                        CASE WHEN %s = 'cancelled' THEN now() END)
                RETURNING booking_id
                """,
                (customer, listing_id, status, status),
            ).fetchone()[0]

        up_to_0012 = [migration for migration in migrations if migration.version <= "0012"]
        assert [m.version for m in apply_migrations(connection, up_to_0012)] == ["0012"]

        kept = connection.execute(
            "SELECT booking_id, amount, payment_status, release_status FROM payment_protections "
            "WHERE NOT (booking_id = ANY(%s)) ORDER BY 1",
            (list(made.values()),),
        ).fetchall()
        assert kept == before
        assert connection.execute(
            "SELECT count(*) FROM payment_protections WHERE release_status = 'released' "
            "AND (owner_confirmed_at IS NULL OR customer_confirmed_at IS NULL)"
        ).fetchone() == (0,)
        added = {
            row[0]: row[1:]
            for row in connection.execute(
                "SELECT booking_id, payment_status, amount, trip_ends_at FROM payment_protections "
                "WHERE booking_id = ANY(%s)",
                (list(made.values()),),
            )
        }
        ends = datetime(2027, 3, 1, 19, tzinfo=SAUDI_TIME)
        assert added[made["pending"]] == ("pending", Decimal("150.00"), ends)
        assert added[made["cancelled"]] == ("cancelled", Decimal("150.00"), ends)


# === Suspended listing, owner or boat: completion on hold (Issue #14) ============================

ON_HOLD = "This trip is on hold under MarineGo review, so it cannot be confirmed now; the simulated payment stays held"


def suspend(client: TestClient, db: psycopg.Connection, booking_id: int, target: str, restore: bool = False) -> None:
    target_id = db.execute(
        f"SELECT l.{target}_id FROM bookings b JOIN trip_listings l USING (listing_id) WHERE b.booking_id = %s",
        (booking_id,),
    ).fetchone()[0]
    path = f"/admin/{target}s/{target_id}"
    response = (client.post(f"{path}/restore", headers=ADMIN) if restore
                else client.post(f"{path}/suspend", headers=ADMIN, json={"reason": "Safety review in progress"}))
    assert response.status_code == 200, response.text


def view(client: TestClient, booking_id: int) -> dict:
    return client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()


SUSPENDED = pytest.mark.parametrize("target", ["owner", "boat", "listing"])


@SUSPENDED
def test_a_suspension_puts_completion_on_hold_until_it_is_restored(
    client: TestClient, db: psycopg.Connection, target: str
) -> None:
    _, booking_id = paid(client, db)
    end_trip(db, booking_id)
    suspend(client, db, booking_id, target)

    refused = owner_confirms(client, booking_id)
    assert (refused.status_code, refused.json()["detail"]) == (409, ON_HOLD)
    booking = view(client, booking_id)
    assert (booking["completion_on_hold"], booking["trip_verified"], booking["can_confirm_completion"]) == (
        True, False, False)
    assert booking["can_dispute"] is True  # a dispute stays possible
    assert payment(db, booking_id)[:4] == ("confirmed", "held", "not_released", False)

    suspend(client, db, booking_id, target, restore=True)
    assert owner_confirms(client, booking_id).status_code == 200
    assert view(client, booking_id)["completion_on_hold"] is False
    assert customer_confirms(client, booking_id).json()["payment"]["status"] == "released"


@SUSPENDED
def test_the_release_is_refused_while_suspended_even_after_the_owner_confirmed(
    client: TestClient, db: psycopg.Connection, target: str
) -> None:
    _, booking_id = paid(client, db)
    end_trip(db, booking_id)
    assert owner_confirms(client, booking_id).status_code == 200
    suspend(client, db, booking_id, target)

    refused = customer_confirms(client, booking_id)
    assert (refused.status_code, refused.json()["detail"]) == (409, ON_HOLD)
    assert payment(db, booking_id)[:3] == ("confirmed", "held", "not_released")
    manifest = client.get(f"/owner/listings/{bookings_listing(db, booking_id)}/manifest", headers=OWNER).json()
    assert all(not b["can_confirm_completion"] for d in manifest["departures"] for b in d["bookings"])


def bookings_listing(db: psycopg.Connection, booking_id: int) -> int:
    return db.execute("SELECT listing_id FROM bookings WHERE booking_id = %s", (booking_id,)).fetchone()[0]


@SUSPENDED
def test_an_upcoming_booking_of_a_suspended_trip_is_flagged_and_can_still_be_refunded(
    client: TestClient, db: psycopg.Connection, target: str
) -> None:
    _, booking_id = paid(client, db)
    assert view(client, booking_id)["trip_verified"] is True
    suspend(client, db, booking_id, target)

    booking = view(client, booking_id)
    assert (booking["trip_verified"], booking["can_cancel"]) == (False, True)
    assert "Safety review" not in str(booking)  # the administrator's reason is not shown to customers
    cancelled = client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER).json()
    assert (cancelled["status"], cancelled["payment"]["status"]) == ("cancelled", "refunded")


@pytest.mark.parametrize("action", ["archive", "unpublish"])
def test_a_past_trip_of_a_listing_its_owner_took_down_can_still_be_completed(
    client: TestClient, db: psycopg.Connection, action: str
) -> None:
    trip, booking_id = paid(client, db)
    end_trip(db, booking_id)
    assert client.post(f"/owner/listings/{trip}/{action}", headers=OWNER).status_code == 200

    assert view(client, booking_id)["completion_on_hold"] is False
    assert owner_confirms(client, booking_id).status_code == 200
    assert customer_confirms(client, booking_id).json()["payment"]["status"] == "released"


def test_a_dispute_of_a_suspended_listings_trip_is_recorded_and_keeps_the_payment_held(
    client: TestClient, db: psycopg.Connection
) -> None:
    _, booking_id = paid(client, db)
    end_trip(db, booking_id)
    suspend(client, db, booking_id, "listing")

    disputed = client.post(f"/bookings/{booking_id}/dispute", headers=CUSTOMER, json={"reason": "No boat came"})

    assert disputed.status_code == 200, disputed.text
    assert disputed.json()["payment"]["disputed_at"] is not None
    assert payment(db, booking_id)[:3] == ("confirmed", "held", "not_released")


def test_a_document_that_expires_after_the_trip_does_not_hold_back_its_completion(
    client: TestClient, db: psycopg.Connection
) -> None:
    trip, booking_id = paid(client, db)
    end_trip(db, booking_id)
    db.execute(
        "UPDATE documents SET expiry_date = current_date - 1 WHERE document_type = 'boat_license' "
        "AND boat_id = (SELECT boat_id FROM trip_listings WHERE listing_id = %s)",
        (trip,),
    )

    assert view(client, booking_id)["trip_verified"] is False  # no longer eligible for new trips
    assert owner_confirms(client, booking_id).status_code == 200
    assert customer_confirms(client, booking_id).json()["payment"]["status"] == "released"


@pytest.mark.parametrize("target", ["boat", "listing"])
def test_a_suspension_and_a_release_at_once_never_release_a_suspended_trip(
    client: TestClient, db: psycopg.Connection, connect: ConnectionFactory, target: str
) -> None:
    trip, booking_id = paid(client, db)
    end_trip(db, booking_id)
    assert owner_confirms(client, booking_id).status_code == 200
    customer, _ = _ids(db)
    boat_id = db.execute(
        "SELECT l.boat_id FROM bookings b JOIN trip_listings l USING (listing_id) WHERE b.booking_id = %s",
        (booking_id,),
    ).fetchone()[0]
    admin = db.execute("SELECT admin_id FROM administrators ORDER BY admin_id LIMIT 1").fetchone()[0]

    checks = admin_review.CheckContext(None, 1, 30, date.today())  # type: ignore[arg-type]

    result = race(connect, [
        lambda c: bookings.confirm_completion(c, customer, booking_id).id,
        lambda c: (
            admin_review.set_boat_suspension(c, admin, boat_id, "Safety review in progress")
            if target == "boat"
            else admin_review.set_listing_suspension(c, checks, admin, trip, "Safety review in progress")
        ).id,
    ])

    released = payment(db, booking_id)[2] == "released"
    if released:  # the release committed before the suspension
        assert not result.refused
    else:
        [refused] = result.refused
        assert isinstance(refused, EscrowRefused) and refused.reason == "trip_suspended"
