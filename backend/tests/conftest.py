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
