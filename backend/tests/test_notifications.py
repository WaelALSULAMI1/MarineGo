"""Issue #13: in-app notifications of booking events, and the public trip details a shared link opens.

API tests against a real PostgreSQL schema with signed Firebase-style tokens, plus migration 0013.
"""

import psycopg
from fastapi.testclient import TestClient

from app.migrations import apply_migrations, discover_migrations
from app.notifications import notify_booking
from tests.conftest import ConnectionFactory
from tests.test_bookings import (  # noqa: F401  (client and trusted_certificates are fixtures)
    CUSTOMER,
    OTHER_CUSTOMER,
    OWNER,
    client,
    insert_listing,
    trusted_certificates,
)
from tests.test_escrow import booked, customer_confirms, end_trip, owner_cancels, owner_confirms, paid
from tests.test_passengers import NO_PROFILE, owned_listing, owners  # noqa: F401


def inbox(client: TestClient, headers: dict[str, str]) -> dict:
    response = client.get("/me/notifications", headers=headers)
    assert response.status_code == 200, response.text
    return response.json()


def events(client: TestClient, headers: dict[str, str]) -> list[tuple[str, int | None]]:
    return sorted((item["type"], item["booking_id"]) for item in inbox(client, headers)["notifications"])


def test_each_booking_event_reaches_the_right_person(owners: TestClient, db: psycopg.Connection) -> None:
    client = owners
    _, booking_id = paid(client, db)
    end_trip(db, booking_id)
    owner_confirms(client, booking_id)
    customer_confirms(client, booking_id)

    assert events(client, CUSTOMER) == [("booking_confirmation", booking_id), ("rating_request", booking_id)]
    assert events(client, OWNER) == [("new_booking", booking_id)]
    assert events(client, OTHER_CUSTOMER) == []
    message = inbox(client, CUSTOMER)["notifications"][-1]["message"]
    assert message.startswith(f"Your booking #{booking_id} for ") and message.endswith(" is confirmed.")


def test_a_cancellation_tells_the_other_party(owners: TestClient, db: psycopg.Connection) -> None:
    client = owners
    _, by_customer = booked(client, db)
    _, paid_by_owner = paid(client, db)
    _, unpaid_by_owner = booked(client, db)

    client.post(f"/bookings/{by_customer}/cancel", headers=CUSTOMER)
    owner_cancels(client, paid_by_owner, reason="عطل في المحرك - Engine fault")
    owner_cancels(client, unpaid_by_owner, reason="Bad weather")

    def cancellations(headers: dict[str, str]) -> list[tuple]:
        notifications = inbox(client, headers)["notifications"]
        return [(n["booking_id"], n["reason"], n["refunded"]) for n in notifications if n["type"] == "booking_cancelled"]

    assert cancellations(OWNER) == [(by_customer, None, None)]
    # The owner's own words, unchanged and with no English added, and the refund as a fact the app words itself.
    assert cancellations(CUSTOMER) == [
        (unpaid_by_owner, "Bad weather", False),
        (paid_by_owner, "عطل في المحرك - Engine fault", True),
    ]
    others = [item for item in inbox(client, CUSTOMER)["notifications"] if item["type"] != "booking_cancelled"]
    assert others and all(item["reason"] is None and item["refunded"] is None for item in others)


def test_repeated_events_are_stored_once(owners: TestClient, db: psycopg.Connection) -> None:
    client = owners
    _, booking_id = paid(client, db)

    client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER)
    client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER)
    client.post(f"/bookings/{booking_id}/cancel", headers=CUSTOMER)
    notify_booking(db, booking_id, "booking_confirmation")

    assert events(client, CUSTOMER) == [("booking_confirmation", booking_id)]
    assert events(client, OWNER) == [("booking_cancelled", booking_id), ("new_booking", booking_id)]


def test_read_and_unread(owners: TestClient, db: psycopg.Connection) -> None:
    client = owners
    paid(client, db)
    paid(client, db)
    first, second = inbox(client, CUSTOMER)["notifications"]
    assert inbox(client, CUSTOMER)["unread_count"] == 2 and not first["read"]

    after_one = client.post(f"/me/notifications/{first['id']}/read", headers=CUSTOMER).json()
    read_at = db.execute("SELECT read_at FROM notifications WHERE notification_id = %s", (first["id"],)).fetchone()
    again = client.post(f"/me/notifications/{first['id']}/read", headers=CUSTOMER).json()

    assert after_one["unread_count"] == again["unread_count"] == 1
    assert [item["read"] for item in again["notifications"]] == [True, False]
    first_read_at = db.execute("SELECT read_at FROM notifications WHERE notification_id = %s", (first["id"],))
    assert first_read_at.fetchone() == read_at
    everything = client.post("/me/notifications/read-all", headers=CUSTOMER).json()
    assert everything["unread_count"] == 0 and all(item["read"] for item in everything["notifications"])
    assert inbox(client, OWNER)["unread_count"] == 2  # the owner's own notifications are untouched


def test_notifications_are_private(owners: TestClient, db: psycopg.Connection) -> None:
    client = owners
    paid(client, db)
    notification_id = inbox(client, CUSTOMER)["notifications"][0]["id"]

    assert client.post(f"/me/notifications/{notification_id}/read", headers=OTHER_CUSTOMER).status_code == 404
    assert client.post(f"/me/notifications/{notification_id}/read", headers=OWNER).status_code == 404
    client.post("/me/notifications/read-all", headers=OTHER_CUSTOMER)
    assert inbox(client, CUSTOMER)["unread_count"] == 1
    assert client.post("/me/notifications/0/read", headers=CUSTOMER).status_code == 422
    assert client.get("/me/notifications", headers=NO_PROFILE).status_code == 403
    assert client.get("/me/notifications").status_code == 401


def test_a_notification_failure_never_undoes_the_booking_change(owners: TestClient, db: psycopg.Connection) -> None:
    client = owners
    _, booking_id = booked(client, db)
    db.execute("ALTER TABLE notifications RENAME TO notifications_unavailable")
    try:
        response = client.post(f"/bookings/{booking_id}/pay", headers=CUSTOMER)
    finally:
        db.execute("ALTER TABLE notifications_unavailable RENAME TO notifications")

    assert response.status_code == 200 and response.json()["status"] == "confirmed"
    assert events(client, CUSTOMER) == []


def test_a_shared_link_opens_only_a_public_trip(client: TestClient, db: psycopg.Connection) -> None:
    public = insert_listing(db)
    details = client.get(f"/trips/{public}")
    assert details.status_code == 200 and details.json()["id"] == public
    assert not {"booking_id", "passengers", "user_id", "owner_id", "email"} & set(details.json())

    for hidden in (insert_listing(db, status="draft"), insert_listing(db, status="archived")):
        assert client.get(f"/trips/{hidden}").status_code == 404
    suspended = insert_listing(db)
    db.execute("UPDATE trip_listings SET status = 'suspended', moderation_note = 'Fake' WHERE listing_id = %s",
               (suspended,))
    assert client.get(f"/trips/{suspended}").status_code == 404
    assert client.get("/trips/999999").status_code == 404
    assert client.get("/trips/abc").status_code == 422


def test_notification_migration_keeps_existing_notifications(connect: ConnectionFactory) -> None:
    migrations = discover_migrations()
    with connect() as connection:
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0013"])
        user = connection.execute(
            "INSERT INTO users (firebase_uid, full_name, email, role) VALUES ('uid-n', 'N', 'n@example.com', "
            "'customer') RETURNING user_id"
        ).fetchone()[0]
        connection.execute(
            "INSERT INTO notifications (user_id, notification_type, message) VALUES (%s, 'listing_status', 'Hi')",
            (user,),
        )

        assert [m.version for m in apply_migrations(connection, migrations)] == ["0013"]
        assert connection.execute("SELECT message, read_at, booking_id FROM notifications").fetchall() == [
            ("Hi", None, None)
        ]
