"""An owner's registered boats and captains, reused by all of their trips.

A new boat waits for an administrator. Changing its name, registration number or capacity starts a new review,
because those are what the administrator checked against its documents; other details do not.
"""

import re
from datetime import datetime
from typing import Any, Literal

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app import bookings, eligibility
from app.eligibility import BoatStatus, CaptainStatus, DocumentState
from app.users import clean_name, clean_text

REGISTRATION_PATTERN = re.compile(r"^[A-Z0-9][A-Z0-9 /-]{1,48}[A-Z0-9]$")
SENSITIVE = ("name", "registration_number", "capacity")


class UnknownBoat(LookupError):
    """The boat does not belong to the owner or is archived."""


class UnknownCaptain(LookupError):
    """The captain does not belong to the owner or is archived."""


class InUse(Exception):
    """The boat or captain is used by a published listing or by upcoming bookings."""


class BookedCapacity(Exception):
    """409: upcoming bookings of a trip that uses the boat hold more seats than the new capacity."""


class BoatInput(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str
    registration_number: str = Field(description="As printed on the registration document.")
    capacity: int = Field(ge=1, le=500, strict=True, description="Most passengers the boat may carry.")
    details: str | None = Field(default=None, description="Type, length, facilities and safety equipment.")

    @field_validator("name")
    @classmethod
    def valid_name(cls, value: str) -> str:
        return clean_text(value, 2, 100)

    @field_validator("registration_number")
    @classmethod
    def valid_registration_number(cls, value: str) -> str:
        number = " ".join(value.split()).upper()
        if not REGISTRATION_PATTERN.fullmatch(number):
            raise ValueError("use 3 to 50 letters, digits, spaces, '-' or '/'")
        return number

    @field_validator("details", mode="before")
    @classmethod
    def valid_details(cls, value: Any) -> Any:
        if isinstance(value, str):
            return clean_text(value, 3, 500, multiline=True) if value.strip() else None
        return value


class Boat(BaseModel):
    id: int
    name: str
    registration_number: str
    capacity: int
    details: str | None
    status: BoatStatus
    review_status: str
    review_note: str | None
    suspension_note: str | None
    license_state: DocumentState
    registration_state: DocumentState
    version: int
    created_at: datetime
    updated_at: datetime


class CaptainInput(BaseModel):
    model_config = ConfigDict(extra="forbid")

    is_owner: bool = Field(default=False, description="The owner is the captain; the name comes from the account.")
    full_name: str | None = None

    @field_validator("full_name")
    @classmethod
    def valid_full_name(cls, value: str | None) -> str | None:
        return None if value is None else clean_name(value)

    @model_validator(mode="after")
    def one_name_source(self) -> "CaptainInput":
        if self.is_owner == (self.full_name is not None):
            raise ValueError("give full_name, or set is_owner when the owner is the captain")
        return self


class Captain(BaseModel):
    id: int
    full_name: str
    is_owner: bool
    status: CaptainStatus
    created_at: datetime


BOAT_COLUMNS = f"""
    b.boat_id AS id, b.name, b.registration_number, b.capacity, b.details, {eligibility.BOAT_STATUS} AS status,
    b.review_status, b.review_note, b.suspension_note, {eligibility.BOAT_LICENSE_STATE} AS license_state,
    {eligibility.BOAT_REGISTRATION_STATE} AS registration_state, b.version, b.created_at, b.updated_at
"""
CAPTAIN_COLUMNS = (
    f"c.captain_id AS id, c.full_name, c.is_owner, {eligibility.CAPTAIN_STATUS} AS status, c.created_at"
)


def list_boats(connection: psycopg.Connection, owner_id: int) -> list[Boat]:
    with connection.cursor(row_factory=class_row(Boat)) as cursor:
        return cursor.execute(
            f"SELECT {BOAT_COLUMNS} FROM boats b WHERE b.owner_id = %s AND NOT b.is_archived ORDER BY b.boat_id",
            (owner_id,),
        ).fetchall()


def get_boat(connection: psycopg.Connection, owner_id: int, boat_id: int) -> Boat | None:
    with connection.cursor(row_factory=class_row(Boat)) as cursor:
        return cursor.execute(
            f"SELECT {BOAT_COLUMNS} FROM boats b WHERE b.boat_id = %s AND b.owner_id = %s AND NOT b.is_archived",
            (boat_id, owner_id),
        ).fetchone()


def create_boat(connection: psycopg.Connection, owner_id: int, data: BoatInput) -> Boat:
    boat_id = connection.execute(
        """
        INSERT INTO boats (owner_id, name, registration_number, capacity, details)
        VALUES (%(owner_id)s, %(name)s, %(registration_number)s, %(capacity)s, %(details)s)
        RETURNING boat_id
        """,
        {**data.model_dump(), "owner_id": owner_id},
    ).fetchone()[0]
    boat = get_boat(connection, owner_id, boat_id)
    assert boat is not None
    return boat


def update_boat(connection: psycopg.Connection, owner_id: int, boat_id: int, data: BoatInput) -> Boat | None:
    """Saves the changes; a change to a reviewed field sends the boat back to review. The capacity cannot drop below
    the seats held on an upcoming departure of a trip that uses the boat (BookedCapacity)."""
    changed = " OR ".join(f"{field} IS DISTINCT FROM %({field})s" for field in SENSITIVE)
    with connection.transaction():
        if not _lock_own(connection, "boats", "boat_id", owner_id, boat_id):
            return None
        booked = bookings.most_booked_seats(connection, "l.boat_id", boat_id)
        if booked is not None and data.capacity < booked:
            raise BookedCapacity
        row = connection.execute(
            f"""
            UPDATE boats
            SET name = %(name)s, registration_number = %(registration_number)s, capacity = %(capacity)s,
                details = %(details)s, updated_at = now(),
                review_status = CASE WHEN {changed} THEN 'pending_review' ELSE review_status END,
                review_note = CASE WHEN {changed} THEN NULL ELSE review_note END,
                reviewed_by_admin_id = CASE WHEN {changed} THEN NULL ELSE reviewed_by_admin_id END,
                reviewed_at = CASE WHEN {changed} THEN NULL ELSE reviewed_at END
            WHERE boat_id = %(boat_id)s AND owner_id = %(owner_id)s AND NOT is_archived
            RETURNING boat_id
            """,
            {**data.model_dump(), "owner_id": owner_id, "boat_id": boat_id},
        ).fetchone()
    return None if row is None else get_boat(connection, owner_id, boat_id)


def _lock_own(
    connection: psycopg.Connection,
    table: Literal["boats", "captains"],
    column: Literal["boat_id", "captain_id"],
    owner_id: int,
    item_id: int,
) -> bool:
    """Locks the owner's boat or captain, then the listings that use it, as administrator decisions do (the row
    first, then its listings). Bookings take the same listing locks, so none can start on those listings until the
    caller commits. False if the owner has no such boat or captain."""
    row = connection.execute(
        f"SELECT 1 FROM {table} WHERE {column} = %s AND owner_id = %s AND NOT is_archived FOR UPDATE",
        (item_id, owner_id),
    ).fetchone()
    if row is None:
        return False
    eligibility.lock_listings(connection, column, item_id)
    return True


def _archive(
    connection: psycopg.Connection,
    table: Literal["boats", "captains"],
    column: Literal["boat_id", "captain_id"],
    owner_id: int,
    item_id: int,
) -> bool:
    with connection.transaction():
        if not _lock_own(connection, table, column, owner_id, item_id):
            return False
        published = connection.execute(
            f"SELECT 1 FROM trip_listings WHERE {column} = %s AND status = 'published' LIMIT 1", (item_id,)
        ).fetchone()
        booked = bookings.most_booked_seats(connection, "l.boat_id" if column == "boat_id" else "l.captain_id", item_id)
        if published is not None or booked is not None:
            raise InUse
        connection.execute(f"UPDATE {table} SET is_archived = true WHERE {column} = %s", (item_id,))
    return True


def archive_boat(connection: psycopg.Connection, owner_id: int, boat_id: int) -> bool:
    """Hides the boat from new trips. Refused while a published trip or an upcoming booking uses it."""
    return _archive(connection, "boats", "boat_id", owner_id, boat_id)


def list_captains(connection: psycopg.Connection, owner_id: int) -> list[Captain]:
    with connection.cursor(row_factory=class_row(Captain)) as cursor:
        return cursor.execute(
            f"""
            SELECT {CAPTAIN_COLUMNS} FROM captains c
            WHERE c.owner_id = %s AND NOT c.is_archived ORDER BY c.captain_id
            """,
            (owner_id,),
        ).fetchall()


def create_captain(connection: psycopg.Connection, owner_id: int, owner_name: str, data: CaptainInput) -> Captain:
    """The captain is verified once an administrator approves their license (PUT .../license)."""
    with connection.cursor(row_factory=class_row(Captain)) as cursor:
        captain = cursor.execute(
            f"""
            WITH c AS (
                INSERT INTO captains (owner_id, full_name, is_owner) VALUES (%s, %s, %s) RETURNING *
            )
            SELECT {CAPTAIN_COLUMNS} FROM c
            """,
            (owner_id, owner_name if data.is_owner else data.full_name, data.is_owner),
        ).fetchone()
    assert captain is not None
    return captain


def archive_captain(connection: psycopg.Connection, owner_id: int, captain_id: int) -> bool:
    return _archive(connection, "captains", "captain_id", owner_id, captain_id)


def ensure_usable(connection: psycopg.Connection, owner_id: int, boat_id: int | None, captain_id: int | None) -> None:
    """Raises UnknownBoat or UnknownCaptain unless each given one is the owner's and not archived."""
    for table, column, value, error in (
        ("boats", "boat_id", boat_id, UnknownBoat),
        ("captains", "captain_id", captain_id, UnknownCaptain),
    ):
        if value is None:
            continue
        row = connection.execute(
            f"SELECT 1 FROM {table} WHERE {column} = %s AND owner_id = %s AND NOT is_archived", (value, owner_id)
        ).fetchone()
        if row is None:
            raise error
