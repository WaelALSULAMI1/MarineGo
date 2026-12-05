"""The marina registry: the departure marinas owners can choose (table `marinas`, migration 0009)."""

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel


class Marina(BaseModel):
    id: int
    name: str
    name_en: str
    maps_url: str


class UnknownMarina(ValueError):
    """The chosen marina is not registered or no longer active."""


def active_marinas(connection: psycopg.Connection) -> list[Marina]:
    with connection.cursor(row_factory=class_row(Marina)) as cursor:
        return cursor.execute(
            "SELECT marina_id AS id, name, name_en, maps_url FROM marinas WHERE is_active ORDER BY name_en"
        ).fetchall()


def ensure_selectable(connection: psycopg.Connection, marina_id: int) -> None:
    row = connection.execute("SELECT 1 FROM marinas WHERE marina_id = %s AND is_active", (marina_id,)).fetchone()
    if row is None:
        raise UnknownMarina("Choose one of the registered marinas")
