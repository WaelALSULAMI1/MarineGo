from pathlib import Path

import psycopg
import pytest

from app.migrations import (
    Migration,
    MigrationError,
    apply_migrations,
    discover_migrations,
    load_seed,
    pending_migrations,
)
from tests.conftest import ConnectionFactory

# Seeds follow the latest schema; older migrations are tested with the seeds as they were before the registry.
FIXTURES = Path(__file__).parent / "fixtures"
OLD_DEMO_SEED = FIXTURES / "demo_seed_before_0009.sql"
OLD_SHOWCASE_SEED = FIXTURES / "showcase_trips_before_0009.sql"


def write(directory: Path, name: str, content: str = "SELECT 1;") -> None:
    (directory / name).write_bytes(content.encode("utf-8"))


def test_discover_orders_by_version(tmp_path: Path) -> None:
    write(tmp_path, "0002_second.sql")
    write(tmp_path, "0001_first.sql")

    assert [m.version for m in discover_migrations(tmp_path)] == ["0001", "0002"]


@pytest.mark.parametrize("names", [["0001_first.sql", "0001_again.sql"], ["1_bad_name.sql"]])
def test_discover_rejects_invalid_sets(tmp_path: Path, names: list[str]) -> None:
    for name in names:
        write(tmp_path, name)

    with pytest.raises(MigrationError):
        discover_migrations(tmp_path)


def test_checksum_ignores_line_endings(tmp_path: Path) -> None:
    write(tmp_path, "0001_crlf.sql", "SELECT 1;\r\nSELECT 2;\r\n")

    assert discover_migrations(tmp_path)[0] == Migration("0001", "crlf", "SELECT 1;\nSELECT 2;\n")


def test_upgrade_applies_once(connect: ConnectionFactory) -> None:
    migrations = discover_migrations()
    with connect() as connection:
        assert pending_migrations(connection, migrations) == migrations

        assert apply_migrations(connection, migrations) == migrations
        assert apply_migrations(connection, migrations) == []
        assert pending_migrations(connection, migrations) == []


def test_modified_applied_migration_is_rejected(db: psycopg.Connection) -> None:
    original = discover_migrations()[0]
    tampered = Migration(original.version, original.name, original.sql + "\n-- edited")

    with pytest.raises(MigrationError, match="modified"):
        apply_migrations(db, [tampered])


def test_failed_migration_rolls_back(connect: ConnectionFactory) -> None:
    broken = [Migration("0001", "ok", "CREATE TABLE kept (id int);"), Migration("0002", "bad", "SELEC 1;")]
    with connect() as connection:
        with pytest.raises(psycopg.errors.SyntaxError):
            apply_migrations(connection, broken)

        assert connection.execute("SELECT to_regclass('kept')").fetchone() == (None,)
        assert connection.execute("SELECT to_regclass('schema_migrations')").fetchone() == (None,)


def test_demo_seed_is_idempotent_and_fictional(db: psycopg.Connection) -> None:
    tables = ["users", "trip_listings", "bookings", "passenger_info", "boats", "captains", "rating_reviews"]
    count_query = " UNION ALL ".join(f"SELECT count(*) FROM {table}" for table in tables)

    load_seed(db)
    first_counts = [row[0] for row in db.execute(count_query).fetchall()]
    load_seed(db)
    second_counts = [row[0] for row in db.execute(count_query).fetchall()]

    assert first_counts == second_counts
    assert all(count > 0 for count in first_counts)
    assert db.execute("SELECT bool_and(email LIKE '%@example.com') FROM users").fetchone() == (True,)
    assert db.execute("SELECT bool_and(national_id LIKE 'DEMO%') FROM passenger_info").fetchone() == (True,)


def test_admin_review_migration_keeps_existing_data(connect: ConnectionFactory) -> None:
    migrations = discover_migrations()
    with connect() as connection:
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0005"])
        load_seed(connection, OLD_DEMO_SEED)

        up_to_0005 = [migration for migration in migrations if migration.version <= "0005"]
        assert [m.version for m in apply_migrations(connection, up_to_0005)] == ["0005"]

        listings = connection.execute(
            """
            SELECT status, submitted_at = updated_at, version, review_decision
            FROM trip_listings ORDER BY listing_id
            """
        ).fetchall()
        assert listings == [
            ("approved", None, 1, None),
            ("approved", None, 1, None),
            ("pending_review", True, 1, None),
        ]
        assert connection.execute("SELECT count(*), min(version), max(version) FROM documents").fetchone() == (3, 1, 1)


def test_customer_bookings_migration_keeps_existing_bookings(connect: ConnectionFactory) -> None:
    migrations = discover_migrations()
    with connect() as connection:
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0006"])
        load_seed(connection, OLD_DEMO_SEED)
        before = connection.execute(
            "SELECT booking_id, status, seat_count, departure_at FROM bookings ORDER BY booking_id"
        ).fetchall()

        up_to_0006 = [migration for migration in migrations if migration.version <= "0006"]
        assert [m.version for m in apply_migrations(connection, up_to_0006)] == ["0006"]

        after = connection.execute(
            "SELECT booking_id, status, seat_count, departure_at FROM bookings ORDER BY booking_id"
        ).fetchall()
        assert after == before
        # Older bookings have no stored price, request ID or cancellation time.
        assert connection.execute(
            "SELECT bool_and(total_price IS NULL AND request_id IS NULL AND cancelled_at IS NULL) FROM bookings"
        ).fetchone() == (True,)


def test_passenger_details_migration_keeps_existing_passengers(connect: ConnectionFactory) -> None:
    migrations = discover_migrations()
    columns = "passenger_id, booking_id, submitted_by_user_id, full_name, national_id, date_of_birth, submitted_at"
    with connect() as connection:
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0007"])
        load_seed(connection, OLD_DEMO_SEED)
        before = connection.execute(f"SELECT {columns} FROM passenger_info ORDER BY passenger_id").fetchall()
        bookings_before = connection.execute("SELECT * FROM bookings ORDER BY booking_id").fetchall()

        up_to_0007 = [migration for migration in migrations if migration.version <= "0007"]
        assert [m.version for m in apply_migrations(connection, up_to_0007)] == ["0007"]

        assert connection.execute(f"SELECT {columns} FROM passenger_info ORDER BY passenger_id").fetchall() == before
        assert connection.execute(
            "SELECT bool_and(updated_at = submitted_at) FROM passenger_info"
        ).fetchone() == (True,)
        # Bookings keep every value; the new version column starts at 0.
        after = connection.execute("SELECT * FROM bookings ORDER BY booking_id").fetchall()
        assert [row[:-1] for row in after] == bookings_before
        assert {row[-1] for row in after} == {0}


def test_marina_registry_migration_links_existing_listings(connect: ConnectionFactory) -> None:
    migrations = discover_migrations()
    with connect() as connection:
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0009"])
        load_seed(connection, OLD_DEMO_SEED)
        load_seed(connection, OLD_SHOWCASE_SEED)
        owner_id = connection.execute("SELECT min(owner_id) FROM boat_owners").fetchone()[0]
        typed = connection.execute(
            """
            INSERT INTO trip_listings (owner_id, title, trip_type, price, capacity, marina_location, marina_location_en,
                                       marina_maps_url)
            VALUES (%(owner)s, 'Owner trip', 'fishing', 100, 4, 'Red Sea Marina', NULL,
                    'https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8'),
                   (%(owner)s, 'Unregistered trip', 'fishing', 100, 4, 'مرسى خاص', 'Private Marina',
                    'https://maps.app.goo.gl/XuKKT6KV2PGX5ux56?g_st=iw')
            RETURNING listing_id
            """,
            {"owner": owner_id},
        ).fetchall()
        bookings_before = connection.execute("SELECT * FROM bookings ORDER BY booking_id").fetchall()

        up_to_0009 = [migration for migration in migrations if migration.version <= "0009"]
        assert [m.version for m in apply_migrations(connection, up_to_0009)] == ["0009"]

        linked = connection.execute(
            """
            SELECT coalesce(l.title_en, l.title), m.name_en FROM trip_listings l JOIN marinas m USING (marina_id)
            WHERE l.marina_location IS NULL AND l.marina_location_en IS NULL AND l.marina_maps_url IS NULL
            """
        ).fetchall()
        assert len(linked) == 10
        assert ("Owner trip", "Red Sea Marina, North Obhur, Jeddah") in linked
        assert ("Coastal Fishing Trip", "Jeddah Municipality Marina, Obhur, Jeddah") in linked
        assert ("Coral Reef Diving Trip", "Jeddah Yacht Club & Marina, Obhur, Jeddah") in linked
        assert ("Sunset Leisure Cruise", "Samaco Marina, Obhur, Jeddah") in linked
        unmatched = connection.execute(
            "SELECT marina_id, marina_name, marina_name_en, marina_maps_url FROM listing_marinas WHERE listing_id = %s",
            (typed[1][0],),
        ).fetchone()
        assert unmatched == (None, "مرسى خاص", "Private Marina", "https://maps.app.goo.gl/XuKKT6KV2PGX5ux56?g_st=iw")
        assert connection.execute("SELECT * FROM bookings ORDER BY booking_id").fetchall() == bookings_before


def test_owner_verification_migration_keeps_history_and_maps_only_certain_records(connect: ConnectionFactory) -> None:
    migrations = discover_migrations()
    with connect() as connection:
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0009"])
        load_seed(connection, OLD_DEMO_SEED)
        load_seed(connection, OLD_SHOWCASE_SEED)
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0010"])
        admin_id = connection.execute("SELECT min(admin_id) FROM administrators").fetchone()[0]
        sunset, fishing, diving = (
            row[0] for row in connection.execute(
                "SELECT listing_id FROM trip_listings WHERE NOT is_showcase ORDER BY listing_id"
            ).fetchall()
        )
        # An approved listing whose owner identity was approved per listing, and a rejected one.
        connection.execute(
            """
            INSERT INTO documents (listing_id, document_type, storage_key, file_name, content_type, size_bytes,
                                   validation_status, reviewed_by_admin_id, reviewed_at)
            VALUES (%(sunset)s, 'owner_id', %(key1)s, 'id.pdf', 'application/pdf', 10, 'approved', %(admin)s, now()),
                   (%(sunset)s, 'boat_registration', %(key2)s, 'reg.pdf', 'application/pdf', 10, 'pending_review',
                    NULL, NULL)
            """,
            {"sunset": sunset, "key1": "a" * 32, "key2": "b" * 32, "admin": admin_id},
        )
        connection.execute(
            """
            UPDATE trip_listings SET status = 'rejected', review_decision = 'rejected', review_note = 'Wrong photos',
                reviewed_by_admin_id = %s, reviewed_at = now()
            WHERE listing_id = %s
            """,
            (admin_id, diving),
        )
        before = {
            table: connection.execute(f"SELECT * FROM {table} ORDER BY 1").fetchall()
            for table in ("bookings", "passenger_info", "payment_protections", "rating_reviews")
        }

        up_to_0010 = [migration for migration in migrations if migration.version <= "0010"]
        assert [m.version for m in apply_migrations(connection, up_to_0010)] == ["0010"]

        statuses = connection.execute(
            "SELECT listing_id, status, published_at IS NOT NULL FROM trip_listings WHERE NOT is_showcase "
            "ORDER BY listing_id"
        ).fetchall()
        assert statuses == [(sunset, "published", True), (fishing, "published", True), (diving, "draft", False)]
        assert connection.execute(
            "SELECT count(*) FROM trip_listings WHERE is_showcase AND status = 'published'"
        ).fetchone() == (6,)
        documents = connection.execute(
            "SELECT document_type, listing_id, validation_status, reviewed_by_admin_id IS NOT NULL FROM documents "
            "WHERE storage_key IS NOT NULL ORDER BY document_type"
        ).fetchall()
        # The identity document moves to the owner with its approval; the boat document stays with its listing.
        assert documents == [
            ("boat_registration", sunset, "pending_review", False), ("owner_id", None, "approved", True),
        ]
        assert connection.execute("SELECT count(*) FROM boats").fetchone() == (0,)
        assert connection.execute("SELECT count(*) FROM captains").fetchone() == (0,)
        assert connection.execute(
            "SELECT listing_id, decision, note FROM review_events WHERE document_type IS NULL"
        ).fetchall() == [(diving, "rejected", "Wrong photos")]
        for table, rows in before.items():
            assert connection.execute(f"SELECT * FROM {table} ORDER BY 1").fetchall() == rows


def test_single_text_migration_archives_english_texts_without_merging(connect: ConnectionFactory) -> None:
    migrations = discover_migrations()
    with connect() as connection:
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0009"])
        load_seed(connection, OLD_DEMO_SEED)
        load_seed(connection, OLD_SHOWCASE_SEED)
        apply_migrations(connection, [migration for migration in migrations if migration.version < "0011"])
        before = connection.execute(
            "SELECT listing_id, title, description, title_en, description_en FROM trip_listings ORDER BY 1"
        ).fetchall()

        up_to_0011 = [migration for migration in migrations if migration.version <= "0011"]
        assert [m.version for m in apply_migrations(connection, up_to_0011)] == ["0011"]

        after = connection.execute("SELECT listing_id, title, description, amenities FROM trip_listings ORDER BY 1")
        assert after.fetchall() == [(row[0], row[1], row[2], []) for row in before]
        archived = connection.execute(
            "SELECT listing_id, title_en, description_en FROM listing_text_archive ORDER BY 1"
        ).fetchall()
        assert archived == [(row[0], row[3], row[4]) for row in before if row[3] or row[4]]
        assert len(archived) == 6
        with pytest.raises(psycopg.errors.CheckViolation):
            connection.execute("UPDATE trip_listings SET amenities = ARRAY['jet_ski']")
