import uuid
from collections.abc import Callable, Iterator
from pathlib import Path

import psycopg
import pytest
from psycopg import sql
from pydantic import ValidationError

from app.config import get_settings
from app.migrations import apply_migrations, discover_migrations

ConnectionFactory = Callable[[], psycopg.Connection]


@pytest.fixture(autouse=True)
def document_storage_dir(tmp_path_factory: pytest.TempPathFactory, monkeypatch: pytest.MonkeyPatch) -> Path:
    """Every test gets its own empty document storage, so no test touches real uploaded files."""
    directory = tmp_path_factory.mktemp("documents")
    monkeypatch.setenv("DOCUMENT_STORAGE_DIR", str(directory))
    return directory


@pytest.fixture(scope="session")
def database_url() -> str:
    try:
        url = str(get_settings().database_url)
        with psycopg.connect(url, connect_timeout=3):
            pass
    except (ValidationError, psycopg.Error):
        pytest.skip("PostgreSQL is not reachable through DATABASE_URL")
    return url


@pytest.fixture
def connect(database_url: str) -> Iterator[ConnectionFactory]:
    schema = f"test_{uuid.uuid4().hex[:12]}"
    with psycopg.connect(database_url, autocommit=True) as admin:
        admin.execute(sql.SQL("CREATE SCHEMA {}").format(sql.Identifier(schema)))

    def factory() -> psycopg.Connection:
        return psycopg.connect(database_url, autocommit=True, options=f"-c search_path={schema}")

    try:
        yield factory
    finally:
        with psycopg.connect(database_url, autocommit=True) as admin:
            admin.execute(sql.SQL("DROP SCHEMA {} CASCADE").format(sql.Identifier(schema)))


@pytest.fixture
def db(connect: ConnectionFactory) -> Iterator[psycopg.Connection]:
    with connect() as connection:
        apply_migrations(connection, discover_migrations())
        yield connection


def _review_admin(db: psycopg.Connection) -> int:
    row = db.execute("SELECT admin_id FROM administrators ORDER BY admin_id LIMIT 1").fetchone()
    if row is not None:
        return row[0]
    user_id = db.execute(
        "INSERT INTO users (firebase_uid, full_name, email, role) "
        "VALUES ('fixture-admin', 'Fixture Admin', 'fixture.admin@example.com', 'administrator') RETURNING user_id"
    ).fetchone()[0]
    return db.execute("INSERT INTO administrators (user_id) VALUES (%s) RETURNING admin_id", (user_id,)).fetchone()[0]


def approved_document(
    db: psycopg.Connection, owner_id: int, document_type: str, boat_id: int | None = None, captain_id: int | None = None
) -> int:
    """An approved document version with a (fictional) stored file name, as an administrator approval leaves it."""
    return db.execute(
        """
        INSERT INTO documents (owner_id, boat_id, captain_id, document_type, storage_key, file_name, content_type,
                               size_bytes, validation_status, reviewed_by_admin_id, reviewed_at)
        VALUES (%s, %s, %s, %s, %s, 'scan.pdf', 'application/pdf', 100, 'approved', %s, now())
        RETURNING document_id
        """,
        (owner_id, boat_id, captain_id, document_type, uuid.uuid4().hex, _review_admin(db)),
    ).fetchone()[0]


def make_eligible(db: psycopg.Connection, owner_id: int, capacity: int = 500) -> tuple[int, int]:
    """Verifies the owner and gives them a verified boat and captain. Returns (boat_id, captain_id)."""
    admin_id = _review_admin(db)
    if db.execute(
        "SELECT 1 FROM documents WHERE owner_id = %s AND document_type = 'owner_id' AND validation_status = 'approved'"
        " AND listing_id IS NULL",
        (owner_id,),
    ).fetchone() is None:
        approved_document(db, owner_id, "owner_id")
    boat_id = db.execute(
        """
        INSERT INTO boats (owner_id, name, registration_number, capacity, review_status, reviewed_by_admin_id,
                           reviewed_at)
        VALUES (%s, 'Fixture Boat', %s, %s, 'approved', %s, now())
        RETURNING boat_id
        """,
        (owner_id, f"FIX-{uuid.uuid4().hex[:8].upper()}", capacity, admin_id),
    ).fetchone()[0]
    for document_type in ("boat_license", "boat_registration"):
        approved_document(db, owner_id, document_type, boat_id=boat_id)
    captain_id = db.execute(
        "INSERT INTO captains (owner_id, full_name) VALUES (%s, 'Fixture Captain') RETURNING captain_id", (owner_id,)
    ).fetchone()[0]
    approved_document(db, owner_id, "captain_license", captain_id=captain_id)
    return boat_id, captain_id


def make_bookable(db: psycopg.Connection, listing_id: int) -> None:
    """Attaches a verified boat and captain of the listing's owner, so a published listing can be booked."""
    owner_id = db.execute("SELECT owner_id FROM trip_listings WHERE listing_id = %s", (listing_id,)).fetchone()[0]
    boat_id, captain_id = make_eligible(db, owner_id)
    db.execute(
        "UPDATE trip_listings SET boat_id = %s, captain_id = %s WHERE listing_id = %s",
        (boat_id, captain_id, listing_id),
    )
