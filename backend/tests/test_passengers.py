"""Issue #9: passenger details of a booking and the boat owner's passenger manifest.

API tests run through FastAPI against a real PostgreSQL schema with signed Firebase-style tokens; the database
and concurrency tests use independent PostgreSQL connections. Every ID number is fictional (DEMO prefix).
"""

import logging
import threading
import uuid
from datetime import UTC, datetime, time, timedelta
from typing import Any

import psycopg
import pytest
from fastapi.testclient import TestClient
from psycopg.errors import CheckViolation, UniqueViolation

from app import passengers
from app.bookings import SAUDI_TIME
from app.passengers import PassengerListUpdate
from tests.conftest import ConnectionFactory, make_bookable
from tests.test_auth import OWNER_UID, bearer, make_token, register_owner
from tests.test_bookings import (  # noqa: F401  (client and trusted_certificates are fixtures)
    ADMIN,
    CUSTOMER,
    CUSTOMER_UID,
    NO_PROFILE,
    OTHER_CUSTOMER,
    OWNER,
    body,
    client,
    first_day,
    insert_customer,
    insert_listing,
    trusted_certificates,
)

OTHER_OWNER_UID = "ownerUid0002"
OTHER_OWNER = bearer(make_token(OTHER_OWNER_UID, "owner.two@example.com"))


# === Helpers =====================================================================================


def user_id(db: psycopg.Connection, uid: str) -> int:
    return db.execute("SELECT user_id FROM users WHERE firebase_uid = %s", (uid,)).fetchone()[0]


def owned_listing(db: psycopg.Connection, uid: str = OWNER_UID, **options: Any) -> int:
    """A published, bookable listing that belongs to the registered owner `uid`."""
    listing_id = insert_listing(db, **options)
    db.execute(
        "UPDATE trip_listings SET owner_id = (SELECT owner_id FROM boat_owners WHERE user_id = %s), boat_id = NULL, "
        "captain_id = NULL WHERE listing_id = %s",
        (user_id(db, uid), listing_id),
    )
    make_bookable(db, listing_id)
    return listing_id


def book(client: TestClient, trip: int, seats: int = 2, booking_type: str = "shared", headers=CUSTOMER, **extra) -> int:
    response = client.post("/bookings", headers=headers, json=body(trip, seats=seats, booking_type=booking_type, **extra))
    assert response.status_code == 201, response.text
    return response.json()["id"]


def insert_booking(
    db: psycopg.Connection, trip: int, customer: int, *, status: str = "pending", days: float = 3, seats: int = 2
) -> int:
    departure = datetime.now(UTC) + timedelta(days=days)
    return db.execute(
        "INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count, status) "
        "VALUES (%s, %s, 'shared', %s, %s, %s) RETURNING booking_id",
        (customer, trip, departure, seats, status),
    ).fetchone()[0]


def person(name: str, id_number: str, passenger_id: int | None = None) -> dict[str, Any]:
    entry: dict[str, Any] = {"full_name": name, "id_number": id_number}
    if passenger_id is not None:
        entry["id"] = passenger_id
    return entry


def save(client: TestClient, booking_id: int, people: list[dict], version: int | None = None, headers=CUSTOMER):
    if version is None:
        version = client.get(f"/bookings/{booking_id}/passengers", headers=headers).json()["version"]
    return client.put(
        f"/bookings/{booking_id}/passengers",
        headers=headers,
        json={"expected_version": version, "passengers": people},
    )


def stored(db: psycopg.Connection, booking_id: int) -> list[tuple]:
    return db.execute(
        "SELECT full_name, national_id FROM passenger_info WHERE booking_id = %s ORDER BY passenger_id", (booking_id,)
    ).fetchall()


def booking_row(db: psycopg.Connection, booking_id: int) -> tuple:
    return db.execute(
        "SELECT listing_id, booking_type, departure_at, seat_count, status, unit_price, total_price, user_id "
        "FROM bookings WHERE booking_id = %s",
        (booking_id,),
    ).fetchone()


# === Shared trips ================================================================================


def test_shared_booking_holder_saves_their_details(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, insert_listing(db), seats=1)
    empty = client.get(f"/bookings/{booking_id}/passengers", headers=CUSTOMER).json()
    assert (empty["submitted"], empty["remaining"], empty["complete"], empty["can_edit"]) == (0, 1, False, True)
    assert empty["passengers"] == [] and empty["booking_type"] == "shared"

    response = save(client, booking_id, [person("  Sara   Demo ", "demo 482913")], version=empty["version"])

    assert response.status_code == 200, response.text
    data = response.json()
    assert (data["submitted"], data["remaining"], data["complete"]) == (1, 0, True)
    assert data["version"] == empty["version"] + 1
    assert [(p["full_name"], p["id_number"]) for p in data["passengers"]] == [("Sara Demo", "DEMO482913")]
    row = db.execute(
        "SELECT booking_id, submitted_by_user_id, date_of_birth FROM passenger_info WHERE passenger_id = %s",
        (data["passengers"][0]["id"],),
    ).fetchone()
    assert row == (booking_id, user_id(db, CUSTOMER_UID), None)  # No birth date is collected.
    summary = client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()
    assert (summary["passengers_submitted"], summary["can_edit_passengers"]) == (1, True)


def test_shared_booking_with_several_seats_can_be_completed_in_steps(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, insert_listing(db), seats=3)

    first = save(client, booking_id, [person("Sara Demo", "DEMO000101")]).json()
    assert (first["submitted"], first["remaining"], first["complete"]) == (1, 2, False)

    kept = person("Sara Demo", "DEMO000101", first["passengers"][0]["id"])
    done = save(client, booking_id, [kept, person("Omar Demo", "DEMO000102"), person("Lama Demo", "DEMO000103")]).json()

    assert (done["submitted"], done["remaining"], done["complete"]) == (3, 0, True)
    assert done["passengers"][0]["id"] == first["passengers"][0]["id"]  # Updated in place, not duplicated.
    assert len(stored(db, booking_id)) == 3


# === Full charters ===============================================================================


def test_charter_group_is_added_edited_and_removed(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, insert_listing(db, booking_type="full_charter", capacity=8), seats=4, booking_type="full_charter")
    group = [person(f"Guest {name} Demo", f"DEMO10{index}") for index, name in enumerate(["Ali", "Huda"])]

    partial = save(client, booking_id, group).json()
    assert (partial["booking_type"], partial["seat_count"], partial["submitted"], partial["remaining"]) == (
        "full_charter", 4, 2, 2,
    )

    ali, huda = partial["passengers"]
    edited = save(
        client,
        booking_id,
        [
            person("Ali Hassan Demo", ali["id_number"], ali["id"]),
            person("Reem Demo", "DEMO200"),
            person("Faisal Demo", "DEMO201"),
        ],
    ).json()

    assert edited["submitted"] == 3
    names = [p["full_name"] for p in edited["passengers"]]
    assert names == ["Ali Hassan Demo", "Reem Demo", "Faisal Demo"]  # Huda was removed.
    assert edited["passengers"][0]["id"] == ali["id"]
    assert huda["id"] not in {p["id"] for p in edited["passengers"]}
    assert db.execute("SELECT count(*) FROM passenger_info WHERE passenger_id = %s", (huda["id"],)).fetchone() == (0,)


def test_unchanged_passengers_keep_their_update_time(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, insert_listing(db), seats=2)
    first = save(client, booking_id, [person("Sara Demo", "DEMO1"), person("Omar Demo", "DEMO2")]).json()
    sara, omar = first["passengers"]

    second = save(
        client, booking_id, [person("Sara Demo", "DEMO1", sara["id"]), person("Omar Ali Demo", "DEMO2", omar["id"])]
    ).json()

    assert second["passengers"][0]["updated_at"] == sara["updated_at"]
    assert second["passengers"][1]["updated_at"] > omar["updated_at"]


def test_two_passengers_can_swap_id_numbers_in_one_save(client: TestClient, db: psycopg.Connection) -> None:
    """The duplicate-ID rule is checked when the save commits, not row by row."""
    booking_id = book(client, insert_listing(db), seats=2)
    sara, omar = save(client, booking_id, [person("Sara Demo", "DEMOA"), person("Omar Demo", "DEMOB")]).json()["passengers"]

    response = save(client, booking_id, [person("Sara Demo", "DEMOB", sara["id"]), person("Omar Demo", "DEMOA", omar["id"])])

    assert response.status_code == 200, response.text
    assert stored(db, booking_id) == [("Sara Demo", "DEMOB"), ("Omar Demo", "DEMOA")]


def test_clearing_the_list_removes_every_passenger(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, insert_listing(db), seats=2)
    save(client, booking_id, [person("Sara Demo", "DEMO1")])

    data = save(client, booking_id, []).json()

    assert (data["submitted"], data["complete"]) == (0, False)
    assert stored(db, booking_id) == []


# === Booking inventory is never touched ==========================================================


def test_saving_passengers_never_changes_seats_price_or_status(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db, capacity=10, price="150")
    booking_id = book(client, trip, seats=3)
    before = booking_row(db, booking_id)
    availability = client.get(f"/trips/{trip}/availability").json()
    bookings_before = db.execute("SELECT count(*) FROM bookings").fetchone()

    save(client, booking_id, [person("Sara Demo", "DEMO1"), person("Omar Demo", "DEMO2")])
    save(client, booking_id, [person("Lama Demo", "DEMO3")])

    assert booking_row(db, booking_id) == before
    assert db.execute("SELECT count(*) FROM bookings").fetchone() == bookings_before
    assert client.get(f"/trips/{trip}/availability").json()["remaining_seats"] == availability["remaining_seats"] == 7


def test_more_passengers_than_seats_is_refused_and_nothing_is_saved(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, insert_listing(db), seats=2)
    save(client, booking_id, [person("Sara Demo", "DEMO1")])

    response = save(client, booking_id, [person(f"Guest {name} Demo", f"DEMO9{i}") for i, name in enumerate("ABC")])

    assert response.status_code == 422
    assert response.json()["detail"] == "This booking has room for 2 passengers"
    assert stored(db, booking_id) == [("Sara Demo", "DEMO1")]


def test_a_failed_save_rolls_back_every_change(client: TestClient, db: psycopg.Connection) -> None:
    """The removal and the new passenger are both undone when a later entry is refused."""
    booking_id = book(client, insert_listing(db), seats=2)
    sara, omar = save(client, booking_id, [person("Sara Demo", "DEMO1"), person("Omar Demo", "DEMO2")]).json()["passengers"]
    version = client.get(f"/bookings/{booking_id}/passengers", headers=CUSTOMER).json()["version"]

    response = save(client, booking_id, [person("New Demo", "DEMO3"), person("Sara Demo", "DEMO1", 999_999)], version)

    assert response.status_code == 422
    assert stored(db, booking_id) == [("Sara Demo", "DEMO1"), ("Omar Demo", "DEMO2")]
    assert client.get(f"/bookings/{booking_id}/passengers", headers=CUSTOMER).json()["version"] == version


# === Validation ==================================================================================


@pytest.mark.parametrize(
    "entry",
    [
        person("", "DEMO1"),
        person("A", "DEMO1"),
        person("12345", "DEMO1"),
        person("Sara <script>", "DEMO1"),
        person("x" * 151, "DEMO1"),
        person("Sara Demo", ""),
        person("Sara Demo", "DEMO"),
        person("Sara Demo", "1012345678"),  # Looks like a real national ID: only fictional DEMO IDs are accepted.
        person("Sara Demo", "A12345678"),
        person("Sara Demo", "DEMO-1234"),
        person("Sara Demo", "DEMO" + "1" * 17),
        {"full_name": "Sara Demo"},
        {"id_number": "DEMO1"},
        {**person("Sara Demo", "DEMO1"), "date_of_birth": "1990-01-01"},
        {**person("Sara Demo", "DEMO1"), "booking_id": 1},
        {**person("Sara Demo", "DEMO1"), "id": 0},
        {**person("Sara Demo", "DEMO1"), "id": "abc"},
    ],
)
def test_invalid_passengers_are_rejected(client: TestClient, db: psycopg.Connection, entry: dict) -> None:
    booking_id = book(client, insert_listing(db), seats=2)

    response = save(client, booking_id, [entry])

    assert response.status_code == 422
    assert stored(db, booking_id) == []


@pytest.mark.parametrize(
    "extra",
    [{"seat_count": 10}, {"user_id": 1}, {"booking_type": "full_charter"}, {"status": "confirmed"}],
)
def test_server_owned_fields_cannot_be_sent(client: TestClient, db: psycopg.Connection, extra: dict) -> None:
    booking_id = book(client, insert_listing(db), seats=2)
    response = client.put(
        f"/bookings/{booking_id}/passengers",
        headers=CUSTOMER,
        json={"expected_version": 0, "passengers": [person("Sara Demo", "DEMO1")], **extra},
    )
    assert response.status_code == 422
    assert booking_row(db, booking_id)[3:5] == (2, "pending")


@pytest.mark.parametrize(
    "payload",
    [
        {"passengers": []},
        {"expected_version": -1, "passengers": []},
        {"expected_version": 0},
        {"expected_version": 0, "passengers": "Sara"},
        {"expected_version": 0, "passengers": [person("Sara Demo", "DEMO1"), person("Omar Demo", "demo1")]},
        {"expected_version": 0, "passengers": [person("Sara Demo", "DEMO1", 5), person("Omar Demo", "DEMO2", 5)]},
        {"expected_version": 0, "passengers": [person("Guest Demo", f"DEMO{i}") for i in range(501)]},
    ],
)
def test_malformed_lists_are_rejected(client: TestClient, db: psycopg.Connection, payload: dict) -> None:
    booking_id = book(client, insert_listing(db), seats=2)
    assert client.put(f"/bookings/{booking_id}/passengers", headers=CUSTOMER, json=payload).status_code == 422
    assert stored(db, booking_id) == []


def test_errors_and_logs_never_repeat_passenger_details(
    client: TestClient, db: psycopg.Connection, caplog: pytest.LogCaptureFixture
) -> None:
    booking_id = book(client, insert_listing(db), seats=1)
    caplog.set_level(logging.DEBUG)

    responses = [
        save(client, booking_id, [person("Zainab Secretname", "1098765432")]),
        save(client, booking_id, [person("Zainab Secretname", "DEMO777"), person("Huda Secretname", "DEMO778")]),
        save(client, booking_id, [person("Zainab Secretname", "DEMO777")], version=99),
        save(client, booking_id, [person("Zainab Secretname", "DEMO777")], version=0, headers=OTHER_CUSTOMER),
    ]

    assert [response.status_code for response in responses] == [422, 422, 409, 404]
    for text in [*(response.text for response in responses), caplog.text]:
        for secret in ("Secretname", "1098765432", "DEMO777", "DEMO778"):
            assert secret not in text


# === Authorization ===============================================================================


def test_customers_cannot_read_or_change_another_customers_passengers(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, insert_listing(db), seats=2)
    save(client, booking_id, [person("Sara Demo", "DEMO1")])

    read = client.get(f"/bookings/{booking_id}/passengers", headers=OTHER_CUSTOMER)
    write = save(client, booking_id, [person("Intruder Demo", "DEMO9")], version=1, headers=OTHER_CUSTOMER)

    # The same answer as for a booking that does not exist, so its existence is not revealed.
    assert (read.status_code, read.json()) == (404, {"detail": "Booking not found"})
    assert (write.status_code, write.json()) == (404, {"detail": "Booking not found"})
    assert client.get("/bookings/999999/passengers", headers=OTHER_CUSTOMER).json() == {"detail": "Booking not found"}
    assert stored(db, booking_id) == [("Sara Demo", "DEMO1")]


def test_a_passenger_of_another_booking_cannot_be_changed_through_this_one(
    client: TestClient, db: psycopg.Connection
) -> None:
    trip = insert_listing(db, capacity=10)
    mine = book(client, trip, seats=2)
    mine_too = book(client, trip, seats=2)
    theirs = book(client, trip, seats=2, headers=OTHER_CUSTOMER)
    own_other = save(client, mine_too, [person("Sara Demo", "DEMO1")]).json()["passengers"][0]["id"]
    foreign = save(client, theirs, [person("Noura Demo", "DEMO2")], headers=OTHER_CUSTOMER).json()["passengers"][0]["id"]

    for passenger_id in (own_other, foreign):
        response = save(client, mine, [person("Hijacked Demo", "DEMO3", passenger_id)])
        assert response.status_code == 422
        assert response.json()["detail"] == "A passenger in the list does not belong to this booking"

    assert stored(db, mine) == []
    assert stored(db, mine_too) == [("Sara Demo", "DEMO1")]
    assert stored(db, theirs) == [("Noura Demo", "DEMO2")]


@pytest.mark.parametrize("headers", [OWNER, ADMIN, NO_PROFILE])
def test_only_customers_use_the_passenger_endpoints(
    client: TestClient, db: psycopg.Connection, headers: dict[str, str]
) -> None:
    booking_id = book(client, insert_listing(db), seats=1)
    save(client, booking_id, [person("Sara Demo", "DEMO1")])

    assert client.get(f"/bookings/{booking_id}/passengers", headers=headers).status_code == 403
    assert save(client, booking_id, [], version=1, headers=headers).status_code == 403
    assert stored(db, booking_id) == [("Sara Demo", "DEMO1")]


def test_passenger_endpoints_require_a_token(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, insert_listing(db), seats=1)
    assert client.get(f"/bookings/{booking_id}/passengers").status_code == 401
    assert client.put(f"/bookings/{booking_id}/passengers", json={"expected_version": 0, "passengers": []}).status_code == 401


def test_invalid_booking_ids_are_422(client: TestClient) -> None:
    assert client.get("/bookings/0/passengers", headers=CUSTOMER).status_code == 422
    assert client.get("/bookings/abc/passengers", headers=CUSTOMER).status_code == 422
    assert client.get(f"/bookings/{2**63}/passengers", headers=CUSTOMER).status_code == 422


# === Booking status ==============================================================================


@pytest.mark.parametrize(
    ("status", "days"), [("cancelled", 3), ("completed", -2), ("pending", -1), ("confirmed", -0.01)]
)
def test_cancelled_completed_or_departed_bookings_are_read_only(
    client: TestClient, db: psycopg.Connection, status: str, days: float
) -> None:
    customer = user_id(db, CUSTOMER_UID)
    booking_id = insert_booking(db, insert_listing(db), customer, days=days)
    db.execute(
        "INSERT INTO passenger_info (booking_id, submitted_by_user_id, full_name, national_id) "
        "VALUES (%s, %s, 'Sara Demo', 'DEMO1')",
        (booking_id, customer),
    )
    db.execute(
        "UPDATE bookings SET status = %s, cancelled_at = CASE WHEN %s = 'cancelled' THEN now() END "
        "WHERE booking_id = %s",
        (status, status, booking_id),
    )

    data = client.get(f"/bookings/{booking_id}/passengers", headers=CUSTOMER).json()
    response = save(client, booking_id, [])

    assert (data["can_edit"], data["submitted"]) == (False, 1)
    assert response.status_code == 409
    assert stored(db, booking_id) == [("Sara Demo", "DEMO1")]
    assert client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()["can_edit_passengers"] is False


def test_cancelling_keeps_the_details_but_locks_them(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = book(client, insert_listing(db), seats=2)
    save(client, booking_id, [person("Sara Demo", "DEMO1")])

    assert client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER).status_code == 200

    assert save(client, booking_id, [person("Sara Demo", "DEMO1"), person("Omar Demo", "DEMO2")]).status_code == 409
    assert stored(db, booking_id) == [("Sara Demo", "DEMO1")]


def test_an_outdated_list_is_refused(client: TestClient, db: psycopg.Connection) -> None:
    """Two devices load version 0; the second save must not silently overwrite the first."""
    booking_id = book(client, insert_listing(db), seats=2)

    first = save(client, booking_id, [person("Sara Demo", "DEMO1")], version=0)
    second = save(client, booking_id, [person("Omar Demo", "DEMO2")], version=0)

    assert first.status_code == 200
    assert (second.status_code, second.json()["detail"]) == (
        409, "The passenger details were changed elsewhere. Reload them and try again.",
    )
    assert stored(db, booking_id) == [("Sara Demo", "DEMO1")]


# === Public responses ============================================================================


def test_public_trip_responses_never_contain_passenger_details(client: TestClient, db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    booking_id = book(client, trip, seats=2)
    save(client, booking_id, [person("Unique Passengername", "DEMOPUBLIC1")])

    for path in ("/trips", f"/trips/{trip}", f"/trips/{trip}/availability", "/trips/filters"):
        response = client.get(path)
        assert response.status_code == 200
        assert "Passengername" not in response.text and "DEMOPUBLIC1" not in response.text
        assert "passenger" not in response.text.lower()


# === Owner manifest ==============================================================================


@pytest.fixture
def owners(client: TestClient) -> TestClient:
    register_owner(client, OTHER_OWNER_UID, "owner.two@example.com")
    return client


def test_owner_manifest_lists_upcoming_bookings_and_names(owners: TestClient, db: psycopg.Connection) -> None:
    client = owners
    trip = owned_listing(db, capacity=10, title="رحلة غروب Sunset cruise")
    first = book(client, trip, seats=2)
    second = book(client, trip, seats=3, headers=OTHER_CUSTOMER)
    later = book(client, trip, seats=1, day=first_day() + timedelta(days=1))
    cancelled = book(client, trip, seats=1)
    save(client, first, [person("Sara Demo", "DEMO000123"), person("Omar Demo", "DEMO000456")])
    save(client, cancelled, [person("Gone Demo", "DEMO000999")])
    client.post(f"/bookings/{cancelled}/cancel", headers=CUSTOMER)

    response = client.get(f"/owner/listings/{trip}/manifest", headers=OWNER)

    assert response.status_code == 200, response.text
    manifest = response.json()
    assert (manifest["listing_id"], manifest["title"]) == (trip, "رحلة غروب Sunset cruise")
    day_one, day_two = manifest["departures"]
    assert datetime.fromisoformat(day_one["departure_at"]) == datetime.combine(first_day(), time(17), SAUDI_TIME)
    assert (day_one["reserved"], day_one["submitted"], day_one["complete"]) == (5, 2, False)
    assert [b["booking_id"] for b in day_one["bookings"]] == [first, second]
    payment = day_one["bookings"][0].pop("payment")
    assert (payment["simulated"], payment["status"], payment["disputed"]) == (True, "pending", False)
    assert "amount_sar" not in payment
    assert day_one["bookings"][0] == {
        "booking_id": first,
        "booking_type": "shared",
        "status": "pending",
        "seat_count": 2,
        "submitted": 2,
        "complete": True,
        "passengers": [
            {"full_name": "Sara Demo", "id_number_last4": "0123"},
            {"full_name": "Omar Demo", "id_number_last4": "0456"},
        ],
        "can_confirm_completion": False,
        "can_cancel": True,
    }
    # Missing details are shown as missing, never filled in.
    assert (day_one["bookings"][1]["submitted"], day_one["bookings"][1]["passengers"]) == (0, [])
    assert [b["booking_id"] for b in day_two["bookings"]] == [later]
    # Cancelled bookings, full ID numbers and customer accounts never appear.
    listed = [b["booking_id"] for departure in manifest["departures"] for b in departure["bookings"]]
    assert cancelled not in listed and "Gone Demo" not in response.text
    for private in ("DEMO000123", "example.com", "customer", "total_price", "unit_price"):
        assert private not in response.text


def test_manifest_leaves_out_past_departures(owners: TestClient, db: psycopg.Connection) -> None:
    trip = owned_listing(db)
    insert_booking(db, trip, user_id(db, CUSTOMER_UID), status="completed", days=-3)

    assert owners.get(f"/owner/listings/{trip}/manifest", headers=OWNER).json()["departures"] == []


def test_manifest_of_a_listing_without_bookings_is_empty(owners: TestClient, db: psycopg.Connection) -> None:
    trip = owned_listing(db)
    data = owners.get(f"/owner/listings/{trip}/manifest", headers=OWNER).json()
    assert data["departures"] == []


def test_owners_only_see_manifests_of_their_own_listings(owners: TestClient, db: psycopg.Connection) -> None:
    client = owners
    trip = owned_listing(db)
    booking_id = book(client, trip, seats=1)
    save(client, booking_id, [person("Sara Demo", "DEMO1")])

    other_owner = client.get(f"/owner/listings/{trip}/manifest", headers=OTHER_OWNER)
    unowned = client.get(f"/owner/listings/{insert_listing(db)}/manifest", headers=OWNER)

    assert (other_owner.status_code, other_owner.json()) == (404, {"detail": "Listing not found"})
    assert unowned.status_code == 404
    assert client.get("/owner/listings/999999/manifest", headers=OWNER).status_code == 404
    assert client.get("/owner/listings/0/manifest", headers=OWNER).status_code == 422


@pytest.mark.parametrize("headers", [CUSTOMER, ADMIN, NO_PROFILE])
def test_only_owners_read_manifests(owners: TestClient, db: psycopg.Connection, headers: dict[str, str]) -> None:
    trip = owned_listing(db)
    assert owners.get(f"/owner/listings/{trip}/manifest", headers=headers).status_code == 403
    assert owners.get(f"/owner/listings/{trip}/manifest").status_code == 401


def test_owners_cannot_change_passengers(owners: TestClient, db: psycopg.Connection) -> None:
    trip = owned_listing(db)
    booking_id = book(owners, trip, seats=1)
    for method in ("put", "post", "delete"):
        response = owners.request(method, f"/owner/listings/{trip}/manifest", headers=OWNER, json={})
        assert response.status_code == 405
    assert owners.get(f"/bookings/{booking_id}/passengers", headers=OWNER).status_code == 403


# === Database rules ==============================================================================


def test_database_refuses_moving_passengers_or_adding_to_cancelled_bookings(db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    customer = insert_customer(db)
    first = insert_booking(db, trip, customer)
    second = insert_booking(db, trip, customer, days=4)
    passenger_id = db.execute(
        "INSERT INTO passenger_info (booking_id, submitted_by_user_id, full_name, national_id) "
        "VALUES (%s, %s, 'Sara Demo', 'DEMO1') RETURNING passenger_id",
        (first, customer),
    ).fetchone()[0]

    with pytest.raises(CheckViolation, match="another booking"):
        db.execute("UPDATE passenger_info SET booking_id = %s WHERE passenger_id = %s", (second, passenger_id))
    db.execute("UPDATE bookings SET status = 'cancelled' WHERE booking_id = %s", (second,))
    with pytest.raises(CheckViolation, match="cancelled"):
        db.execute(
            "INSERT INTO passenger_info (booking_id, submitted_by_user_id, full_name, national_id) "
            "VALUES (%s, %s, 'Omar Demo', 'DEMO2')",
            (second, customer),
        )


def test_duplicate_ids_in_one_booking_are_refused_at_commit(db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    customer = insert_customer(db)
    booking_id = insert_booking(db, trip, customer)
    other = insert_booking(db, trip, customer, days=4)
    insert = (
        "INSERT INTO passenger_info (booking_id, submitted_by_user_id, full_name, national_id) "
        "VALUES (%s, %s, 'Guest Demo', %s)"
    )

    with pytest.raises(UniqueViolation):
        with db.transaction():
            db.execute(insert, (booking_id, customer, "DEMO1"))
            db.execute(insert, (booking_id, customer, "DEMO1"))
    db.execute(insert, (booking_id, customer, "DEMO1"))
    db.execute(insert, (other, customer, "DEMO1"))  # The same ID may appear on another booking.
    assert db.execute("SELECT count(*) FROM passenger_info").fetchone() == (2,)


def test_deleting_a_booking_deletes_its_passengers(db: psycopg.Connection) -> None:
    trip = insert_listing(db)
    customer = insert_customer(db)
    booking_id = insert_booking(db, trip, customer)
    db.execute(
        "INSERT INTO passenger_info (booking_id, submitted_by_user_id, full_name, national_id) "
        "VALUES (%s, %s, 'Sara Demo', 'DEMO1')",
        (booking_id, customer),
    )
    db.execute("DELETE FROM bookings WHERE booking_id = %s", (booking_id,))
    assert db.execute("SELECT count(*) FROM passenger_info").fetchone() == (0,)


# === Concurrency against real PostgreSQL =========================================================

WORKERS = 6


def run_together(connect: ConnectionFactory, attempts: list) -> tuple[list[Any], list[Exception]]:
    barrier = threading.Barrier(len(attempts))
    results: list[Any] = []
    errors: list[Exception] = []
    lock = threading.Lock()

    def run(attempt) -> None:
        with connect() as connection:
            barrier.wait()
            try:
                value = attempt(connection)
            except Exception as error:  # noqa: BLE001  (collected and asserted on below)
                with lock:
                    errors.append(error)
            else:
                with lock:
                    results.append(value)

    threads = [threading.Thread(target=run, args=(attempt,)) for attempt in attempts]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join(timeout=60)
    assert not any(thread.is_alive() for thread in threads), "a passenger save never finished"
    return results, errors


def update(*people: tuple[str, str], version: int = 0) -> PassengerListUpdate:
    return PassengerListUpdate(
        expected_version=version, passengers=[{"full_name": name, "id_number": number} for name, number in people]
    )


def test_simultaneous_saves_from_the_same_version_keep_exactly_one(db: psycopg.Connection, connect: ConnectionFactory) -> None:
    customer = insert_customer(db)
    booking_id = insert_booking(db, insert_listing(db), customer, seats=3)

    def attempt(index: int):
        lists = update((f"Guest {chr(65 + index)} Demo", f"DEMO{index}A"), (f"Guest {chr(65 + index)} Two", f"DEMO{index}B"))
        return lambda connection: passengers.save_passengers(connection, customer, booking_id, lists)

    results, errors = run_together(connect, [attempt(index) for index in range(WORKERS)])

    assert len(results) == 1
    assert len(errors) == WORKERS - 1 and all(isinstance(error, passengers.OutdatedList) for error in errors)
    assert len(stored(db, booking_id)) == 2  # One whole list, never a mix of two.
    assert db.execute("SELECT passengers_version FROM bookings WHERE booking_id = %s", (booking_id,)).fetchone() == (1,)


def test_cancelling_while_saving_never_adds_passengers_to_a_cancelled_booking(
    db: psycopg.Connection, connect: ConnectionFactory
) -> None:
    from app import bookings

    customer = insert_customer(db)
    trip = insert_listing(db)
    booking_id = insert_booking(db, trip, customer, seats=2)

    def cancel(connection: psycopg.Connection) -> str:
        return bookings.cancel_booking(connection, customer, booking_id).status

    def add(connection: psycopg.Connection) -> int:
        return passengers.save_passengers(connection, customer, booking_id, update(("Sara Demo", "DEMO1"))).submitted

    results, errors = run_together(connect, [cancel, add])

    assert "cancelled" in results
    assert all(isinstance(error, passengers.PassengersLocked) for error in errors)
    status = db.execute("SELECT status FROM bookings WHERE booking_id = %s", (booking_id,)).fetchone()[0]
    assert status == "cancelled"
    # Either the save finished before the cancellation (1 passenger kept, locked) or it was refused (none).
    assert len(stored(db, booking_id)) == (1 if 1 in results else 0)


def test_saves_on_different_bookings_do_not_block_each_other(db: psycopg.Connection, connect: ConnectionFactory) -> None:
    trip = insert_listing(db, capacity=20)
    customer = insert_customer(db)
    booking_ids = [insert_booking(db, trip, customer, seats=2) for _ in range(WORKERS)]

    def attempt(booking_id: int):
        return lambda connection: passengers.save_passengers(
            connection, customer, booking_id, update(("Sara Demo", f"DEMO{booking_id}"))
        ).booking_id

    results, errors = run_together(connect, [attempt(booking_id) for booking_id in booking_ids])

    assert errors == []
    assert sorted(results) == sorted(booking_ids)
    assert db.execute("SELECT sum(seat_count) FROM bookings WHERE listing_id = %s", (trip,)).fetchone() == (12,)


def test_saving_passengers_while_others_book_keeps_capacity(db: psycopg.Connection, connect: ConnectionFactory) -> None:
    """Passenger saves lock the booking row, bookings lock the listing row: neither blocks or breaks the other."""
    from app import bookings
    from app.bookings import BookingRequest

    trip = insert_listing(db, capacity=6)
    holder = insert_customer(db)
    held = bookings.create_booking(
        db, holder, BookingRequest(trip_id=trip, departure_date=first_day(), seat_count=2, booking_type="shared",
                                   request_id=uuid.uuid4())
    )[0].id

    def save_list(connection: psycopg.Connection) -> str:
        passengers.save_passengers(connection, holder, held, update(("Sara Demo", "DEMO1"), ("Omar Demo", "DEMO2")))
        return "saved"

    def book_seats(customer: int):
        def attempt(connection: psycopg.Connection) -> str:
            request = BookingRequest(
                trip_id=trip, departure_date=first_day(), seat_count=2, booking_type="shared", request_id=uuid.uuid4()
            )
            bookings.create_booking(connection, customer, request)
            return "booked"

        return attempt

    customers = [insert_customer(db) for _ in range(WORKERS - 1)]
    results, errors = run_together(connect, [save_list, *[book_seats(customer) for customer in customers]])

    assert "saved" in results
    assert results.count("booked") == 2  # 2 held + 2 × 2 = 6 seats.
    assert db.execute(
        "SELECT sum(seat_count) FROM bookings WHERE listing_id = %s AND status <> 'cancelled'", (trip,)
    ).fetchone() == (6,)
    assert len(stored(db, held)) == 2
