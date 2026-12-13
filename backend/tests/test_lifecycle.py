"""Issue #14: the whole MarineGo workflow through the API, from a new boat owner to a rated trip.

An API integration test, not a frontend end-to-end test: it calls the real FastAPI endpoints with signed
Firebase-style tokens against a real PostgreSQL schema, in the order the app uses them. Nothing is inserted into the
database directly; the administrator role is granted with the server-side command (app/grant_admin.py), as in real
use. The only shortcut is time: `end_trip` moves the booked departure into the past, so the trip can end without
waiting a day.
"""

from collections.abc import Iterator
from decimal import Decimal

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.grant_admin import grant_admin
from tests.test_admin_review import (
    ADMIN_EMAIL,
    ADMIN_UID,
    EXPIRY,
    approve_everything_waiting,
    boat_with_documents,
    captain_with_license,
    publish,
    requests,
)
from tests.test_auth import (  # noqa: F401  (trusted_certificates is an autouse fixture)
    CUSTOMER_UID,
    OWNER_UID,
    auth_settings,
    build_client,
    register,
    trusted_certificates,
)
from tests.test_bookings import CUSTOMER, OWNER, body
from tests.test_documents import upload
from tests.test_escrow import PEOPLE, end_trip, payment
from tests.test_owner_listings import create
from tests.test_passengers import save


@pytest.fixture
def client(db: psycopg.Connection) -> Iterator[TestClient]:
    with build_client(db, auth_settings()) as test_client:
        yield test_client


def notifications(client: TestClient, headers: dict[str, str]) -> list[str]:
    response = client.get("/me/notifications", headers=headers)
    assert response.status_code == 200, response.text
    return sorted(item["type"] for item in response.json()["notifications"])


def test_owner_verification_to_a_rated_trip(client: TestClient, db: psycopg.Connection) -> None:
    # Accounts: the owner and the customer create their profiles; an administrator is granted on the server.
    owner = register(client, OWNER_UID, "owner.test@example.com", full_name="Test Owner", role="boat_owner",
                     business_name="Test Boats")
    assert (owner.status_code, owner.json()["verified_operator"]) == (201, False)
    assert register(client, CUSTOMER_UID, "customer.test@example.com", full_name="Test Customer",
                    role="customer").status_code == 201
    assert register(client, ADMIN_UID, ADMIN_EMAIL, full_name="Test Admin", role="customer").status_code == 201
    grant_admin(db, ADMIN_EMAIL)

    # Verification: identity document, a boat with its license and registration, a captain with a license.
    assert upload(client, expiry_date=EXPIRY).status_code == 201
    boat_id = boat_with_documents(client, capacity=8)
    captain_id = captain_with_license(client)
    assert len(requests(client)) == 5
    approve_everything_waiting(client)
    assert requests(client) == []
    assert client.get("/me", headers=OWNER).json()["verified_operator"] is True

    # Listing: a draft, published directly by the verified owner.
    trip = create(client, title="Sunset cruise", capacity=6, price_sar="150.00", boat_id=boat_id,
                  captain_id=captain_id)["id"]
    assert publish(client, trip).json()["status"] == "published"

    # Discovery and booking.
    assert trip in {item["id"] for item in client.get("/trips").json()}
    assert client.get(f"/trips/{trip}").json()["operator_rating_count"] == 0
    booking = client.post("/bookings", headers=CUSTOMER, json=body(trip, seats=2))
    assert booking.status_code == 201, booking.text
    booking_id = booking.json()["id"]
    assert (booking.json()["status"], booking.json()["total_price_sar"]) == ("pending", "300.00")
    assert booking.json()["hold_expires_at"] is not None

    # Passengers, then the simulated payment within the hold.
    assert save(client, booking_id, PEOPLE[:2]).status_code == 200
    paid = client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER)
    assert (paid.status_code, paid.json()["status"], paid.json()["payment"]["status"]) == (200, "confirmed", "held")
    manifest = client.get(f"/owner/listings/{trip}/manifest", headers=OWNER).json()
    [departure] = manifest["departures"]
    assert (departure["reserved"], departure["complete"]) == (2, True)

    # The trip takes place; the owner confirms, then the customer confirms, which releases the payment.
    end_trip(db, booking_id)
    assert client.post(f"/owner/bookings/{booking_id}/confirm-completion", headers=OWNER).status_code == 200
    assert payment(db, booking_id)[:3] == ("confirmed", "held", "not_released")
    completed = client.post(f"/bookings/{booking_id}/confirm-completion", headers=CUSTOMER)
    assert (completed.json()["status"], completed.json()["payment"]["status"]) == ("completed", "released")
    assert payment(db, booking_id) == ("completed", "held", "released", True, True, False)

    # Rating and the operator's average.
    rated = client.post(f"/bookings/{booking_id}/rating", headers=CUSTOMER, json={"rating": 5})
    assert (rated.status_code, rated.json()["rating"], rated.json()["can_rate"]) == (201, 5, False)
    details = client.get(f"/trips/{trip}").json()
    assert (Decimal(details["operator_rating_average"]), details["operator_rating_count"]) == (Decimal("5.0"), 1)

    # Notifications of the booking events, each to the right person.
    assert notifications(client, OWNER) == ["new_booking"]
    assert notifications(client, CUSTOMER) == ["booking_confirmation", "rating_request"]
