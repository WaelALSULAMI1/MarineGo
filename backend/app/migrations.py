import argparse
import hashlib
import re
import sys
from collections.abc import Sequence
from dataclasses import dataclass
from pathlib import Path

import psycopg
from pydantic import ValidationError

from app.config import get_settings

DATABASE_DIR = Path(__file__).resolve().parents[2] / "database"
MIGRATIONS_DIR = DATABASE_DIR / "migrations"
DEMO_SEED_FILE = DATABASE_DIR / "seeds" / "demo_seed.sql"
SHOWCASE_SEED_FILE = DATABASE_DIR / "seeds" / "showcase_trips.sql"
SEED_FILES = (DEMO_SEED_FILE, SHOWCASE_SEED_FILE)

MIGRATION_FILE_PATTERN = re.compile(r"^(\d{4})_([a-z0-9_]+)\.sql$")
MIGRATION_LOCK_KEY = 499_002

CREATE_HISTORY_TABLE = """
CREATE TABLE IF NOT EXISTS schema_migrations (
    version text PRIMARY KEY,
    name text NOT NULL,
    checksum text NOT NULL,
    applied_at timestamptz NOT NULL DEFAULT now()
)
"""


class MigrationError(Exception):
    pass


@dataclass(frozen=True)
class Migration:
    version: str
    name: str
    sql: str

    @property
    def checksum(self) -> str:
        return hashlib.sha256(self.sql.encode("utf-8")).hexdigest()


def read_sql(path: Path) -> str:
    # Normalising line endings keeps checksums stable across Git autocrlf settings.
    return path.read_text(encoding="utf-8").replace("\r\n", "\n")


def discover_migrations(directory: Path = MIGRATIONS_DIR) -> list[Migration]:
    migrations: dict[str, Migration] = {}
    for path in sorted(directory.glob("*.sql")):
        match = MIGRATION_FILE_PATTERN.match(path.name)
        if match is None:
            raise MigrationError(f"Invalid migration file name: {path.name}")
        version, name = match.groups()
        if version in migrations:
            raise MigrationError(f"Duplicate migration version: {version}")
        migrations[version] = Migration(version, name, read_sql(path))
    return [migrations[version] for version in sorted(migrations)]


def _applied_checksums(connection: psycopg.Connection) -> dict[str, str]:
    rows = connection.execute("SELECT version, checksum FROM schema_migrations").fetchall()
    return {version: checksum for version, checksum in rows}


def _ensure_unchanged(migrations: Sequence[Migration], applied: dict[str, str]) -> None:
    for migration in migrations:
        checksum = applied.get(migration.version)
        if checksum is not None and checksum != migration.checksum:
            raise MigrationError(
                f"Migration {migration.version}_{migration.name} was modified after it was applied; "
                "add a new migration instead"
            )


def pending_migrations(connection: psycopg.Connection, migrations: Sequence[Migration]) -> list[Migration]:
    history_exists = connection.execute("SELECT to_regclass('schema_migrations') IS NOT NULL").fetchone()
    applied = _applied_checksums(connection) if history_exists and history_exists[0] else {}
    _ensure_unchanged(migrations, applied)
    return [migration for migration in migrations if migration.version not in applied]


def apply_migrations(connection: psycopg.Connection, migrations: Sequence[Migration]) -> list[Migration]:
    with connection.transaction():
        connection.execute("SELECT pg_advisory_xact_lock(%s)", (MIGRATION_LOCK_KEY,))
        connection.execute(CREATE_HISTORY_TABLE)
        pending = pending_migrations(connection, migrations)
        for migration in pending:
            connection.execute(migration.sql)
            connection.execute(
                "INSERT INTO schema_migrations (version, name, checksum) VALUES (%s, %s, %s)",
                (migration.version, migration.name, migration.checksum),
            )
    return pending


def load_seed(connection: psycopg.Connection, path: Path = DEMO_SEED_FILE) -> None:
    with connection.transaction():
        connection.execute(read_sql(path))


def _connect() -> psycopg.Connection:
    settings = get_settings()
    return psycopg.connect(
        str(settings.database_url),
        autocommit=True,
        connect_timeout=settings.database_connect_timeout,
    )


def _describe(migrations: Sequence[Migration]) -> str:
    return ", ".join(f"{migration.version}_{migration.name}" for migration in migrations) or "none"


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="python -m app.migrations",
        description="Apply MarineGo database migrations and demo seed data.",
    )
    parser.add_argument(
        "command",
        choices=("upgrade", "status", "seed"),
        help="upgrade: apply pending migrations; status: list pending migrations; "
        "seed: load development demo and showcase data",
    )
    args = parser.parse_args(argv)

    try:
        if args.command == "seed" and get_settings().app_env != "development":
            raise MigrationError("Seed data is for development only; set APP_ENV=development")
        migrations = discover_migrations()
        with _connect() as connection:
            if args.command == "upgrade":
                print(f"Applied migrations: {_describe(apply_migrations(connection, migrations))}")
            elif args.command == "status":
                print(f"Pending migrations: {_describe(pending_migrations(connection, migrations))}")
            else:
                if pending_migrations(connection, migrations):
                    raise MigrationError("Pending migrations found; run 'upgrade' before seeding")
                for seed_file in SEED_FILES:
                    load_seed(connection, seed_file)
                print("Demo and showcase seed data are loaded.")
    except (MigrationError, ValidationError, psycopg.Error) as error:
        print(f"Error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
