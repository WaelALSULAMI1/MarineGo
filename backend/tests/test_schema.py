import threading
import uuid
from datetime import UTC, date, datetime
from typing import Any

import psycopg
import pytest
from psycopg.errors import CheckViolation, ForeignKeyViolation, UniqueViolation

from tests.conftest import ConnectionFactory

DEPARTURE = datetime(2030, 1, 1, 8, tzinfo=UTC)


def scalar(connection: psycopg.Connection, query: str, params: tuple[Any, ...] = ()) -> Any:
    row = connection.execute(query, params).fetchone()
    assert row is not None
    return row[0]


def insert_user(connection: psycopg.Connection, role: str = "customer") -> int:
    token = uuid.uuid4().hex
    return scalar(
        connection,
        "INSERT INTO users (firebase_uid, full_name, email, role) VALUES (%s, 'Test User', %s, %s) RETURNING user_id",
        (f"test-{token}", f"{token}@example.com", role),
    )


def insert_admin(connection: psycopg.Connection) -> int:
    user_id = insert_user(connection, "administrator")
    return scalar(connection, "INSERT INTO administrators (user_id) VALUES (%s) RETURNING admin_id", (user_id,))


def insert_listing(connection: psycopg.Connection, capacity: int = 10, status: str = "approved") -> int:
    owner_user_id = insert_user(connection, "boat_owner")
    owner_id = scalar(
        connection,
        "INSERT INTO boat_owners (user_id, business_name) VALUES (%s, 'Test Boats') RETURNING owner_id",
        (owner_user_id,),
    )
    return scalar(
        connection,
        """
        INSERT INTO trip_listings (owner_id, title, trip_type, price, capacity, marina_location, status)
        VALUES (%s, 'Test Trip', 'fishing', 100, %s, 'Test Marina', %s)
        RETURNING listing_id
        """,
        (owner_id, capacity, status),
    )


def insert_booking(
    connection: psycopg.Connection,
    listing_id: int,
    user_id: int,
    seats: int,
    booking_type: str = "shared",
    status: str = "confirmed",
) -> int:
    return scalar(
        connection,
        """
        INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count, status)
        VALUES (%s, %s, %s, %s, %s, %s)
        RETURNING booking_id
        """,
        (user_id, listing_id, booking_type, DEPARTURE, seats, status),
    )


def insert_passenger(connection: psycopg.Connection, booking_id: int, user_id: int, national_id: str) -> None:
    connection.execute(
        """
        INSERT INTO passenger_info (booking_id, submitted_by_user_id, full_name, national_id, date_of_birth)
        VALUES (%s, %s, 'Test Passenger', %s, %s)
        """,
        (booking_id, user_id, national_id, date(1995, 1, 1)),
    )


def insert_review(connection: psycopg.Connection, booking_id: int, user_id: int) -> None:
    connection.execute(
        "INSERT INTO rating_reviews (booking_id, user_id, rating) VALUES (%s, %s, 5)",
        (booking_id, user_id),
    )


def test_all_erd_entities_exist(db: psycopg.Connection) -> None:
    tables = {
        row[0]
        for row in db.execute(
            "SELECT table_name FROM information_schema.tables WHERE table_schema = current_schema()"
        ).fetchall()
    }

    assert tables == {
        "users", "boat_owners", "administrators", "trip_listings", "bookings", "passenger_info",
        "documents", "weather_recommendations", "payment_protections", "rating_reviews",
        "notifications", "review_events", "weather_forecasts", "weather_zones", "marinas", "listing_marinas",
        "schema_migrations",
    }


def test_relationships_match_erd(db: psycopg.Connection) -> None:
    foreign_keys = set(
        db.execute(
            """
            SELECT conrelid::regclass::text, confrelid::regclass::text
            FROM pg_constraint
            WHERE contype = 'f' AND connamespace = current_schema()::regnamespace
            """
        ).fetchall()
    )

    assert foreign_keys == {
        ("boat_owners", "users"),
        ("administrators", "users"),
        ("trip_listings", "boat_owners"),
        ("trip_listings", "marinas"),
        ("marinas", "weather_zones"),
        ("bookings", "users"),
        ("bookings", "trip_listings"),
        ("passenger_info", "bookings"),
        ("passenger_info", "users"),
        ("documents", "trip_listings"),
        ("documents", "administrators"),
        ("trip_listings", "administrators"),
        ("review_events", "trip_listings"),
        ("review_events", "administrators"),
        ("weather_recommendations", "bookings"),
        ("payment_protections", "bookings"),
        ("rating_reviews", "bookings"),
        ("rating_reviews", "users"),
        ("notifications", "users"),
    }


def test_foreign_key_columns_are_indexed(db: psycopg.Connection) -> None:
    unindexed = db.execute(
        """
        SELECT c.conrelid::regclass::text, c.conname
        FROM pg_constraint AS c
        WHERE c.contype = 'f'
          AND c.connamespace = current_schema()::regnamespace
          AND NOT EXISTS (
              SELECT 1
              FROM pg_index AS i
              WHERE i.indrelid = c.conrelid
                AND (string_to_array(i.indkey::text, ' ')::int2[])[1] = c.conkey[1]
          )
        """
    ).fetchall()

    assert unindexed == []


@pytest.mark.parametrize(
    "statement",
    [
        "INSERT INTO users (firebase_uid, full_name, email, role) VALUES ('x1', 'A', 'not-an-email', 'customer')",
        "INSERT INTO users (firebase_uid, full_name, email, role) VALUES ('x2', 'A', 'a@example.com', 'captain')",
        "INSERT INTO users (firebase_uid, full_name, email, role, phone_number) "
        "VALUES ('x3', 'A', 'b@example.com', 'customer', '0500000000')",
    ],
)
def test_user_values_are_validated(db: psycopg.Connection, statement: str) -> None:
    with pytest.raises(CheckViolation):
        db.execute(statement)


def test_email_is_unique_case_insensitively(db: psycopg.Connection) -> None:
    db.execute("INSERT INTO users (firebase_uid, full_name, email, role) VALUES ('u1', 'A', 'Sam@Example.com', 'customer')")

    with pytest.raises(UniqueViolation):
        db.execute("INSERT INTO users (firebase_uid, full_name, email, role) VALUES ('u2', 'B', 'sam@example.com', 'customer')")


def test_role_tables_require_matching_user_role(db: psycopg.Connection) -> None:
    customer_id = insert_user(db, "customer")

    with pytest.raises(ForeignKeyViolation):
        db.execute("INSERT INTO boat_owners (user_id, business_name) VALUES (%s, 'Boats')", (customer_id,))
    with pytest.raises(ForeignKeyViolation):
        db.execute("INSERT INTO administrators (user_id) VALUES (%s)", (customer_id,))


@pytest.mark.parametrize(("column", "value"), [("price", -1), ("capacity", 0), ("trip_type", "'kayaking'")])
def test_listing_values_are_validated(db: psycopg.Connection, column: str, value: object) -> None:
    listing_id = insert_listing(db)

    with pytest.raises(CheckViolation):
        db.execute(f"UPDATE trip_listings SET {column} = {value} WHERE listing_id = %s", (listing_id,))


def test_shared_bookings_cannot_exceed_capacity(db: psycopg.Connection) -> None:
    listing_id = insert_listing(db, capacity=10)
    customer_id = insert_user(db)
    insert_booking(db, listing_id, customer_id, seats=6)

    with pytest.raises(CheckViolation, match="exceeds capacity"):
        insert_booking(db, listing_id, customer_id, seats=5)
    insert_booking(db, listing_id, customer_id, seats=4)


def test_cancelled_bookings_release_seats(db: psycopg.Connection) -> None:
    listing_id = insert_listing(db, capacity=4)
    customer_id = insert_user(db)
    booking_id = insert_booking(db, listing_id, customer_id, seats=4)
    db.execute("UPDATE bookings SET status = 'cancelled' WHERE booking_id = %s", (booking_id,))

    insert_booking(db, listing_id, customer_id, seats=4)
    with pytest.raises(CheckViolation):
        db.execute("UPDATE bookings SET status = 'confirmed' WHERE booking_id = %s", (booking_id,))


def test_full_charter_is_exclusive(db: psycopg.Connection) -> None:
    customer_id = insert_user(db)
    shared_listing = insert_listing(db)
    insert_booking(db, shared_listing, customer_id, seats=1)
    with pytest.raises(CheckViolation, match="not available"):
        insert_booking(db, shared_listing, customer_id, seats=2, booking_type="full_charter")

    charter_listing = insert_listing(db)
    insert_booking(db, charter_listing, customer_id, seats=2, booking_type="full_charter")
    with pytest.raises(CheckViolation, match="not available"):
        insert_booking(db, charter_listing, customer_id, seats=1)


@pytest.mark.parametrize("status", ["draft", "pending_review", "rejected", "archived"])
def test_only_approved_listings_accept_bookings(db: psycopg.Connection, status: str) -> None:
    listing_id = insert_listing(db, status=status)

    with pytest.raises(CheckViolation, match="not approved"):
        insert_booking(db, listing_id, insert_user(db), seats=1)


def test_concurrent_bookings_cannot_oversell(db: psycopg.Connection, connect: ConnectionFactory) -> None:
    listing_id = insert_listing(db, capacity=10)
    customer_id = insert_user(db)
    outcome: dict[str, Exception] = {}

    with connect() as first, connect() as second:
        second.execute("SET lock_timeout = '10s'")

        def book_from_second_session() -> None:
            try:
                with second.transaction():
                    insert_booking(second, listing_id, customer_id, seats=6)
            except psycopg.Error as error:
                outcome["error"] = error

        with first.transaction():
            insert_booking(first, listing_id, customer_id, seats=6)
            competitor = threading.Thread(target=book_from_second_session)
            competitor.start()
            competitor.join(timeout=1)
            assert competitor.is_alive(), "second booking should wait for the first transaction"
        competitor.join(timeout=10)

    assert isinstance(outcome.get("error"), CheckViolation)
    assert scalar(db, "SELECT sum(seat_count) FROM bookings WHERE listing_id = %s", (listing_id,)) == 6


def test_passenger_details_are_limited_to_booked_seats(db: psycopg.Connection) -> None:
    customer_id = insert_user(db)
    booking_id = insert_booking(db, insert_listing(db), customer_id, seats=2)
    insert_passenger(db, booking_id, customer_id, "TEST00001")

    with pytest.raises(UniqueViolation):
        insert_passenger(db, booking_id, customer_id, "TEST00001")
    insert_passenger(db, booking_id, customer_id, "TEST00002")
    with pytest.raises(CheckViolation, match="all 2 seats"):
        insert_passenger(db, booking_id, customer_id, "TEST00003")


def test_reviews_require_completed_participation(db: psycopg.Connection) -> None:
    booker_id = insert_user(db)
    passenger_user_id = insert_user(db)
    outsider_id = insert_user(db)
    booking_id = insert_booking(db, insert_listing(db), booker_id, seats=2)
    insert_passenger(db, booking_id, passenger_user_id, "TEST00010")

    with pytest.raises(CheckViolation, match="completed booking"):
        insert_review(db, booking_id, booker_id)

    db.execute("UPDATE bookings SET status = 'completed' WHERE booking_id = %s", (booking_id,))
    insert_review(db, booking_id, booker_id)
    insert_review(db, booking_id, passenger_user_id)
    with pytest.raises(CheckViolation):
        insert_review(db, booking_id, outsider_id)
    with pytest.raises(UniqueViolation):
        insert_review(db, booking_id, booker_id)


def test_rating_must_be_between_one_and_five(db: psycopg.Connection) -> None:
    customer_id = insert_user(db)
    booking_id = insert_booking(db, insert_listing(db), customer_id, seats=1, status="completed")

    with pytest.raises(CheckViolation):
        db.execute(
            "INSERT INTO rating_reviews (booking_id, user_id, rating) VALUES (%s, %s, 6)", (booking_id, customer_id)
        )


def test_document_decisions_record_the_reviewer(db: psycopg.Connection) -> None:
    listing_id = insert_listing(db)
    document_id = scalar(
        db,
        "INSERT INTO documents (listing_id, document_type) VALUES (%s, 'boat_license') RETURNING document_id",
        (listing_id,),
    )

    with pytest.raises(CheckViolation):
        db.execute("UPDATE documents SET validation_status = 'approved' WHERE document_id = %s", (document_id,))
    db.execute(
        """
        UPDATE documents
        SET validation_status = 'approved', reviewed_by_admin_id = %s, reviewed_at = now()
        WHERE document_id = %s
        """,
        (insert_admin(db), document_id),
    )


def test_mock_payment_release_requires_held_funds(db: psycopg.Connection) -> None:
    booking_id = insert_booking(db, insert_listing(db), insert_user(db), seats=1)

    with pytest.raises(CheckViolation):
        db.execute(
            "INSERT INTO payment_protections (booking_id, amount, release_status) VALUES (%s, 100, 'released')",
            (booking_id,),
        )
    db.execute("INSERT INTO payment_protections (booking_id, amount) VALUES (%s, 100)", (booking_id,))
    with pytest.raises(UniqueViolation):
        db.execute("INSERT INTO payment_protections (booking_id, amount) VALUES (%s, 100)", (booking_id,))


def test_bookings_with_history_cannot_be_deleted_via_listing(db: psycopg.Connection) -> None:
    listing_id = insert_listing(db)
    insert_booking(db, listing_id, insert_user(db), seats=1)

    with pytest.raises(ForeignKeyViolation):
        db.execute("DELETE FROM trip_listings WHERE listing_id = %s", (listing_id,))
