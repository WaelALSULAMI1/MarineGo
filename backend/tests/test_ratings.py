"""Issue #12: verified 1-5 star trip ratings and the boat owner's aggregate, on a real PostgreSQL schema."""

import psycopg
import pytest
from fastapi.testclient import TestClient
from psycopg.errors import CheckViolation, UniqueViolation

from tests.test_bookings import (  # noqa: F401  (client and trusted_certificates are fixtures)
    ADMIN,
    CUSTOMER,
    CUSTOMER_UID,
    OTHER_CUSTOMER,
    OTHER_CUSTOMER_UID,
    OWNER,
    client,
    trusted_certificates,
)
from tests.test_passengers import OTHER_OWNER_UID, insert_booking, owned_listing, owners, user_id  # noqa: F401


def rate(client: TestClient, booking_id: int, stars: object, headers: dict[str, str] = CUSTOMER):
    return client.post(f"/bookings/{booking_id}/rating", headers=headers, json={"rating": stars})


def completed(db: psycopg.Connection, trip: int, uid: str = CUSTOMER_UID) -> int:
    return insert_booking(db, trip, user_id(db, uid), status="completed", days=-2)


def stored(db: psycopg.Connection, booking_id: int) -> list[tuple]:
    return db.execute("SELECT rating, comment FROM rating_reviews WHERE booking_id = %s", (booking_id,)).fetchall()


def test_a_completed_booking_is_rated_once(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = completed(db, owned_listing(db))
    assert client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()["can_rate"] is True

    response = rate(client, booking_id, 4)
    again = rate(client, booking_id, 5)

    assert response.status_code == 201, response.text
    assert (response.json()["rating"], response.json()["can_rate"]) == (4, False)
    assert again.status_code == 409 and again.json()["detail"] == "This trip is already rated"
    assert stored(db, booking_id) == [(4, None)]


@pytest.mark.parametrize("status", ["pending", "confirmed", "cancelled"])
def test_unfinished_or_cancelled_bookings_cannot_be_rated(client: TestClient, db: psycopg.Connection, status: str) -> None:
    booking_id = insert_booking(db, owned_listing(db), user_id(db, CUSTOMER_UID), status=status, days=-2)
    assert client.get(f"/bookings/{booking_id}", headers=CUSTOMER).json()["can_rate"] is False

    response = rate(client, booking_id, 5)

    assert response.status_code == 409 and response.json()["detail"] == "Only completed trips can be rated"
    assert stored(db, booking_id) == []


def test_only_the_bookings_customer_can_rate_it(client: TestClient, db: psycopg.Connection) -> None:
    booking_id = completed(db, owned_listing(db))

    assert rate(client, booking_id, 5, OTHER_CUSTOMER).status_code == 404
    assert rate(client, booking_id, 5, OWNER).status_code == 403
    assert rate(client, booking_id, 5, ADMIN).status_code == 403
    assert stored(db, booking_id) == []


@pytest.mark.parametrize("body", [{"rating": 0}, {"rating": 6}, {"rating": 3.5}, {"rating": "five"}, {},
                                  {"rating": 5, "comment": "Great"}, {"rating": 5, "user_id": 1}])
def test_only_whole_stars_from_1_to_5_are_accepted(client: TestClient, db: psycopg.Connection, body: dict) -> None:
    booking_id = completed(db, owned_listing(db))

    assert client.post(f"/bookings/{booking_id}/rating", headers=CUSTOMER, json=body).status_code == 422
    assert stored(db, booking_id) == []


def test_the_owner_average_covers_all_their_listings(owners: TestClient, db: psycopg.Connection) -> None:
    client = owners
    sunset, fishing = owned_listing(db), owned_listing(db)
    other_owners_trip = owned_listing(db, OTHER_OWNER_UID)

    def reputation(trip: int) -> tuple:
        details = client.get(f"/trips/{trip}").json()
        return details["operator_rating_average"], details["operator_rating_count"]

    assert reputation(sunset) == (None, 0)
    rate(client, completed(db, sunset), 5)
    rate(client, completed(db, sunset, OTHER_CUSTOMER_UID), 4, OTHER_CUSTOMER)
    assert reputation(sunset) == ("4.5", 2)
    rate(client, completed(db, fishing), 2)

    assert reputation(sunset) == reputation(fishing) == ("3.7", 3)  # (5 + 4 + 2) / 3, one decimal
    assert reputation(other_owners_trip) == (None, 0)


def test_the_database_refuses_invalid_ratings_on_its_own(client: TestClient, db: psycopg.Connection) -> None:
    trip, customer = owned_listing(db), user_id(db, CUSTOMER_UID)
    pending = insert_booking(db, trip, customer, status="pending")
    done = completed(db, trip)
    insert = "INSERT INTO rating_reviews (booking_id, user_id, rating) VALUES (%s, %s, %s)"

    with pytest.raises(CheckViolation):
        db.execute(insert, (pending, customer, 5))
    with pytest.raises(CheckViolation):
        db.execute(insert, (done, user_id(db, OTHER_CUSTOMER_UID), 5))
    with pytest.raises(CheckViolation):
        db.execute(insert, (done, customer, 6))
    db.execute(insert, (done, customer, 5))
    with pytest.raises(UniqueViolation):
        db.execute(insert, (done, customer, 4))
