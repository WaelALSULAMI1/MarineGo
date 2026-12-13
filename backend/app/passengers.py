"""Passenger details of a booking and the boat owner's passenger manifest (Issue #9).

Who enters the details
----------------------
Only the customer who made the booking can read or change its passenger list. For a shared trip the booking
holder enters the details for the seats they reserved (their own, and those of anyone travelling with them);
for a full charter they enter the whole group. MarineGo authenticates the booking holder only, so passengers do
not have their own accounts or edit links: a passenger who is not the booking holder gives their details to the
booking holder. `submitted_by_user_id` records the booking holder.

What is collected
-----------------
A full name and an ID number. The prototype accepts only fictional IDs starting with `DEMO` (for example
`DEMO482913`), so a real national ID, iqama or passport number cannot be stored by mistake. No documents, birth
dates or addresses are collected. Passenger details are never logged and never appear in error messages.

Rules
-----
- The list may be saved partially and completed later; it never holds more passengers than the booking's
  `seat_count` (seats for a shared trip, party size for a charter). The seat count, booking type and status are
  read from the database, never from the request.
- Saving never changes seats, prices or the booking's status, so the Issue #8 capacity rules are untouched.
- The list can change only while the booking is `pending` or `confirmed` and has not departed. A booking is paid
  and confirmed only with a passenger for every seat (Issue #11), so a confirmed booking's list must stay complete.
- A save replaces the whole list: entries with an `id` update that passenger, entries without one are added, and
  passengers left out are removed. An `id` from another booking is refused.

Concurrency
-----------
A save runs in one transaction that locks the booking row (`FOR NO KEY UPDATE`, the lock the passenger-limit
trigger takes too) and checks `expected_version` against `bookings.passengers_version`, which it then increases.
Two saves of the same booking therefore run one after the other, and the second, made from an outdated copy, is
refused with 409 instead of overwriting the first. A cancellation locks the same row, so a list cannot change
while its booking is being cancelled.
"""

import re
from collections import defaultdict
from dataclasses import dataclass
from datetime import datetime, time
from typing import Self

import psycopg
from psycopg.errors import CheckViolation, LockNotAvailable, UniqueViolation
from psycopg.rows import class_row
from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.booking_strategies import BookingType
from app.bookings import (
    BIGINT_MAX,
    CANCELLABLE,
    ESCROW_COLUMNS,
    EscrowColumns,
    LOCK_TIMEOUT,
    PASSENGERS_EDITABLE,
    SAUDI_TIME,
    HOLDS_SEATS,
    BookingStatus,
    escrow_of,
    hold_duration,
    hold_expired,
    trip_suspended,
    utc_now,
)
from app.escrow import OwnerPayment, owner_confirm_refusal
from app.users import NAME_MAX_LENGTH, NAME_MIN_LENGTH, clean_name

DEMO_ID_PREFIX = "DEMO"
ID_MAX_LENGTH = 20
# DEMO followed by letters or digits; 5–20 characters in all, the format the database allows.
DEMO_ID_PATTERN = re.compile(rf"{DEMO_ID_PREFIX}[A-Z0-9]{{1,{ID_MAX_LENGTH - len(DEMO_ID_PREFIX)}}}")
MAX_PASSENGERS = 500
VERSION_MAX = 2_147_483_647


# --- Errors the API turns into HTTP responses ----------------------------------------------------


class BookingNotFound(Exception):
    """404: no booking with this ID belongs to the customer."""


class PassengersLocked(Exception):
    """409: the booking is cancelled, completed or has departed."""


class HoldExpired(Exception):
    """409: the booking was not paid in time, so its seats were released (app.bookings, "Unpaid holds")."""


class OutdatedList(Exception):
    """409: the list was saved elsewhere after the client loaded it."""


class PassengersRequired(Exception):
    """409: a paid (confirmed) booking must keep a passenger for every seat (Issue #11)."""


class TooManyPassengers(Exception):
    """422: more passengers than the booking holds."""

    def __init__(self, seat_count: int) -> None:
        super().__init__(seat_count)
        self.seat_count = seat_count


class UnknownPassenger(Exception):
    """422: an `id` that is not a passenger of this booking."""


class DuplicateIdNumber(Exception):
    """422: two passengers with the same ID number."""


class ListBusy(Exception):
    """503: the booking stayed locked for too long; the client may retry."""


class ListingNotFound(Exception):
    """404: no listing with this ID belongs to the owner."""


# --- Request and response models ----------------------------------------------------------------


def normalize_id_number(value: str) -> str:
    """Upper case without spaces, so "demo 1234" and "DEMO1234" are the same ID."""
    return "".join(value.split()).upper()


class PassengerInput(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    id: int | None = Field(
        default=None, gt=0, le=BIGINT_MAX, description="An existing passenger of this booking to update; omit to add."
    )
    full_name: str = Field(min_length=NAME_MIN_LENGTH, max_length=NAME_MAX_LENGTH)
    id_number: str = Field(
        min_length=1,
        max_length=40,
        description=f"Fictional ID for the prototype: {DEMO_ID_PREFIX} followed by up to "
        f"{ID_MAX_LENGTH - len(DEMO_ID_PREFIX)} letters or digits. Never a real ID number.",
    )

    @field_validator("full_name")
    @classmethod
    def full_name_is_a_person_name(cls, value: str) -> str:
        return clean_name(value)

    @field_validator("id_number")
    @classmethod
    def id_number_is_fictional(cls, value: str) -> str:
        normalized = normalize_id_number(value)
        if not DEMO_ID_PATTERN.fullmatch(normalized):
            # The message never repeats the value: it may be a real ID typed by mistake.
            raise ValueError(
                f"must be a fictional ID: {DEMO_ID_PREFIX} followed by 1 to "
                f"{ID_MAX_LENGTH - len(DEMO_ID_PREFIX)} letters or digits"
            )
        return normalized


class PassengerListUpdate(BaseModel):
    """The whole passenger list of a booking. Who submits it and for which booking come from the token and URL."""

    model_config = ConfigDict(extra="forbid")

    expected_version: int = Field(
        ge=0, le=VERSION_MAX, description="The `version` the list had when it was loaded. A newer one gives 409."
    )
    passengers: list[PassengerInput] = Field(max_length=MAX_PASSENGERS)

    @model_validator(mode="after")
    def entries_are_distinct(self) -> Self:
        ids = [passenger.id for passenger in self.passengers if passenger.id is not None]
        if len(ids) != len(set(ids)):
            raise ValueError("each passenger can appear only once")
        id_numbers = [passenger.id_number for passenger in self.passengers]
        if len(id_numbers) != len(set(id_numbers)):
            raise ValueError("each passenger needs a different ID number")
        return self


class Passenger(BaseModel):
    id: int
    full_name: str
    id_number: str
    updated_at: datetime


class BookingPassengers(BaseModel):
    """A booking's passenger list as its customer sees it."""

    booking_id: int
    trip_title: str
    booking_type: BookingType
    status: BookingStatus
    departure_at: datetime
    seat_count: int = Field(description="Passengers the booking holds: seats, or the charter party size.")
    submitted: int
    remaining: int
    complete: bool
    can_edit: bool
    version: int
    passengers: list[Passenger]


class ManifestPassenger(BaseModel):
    full_name: str
    id_number_last4: str = Field(description="Only the last characters of the ID, to match passengers when boarding.")


class ManifestBooking(BaseModel):
    booking_id: int
    booking_type: BookingType
    status: BookingStatus
    seat_count: int
    submitted: int
    complete: bool
    passengers: list[ManifestPassenger]
    payment: OwnerPayment | None = Field(
        description="The simulated payment protection (Issue #11). The owner cannot release it: it is released "
        "only when the booking holder also confirms the trip, after the owner."
    )
    can_confirm_completion: bool
    can_cancel: bool


class ManifestDeparture(BaseModel):
    departure_at: datetime
    reserved: int = Field(description="Passengers booked on this departure (seats or charter party sizes).")
    submitted: int
    complete: bool
    bookings: list[ManifestBooking]


class PassengerManifest(BaseModel):
    """Departures of one of the owner's listings with their passengers: upcoming ones, and earlier ones whose paid
    bookings still wait for completion. Cancelled bookings are left out."""

    listing_id: int
    title: str
    departures: list[ManifestDeparture]


# --- Queries --------------------------------------------------------------------------------------


@dataclass
class _BookingState:
    booking_id: int
    trip_title: str
    booking_type: BookingType
    status: BookingStatus
    departure_at: datetime
    seat_count: int
    passengers_version: int
    created_at: datetime

    def expired(self, now: datetime) -> bool:
        return hold_expired(self.status, self.created_at, now)

    def editable(self, now: datetime) -> bool:
        return self.status in PASSENGERS_EDITABLE and self.departure_at > now and not self.expired(now)


SELECT_BOOKING = """
    SELECT b.booking_id, l.title AS trip_title, b.booking_type, b.status,
           b.departure_at, b.seat_count, b.passengers_version, b.created_at
    FROM bookings b JOIN trip_listings l ON l.listing_id = b.listing_id
    WHERE b.booking_id = %s AND b.user_id = %s
"""


def _booking(connection: psycopg.Connection, user_id: int, booking_id: int, *, lock: bool = False) -> _BookingState:
    # Only the booking's own customer matches; any other booking is reported as not found.
    query = SELECT_BOOKING + (" FOR NO KEY UPDATE OF b" if lock else "")
    with connection.cursor(row_factory=class_row(_BookingState)) as cursor:
        booking = cursor.execute(query, (booking_id, user_id)).fetchone()
    if booking is None:
        raise BookingNotFound
    return booking


def _passengers(connection: psycopg.Connection, booking_id: int) -> list[Passenger]:
    with connection.cursor(row_factory=class_row(Passenger)) as cursor:
        return cursor.execute(
            """
            SELECT passenger_id AS id, full_name, national_id AS id_number, updated_at
            FROM passenger_info WHERE booking_id = %s ORDER BY passenger_id
            """,
            (booking_id,),
        ).fetchall()


def _view(booking: _BookingState, passengers: list[Passenger]) -> BookingPassengers:
    submitted = len(passengers)
    now = utc_now()
    return BookingPassengers(
        booking_id=booking.booking_id,
        trip_title=booking.trip_title,
        booking_type=booking.booking_type,
        status="cancelled" if booking.expired(now) else booking.status,
        departure_at=booking.departure_at.astimezone(SAUDI_TIME),
        seat_count=booking.seat_count,
        submitted=submitted,
        remaining=max(booking.seat_count - submitted, 0),
        complete=submitted >= booking.seat_count,
        can_edit=booking.editable(now),
        version=booking.passengers_version,
        passengers=passengers,
    )


def get_passengers(connection: psycopg.Connection, user_id: int, booking_id: int) -> BookingPassengers:
    booking = _booking(connection, user_id, booking_id)
    return _view(booking, _passengers(connection, booking_id))


def save_passengers(
    connection: psycopg.Connection, user_id: int, booking_id: int, update: PassengerListUpdate
) -> BookingPassengers:
    """Replaces the booking's passenger list in one transaction; nothing is saved if any check fails."""
    try:
        with connection.transaction():
            connection.execute(f"SET LOCAL lock_timeout = '{LOCK_TIMEOUT}'")
            booking = _booking(connection, user_id, booking_id, lock=True)
            if booking.expired(utc_now()):
                raise HoldExpired
            if not booking.editable(utc_now()):
                raise PassengersLocked
            if booking.passengers_version != update.expected_version:
                raise OutdatedList
            if len(update.passengers) > booking.seat_count:
                raise TooManyPassengers(booking.seat_count)
            if booking.status == "confirmed" and len(update.passengers) < booking.seat_count:
                raise PassengersRequired
            existing = {
                row[0]
                for row in connection.execute(
                    "SELECT passenger_id FROM passenger_info WHERE booking_id = %s", (booking_id,)
                )
            }
            kept = [passenger.id for passenger in update.passengers if passenger.id is not None]
            if not existing.issuperset(kept):
                raise UnknownPassenger
            # Removals first, so the seat limit counts only passengers that stay.
            connection.execute(
                "DELETE FROM passenger_info WHERE booking_id = %s AND NOT (passenger_id = ANY(%s))",
                (booking_id, kept),
            )
            for passenger in update.passengers:
                if passenger.id is None:
                    connection.execute(
                        """
                        INSERT INTO passenger_info (booking_id, submitted_by_user_id, full_name, national_id)
                        VALUES (%s, %s, %s, %s)
                        """,
                        (booking_id, user_id, passenger.full_name, passenger.id_number),
                    )
                else:
                    connection.execute(
                        """
                        UPDATE passenger_info SET full_name = %s, national_id = %s, updated_at = now()
                        WHERE passenger_id = %s AND booking_id = %s
                          AND (full_name, national_id) IS DISTINCT FROM (%s, %s)
                        """,
                        (
                            passenger.full_name,
                            passenger.id_number,
                            passenger.id,
                            booking_id,
                            passenger.full_name,
                            passenger.id_number,
                        ),
                    )
            connection.execute(
                "UPDATE bookings SET passengers_version = passengers_version + 1 WHERE booking_id = %s",
                (booking_id,),
            )
    except LockNotAvailable as error:
        raise ListBusy from error
    except UniqueViolation as error:
        # Checked when the transaction commits; the request validation already refuses duplicates within a list.
        raise DuplicateIdNumber from error
    except CheckViolation as error:
        # The database's own limit. Unreachable after the checks above, kept as the last line of defence.
        raise TooManyPassengers(booking.seat_count) from error
    return get_passengers(connection, user_id, booking_id)


# --- Boat owner manifest --------------------------------------------------------------------------


@dataclass
class _ManifestRow(EscrowColumns):
    booking_id: int
    booking_type: BookingType
    status: BookingStatus
    departure_at: datetime
    seat_count: int


def get_manifest(connection: psycopg.Connection, owner_id: int, listing_id: int) -> PassengerManifest:
    """Departures from today (Saudi date) onwards, and earlier confirmed bookings waiting for completion. Names
    only and the last ID characters; no customer accounts."""
    listing = connection.execute(
        "SELECT listing_id, title FROM trip_listings WHERE listing_id = %s AND owner_id = %s",
        (listing_id, owner_id),
    ).fetchone()
    if listing is None:
        raise ListingNotFound
    today = datetime.combine(utc_now().astimezone(SAUDI_TIME).date(), time(0), SAUDI_TIME)
    with connection.cursor(row_factory=class_row(_ManifestRow)) as cursor:
        rows = cursor.execute(
            f"""
            SELECT b.booking_id, b.booking_type, b.status, b.departure_at, b.seat_count, {ESCROW_COLUMNS}
            FROM bookings b LEFT JOIN payment_protections p ON p.booking_id = b.booking_id
            WHERE b.listing_id = %s AND (({HOLDS_SEATS} AND b.departure_at >= %s) OR b.status = 'confirmed')
            ORDER BY b.departure_at, b.booking_id
            """,
            (listing_id, utc_now() - hold_duration(), today),
        ).fetchall()
    names: dict[int, list[ManifestPassenger]] = defaultdict(list)
    for booking_id, full_name, last4 in connection.execute(
        """
        SELECT booking_id, full_name, right(national_id, 4)
        FROM passenger_info WHERE booking_id = ANY(%s) ORDER BY booking_id, passenger_id
        """,
        ([row.booking_id for row in rows],),
    ):
        names[booking_id].append(ManifestPassenger(full_name=full_name, id_number_last4=last4))

    now = utc_now()
    suspended = trip_suspended(connection, listing_id)
    departures: dict[datetime, list[ManifestBooking]] = defaultdict(list)
    for row in rows:
        passengers = names[row.booking_id]
        escrow = escrow_of(row)
        departures[row.departure_at].append(
            ManifestBooking(
                booking_id=row.booking_id,
                booking_type=row.booking_type,
                status=row.status,
                seat_count=row.seat_count,
                submitted=len(passengers),
                complete=len(passengers) >= row.seat_count,
                passengers=passengers,
                payment=None if escrow is None else escrow.owner_view(),
                # No refusal means there is a held payment; the owner confirms it only once.
                can_confirm_completion=owner_confirm_refusal(escrow, row.status, now, suspended) is None
                and escrow.owner_confirmed_at is None,
                can_cancel=row.status in CANCELLABLE and row.departure_at > now,
            )
        )
    return PassengerManifest(
        listing_id=listing[0],
        title=listing[1],
        departures=[
            ManifestDeparture(
                departure_at=departure_at.astimezone(SAUDI_TIME),
                reserved=sum(booking.seat_count for booking in group),
                submitted=sum(booking.submitted for booking in group),
                complete=all(booking.complete for booking in group),
                bookings=group,
            )
            for departure_at, group in departures.items()
        ],
    )
