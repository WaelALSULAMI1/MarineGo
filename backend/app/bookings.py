"""Customer bookings: availability, price, creation, history and cancellation (Issue #8).

Availability policy for the prototype
-------------------------------------
- A bookable listing is approved, has a schedule, is not showcase content and has a booking type.
- The listing's `start_time` and `end_time` are a daily schedule in Saudi Arabia local time (UTC+03:00, no
  daylight saving). Every day in the booking window has one departure at `start_time`.
- The booking window starts tomorrow (Saudi date) and ends `BOOKING_WINDOW_DAYS` days after today, so the
  operator always has at least a day's notice and nothing is booked in the past.
- A departure is identified by its exact `departure_at` (date + start time). Capacity is counted per departure.
- Bookings in every status except `cancelled` hold seats (`pending`, `confirmed`, `completed`).

Lifecycle and payment boundary
------------------------------
A new booking is `pending`: its seats are reserved at once, but it is neither paid nor confirmed. Simulated
payment protection (Issue #11) will move it to `confirmed` once its passenger details (Issue #9,
app/passengers.py) are complete; no payment is taken or recorded here, and saving passenger details never changes
a booking's status, seats or price. The customer can cancel a `pending` or `confirmed` booking until its
departure, which releases the seats.

Concurrency
-----------
Creating and cancelling run in one READ COMMITTED transaction that first locks the listing row
(`FOR NO KEY UPDATE`), the same lock the `bookings_enforce_capacity` trigger takes. Bookings for one listing are
therefore checked one at a time: each transaction reads the reserved seats only after it holds the lock, so it
sees every booking committed before it. Only one row is locked per transaction, always the listing first, so
transactions cannot deadlock. The trigger repeats the capacity check inside the INSERT, so the database refuses
an oversold departure even if this code were bypassed.
"""

from dataclasses import dataclass
from datetime import UTC, date, datetime, time, timedelta, timezone
from decimal import Decimal
from typing import Literal
from uuid import UUID

import psycopg
from psycopg.errors import CheckViolation, LockNotAvailable, UniqueViolation
from psycopg.rows import class_row
from pydantic import BaseModel, ConfigDict, Field

from app.booking_strategies import (
    Availability,
    BookingRuleError,
    BookingType,
    DepartureUnavailable,
    Occupancy,
    PricingUnit,
    UnavailableReason,
    check_booking,
    strategy_for,
)
from app.eligibility import PUBLIC_LISTINGS, VISIBLE_TO_CUSTOMERS

SAUDI_TIME = timezone(timedelta(hours=3), "AST")
MIN_DAYS_AHEAD = 1
BOOKING_WINDOW_DAYS = 60
BIGINT_MAX = 9_223_372_036_854_775_807

BookingStatus = Literal["pending", "confirmed", "cancelled", "completed"]
CANCELLABLE: tuple[BookingStatus, ...] = ("pending", "confirmed")
# Passenger details can change while the booking is in one of these statuses and has not departed (Issue #9).
PASSENGERS_EDITABLE: tuple[BookingStatus, ...] = ("pending", "confirmed")

LOCK_TIMEOUT = "5s"


def utc_now() -> datetime:
    """The current time. Tests replace it to move the clock."""
    return datetime.now(UTC)


# --- Schedule policy -----------------------------------------------------------------------------


@dataclass(frozen=True)
class BookingWindow:
    first: date
    last: date

    def contains(self, day: date) -> bool:
        return self.first <= day <= self.last


def booking_window(now: datetime | None = None) -> BookingWindow:
    today = (now or utc_now()).astimezone(SAUDI_TIME).date()
    return BookingWindow(today + timedelta(days=MIN_DAYS_AHEAD), today + timedelta(days=BOOKING_WINDOW_DAYS))


def departure_times(day: date, start: time, end: time) -> tuple[datetime, datetime]:
    """Departure and return of the trip on `day`, as aware datetimes in Saudi time."""
    return datetime.combine(day, start, SAUDI_TIME), datetime.combine(day, end, SAUDI_TIME)


# --- Errors the API turns into HTTP responses ----------------------------------------------------


class TripNotFound(Exception):
    """404: no listing customers can see has this ID."""


class TripNotBookable(Exception):
    """409: the listing is shown but cannot be booked (showcase content, or no booking type)."""


class BookingTypeMismatch(Exception):
    """409: the request asks for a different booking type than the listing is sold as."""


class RequestReused(Exception):
    """409: the request ID was already used for a different booking."""


class DepartureBusy(Exception):
    """503: the departure stayed locked by other bookings for too long; the client may retry."""


class BookingNotFound(Exception):
    """404: no booking with this ID belongs to the customer."""


class CannotCancel(Exception):
    """409: the booking is completed or has already departed."""


# --- Models ---------------------------------------------------------------------------------------


@dataclass(frozen=True)
class _Listing:
    listing_id: int
    booking_type: BookingType | None
    price: Decimal
    capacity: int
    start_time: time
    end_time: time
    is_showcase: bool

    @property
    def bookable(self) -> bool:
        return not self.is_showcase and self.booking_type is not None


class Quote(BaseModel):
    seat_count: int
    total_price_sar: Decimal
    can_book: bool = Field(description="Whether this party fits the departure right now.")


class DepartureAvailability(BaseModel):
    trip_id: int
    date: date
    departure_at: datetime
    return_at: datetime
    booking_type: BookingType
    pricing_unit: PricingUnit
    unit_price_sar: Decimal
    capacity: int
    available: bool
    remaining_seats: int
    max_party_size: int
    unavailable_reason: UnavailableReason | None
    bookable_from: date
    bookable_until: date
    quote: Quote | None = None


class BookingRequest(BaseModel):
    """What a customer sends to book. Price, status and owner are decided by the server and cannot be sent."""

    model_config = ConfigDict(extra="forbid")

    trip_id: int = Field(gt=0, le=BIGINT_MAX)
    departure_date: date
    seat_count: int = Field(ge=1, le=500, description="Seats for a shared trip; party size for a full charter.")
    booking_type: BookingType
    request_id: UUID = Field(
        description="Generated by the app once per booking attempt and sent again on retries, "
        "so a repeated request returns the first booking instead of creating another."
    )


class Booking(BaseModel):
    id: int
    trip_id: int
    trip_title: str
    marina_name: str
    marina_name_en: str | None
    cover_image: str | None
    booking_type: BookingType
    pricing_unit: PricingUnit
    departure_at: datetime
    return_at: datetime | None
    seat_count: int
    unit_price_sar: Decimal | None
    total_price_sar: Decimal | None
    status: BookingStatus
    created_at: datetime
    cancelled_at: datetime | None
    can_cancel: bool
    passengers_submitted: int = Field(description="Passenger details saved so far (Issue #9), out of `seat_count`.")
    can_edit_passengers: bool


@dataclass
class _BookingRow:
    id: int
    trip_id: int
    trip_title: str
    marina_name: str
    marina_name_en: str | None
    cover_image: str | None
    booking_type: BookingType
    departure_at: datetime
    end_time: time | None
    seat_count: int
    unit_price_sar: Decimal | None
    total_price_sar: Decimal | None
    status: BookingStatus
    created_at: datetime
    cancelled_at: datetime | None
    request_id: UUID | None
    passengers_submitted: int

    def to_booking(self, now: datetime) -> Booking:
        departure = self.departure_at.astimezone(SAUDI_TIME)
        return_at = None if self.end_time is None else datetime.combine(departure.date(), self.end_time, SAUDI_TIME)
        return Booking(
            id=self.id,
            trip_id=self.trip_id,
            trip_title=self.trip_title,
            marina_name=self.marina_name,
            marina_name_en=self.marina_name_en,
            cover_image=self.cover_image,
            booking_type=self.booking_type,
            pricing_unit=strategy_for(self.booking_type).pricing_unit,
            departure_at=departure,
            return_at=return_at,
            seat_count=self.seat_count,
            unit_price_sar=self.unit_price_sar,
            total_price_sar=self.total_price_sar,
            status=self.status,
            created_at=self.created_at,
            cancelled_at=self.cancelled_at,
            can_cancel=self.status in CANCELLABLE and self.departure_at > now,
            passengers_submitted=self.passengers_submitted,
            can_edit_passengers=self.status in PASSENGERS_EDITABLE and self.departure_at > now,
        )


# --- Queries --------------------------------------------------------------------------------------

LISTING_COLUMNS = "l.listing_id, l.booking_type, l.price, l.capacity, l.start_time, l.end_time, l.is_showcase"
# The same listings `GET /trips` shows: published, scheduled, and still meeting the verification requirements.
FIND_LISTING = f"""
    SELECT {LISTING_COLUMNS} FROM {PUBLIC_LISTINGS}
    WHERE l.listing_id = %s AND {VISIBLE_TO_CUSTOMERS}
"""

OCCUPANCY = """
    SELECT coalesce(sum(seat_count), 0)::int, coalesce(bool_or(booking_type = 'full_charter'), false)
    FROM bookings
    WHERE listing_id = %s AND departure_at = %s AND status <> 'cancelled'
"""

BOOKING_COLUMNS = """
    b.booking_id AS id, b.listing_id AS trip_id, l.title AS trip_title,
    lm.marina_name, lm.marina_name_en, l.cover_image,
    b.booking_type, b.departure_at, l.end_time, b.seat_count, b.unit_price AS unit_price_sar,
    b.total_price AS total_price_sar, b.status, b.created_at, b.cancelled_at, b.request_id,
    (SELECT count(*) FROM passenger_info p WHERE p.booking_id = b.booking_id)::int AS passengers_submitted
"""
SELECT_BOOKINGS = f"""
    SELECT {BOOKING_COLUMNS}
    FROM bookings b
    JOIN trip_listings l ON l.listing_id = b.listing_id
    JOIN listing_marinas lm ON lm.listing_id = l.listing_id
"""


def _find_listing(connection: psycopg.Connection, trip_id: int, *, lock: bool = False) -> _Listing | None:
    query = FIND_LISTING + (" FOR NO KEY UPDATE OF l" if lock else "")
    with connection.cursor(row_factory=class_row(_Listing)) as cursor:
        return cursor.execute(query, (trip_id,)).fetchone()


def _occupancy(connection: psycopg.Connection, listing: _Listing, departure_at: datetime) -> Occupancy:
    row = connection.execute(OCCUPANCY, (listing.listing_id, departure_at)).fetchone()
    assert row is not None
    return Occupancy(capacity=listing.capacity, reserved_seats=row[0], has_full_charter=row[1])


def _bookable_listing(listing: _Listing | None) -> _Listing:
    if listing is None:
        raise TripNotFound
    if not listing.bookable:
        raise TripNotBookable
    return listing


def _check_date(day: date, window: BookingWindow) -> None:
    if not window.contains(day):
        raise BookingRuleError(
            f"Choose a departure date between {window.first.isoformat()} and {window.last.isoformat()}"
        )


def get_availability(
    connection: psycopg.Connection, trip_id: int, day: date | None, seats: int | None
) -> DepartureAvailability:
    """Informative availability of one departure. Booking checks it again under a lock."""
    listing = _bookable_listing(_find_listing(connection, trip_id))
    assert listing.booking_type is not None
    strategy = strategy_for(listing.booking_type)
    window = booking_window()
    day = day or window.first
    _check_date(day, window)
    departure_at, return_at = departure_times(day, listing.start_time, listing.end_time)
    availability: Availability = strategy.availability(_occupancy(connection, listing, departure_at))
    quote = None
    if seats is not None:
        strategy.validate_party_size(seats, listing.capacity)
        quote = Quote(
            seat_count=seats,
            total_price_sar=strategy.total_price(listing.price, seats),
            can_book=availability.available and seats <= availability.max_party_size,
        )
    return DepartureAvailability(
        trip_id=listing.listing_id,
        date=day,
        departure_at=departure_at,
        return_at=return_at,
        booking_type=listing.booking_type,
        pricing_unit=strategy.pricing_unit,
        unit_price_sar=listing.price,
        capacity=listing.capacity,
        available=availability.available,
        remaining_seats=availability.remaining_seats,
        max_party_size=availability.max_party_size,
        unavailable_reason=availability.reason,
        bookable_from=window.first,
        bookable_until=window.last,
        quote=quote,
    )


def _select_bookings(connection: psycopg.Connection, where: str, params: tuple[object, ...]) -> list[_BookingRow]:
    with connection.cursor(row_factory=class_row(_BookingRow)) as cursor:
        return cursor.execute(f"{SELECT_BOOKINGS} WHERE {where}", params).fetchall()


def _by_request(connection: psycopg.Connection, user_id: int, request_id: UUID) -> _BookingRow | None:
    rows = _select_bookings(connection, "b.user_id = %s AND b.request_id = %s", (user_id, request_id))
    return rows[0] if rows else None


def _replay(existing: _BookingRow, request: BookingRequest) -> Booking:
    """The booking a repeated request already created, if the request is really the same one."""
    same = (
        existing.trip_id == request.trip_id
        and existing.departure_at.astimezone(SAUDI_TIME).date() == request.departure_date
        and existing.seat_count == request.seat_count
        and existing.booking_type == request.booking_type
    )
    if not same:
        raise RequestReused
    return existing.to_booking(utc_now())


def create_booking(connection: psycopg.Connection, user_id: int, request: BookingRequest) -> tuple[Booking, bool]:
    """Books a departure. Returns the booking and whether it was created now (False for a repeated request)."""
    existing = _by_request(connection, user_id, request.request_id)
    if existing is not None:
        return _replay(existing, request), False
    try:
        with connection.transaction():
            connection.execute(f"SET LOCAL lock_timeout = '{LOCK_TIMEOUT}'")
            _find_listing(connection, request.trip_id, lock=True)
            # Read again now that the lock is held: an owner, boat, document or listing decision that committed
            # while this request waited (they lock the same rows) is seen, so a suspended trip is not booked.
            listing = _find_listing(connection, request.trip_id)
            # A copy of the same request may have committed while this one waited for the lock.
            existing = _by_request(connection, user_id, request.request_id)
            if existing is not None:
                return _replay(existing, request), False
            listing = _bookable_listing(listing)
            if listing.booking_type != request.booking_type:
                raise BookingTypeMismatch
            strategy = strategy_for(listing.booking_type)
            _check_date(request.departure_date, booking_window())
            departure_at, _ = departure_times(request.departure_date, listing.start_time, listing.end_time)
            # Read only now, while holding the lock: no other booking for this listing can commit meanwhile.
            check_booking(strategy, _occupancy(connection, listing, departure_at), request.seat_count)
            row = connection.execute(
                """
                INSERT INTO bookings
                    (user_id, listing_id, booking_type, departure_at, seat_count, status,
                     unit_price, total_price, request_id)
                VALUES (%s, %s, %s, %s, %s, 'pending', %s, %s, %s)
                RETURNING booking_id
                """,
                (
                    user_id,
                    listing.listing_id,
                    request.booking_type,
                    departure_at,
                    request.seat_count,
                    listing.price,
                    strategy.total_price(listing.price, request.seat_count),
                    request.request_id,
                ),
            ).fetchone()
            assert row is not None
            booking_id = row[0]
    except LockNotAvailable as error:
        raise DepartureBusy from error
    except UniqueViolation:
        # The same request ID committed for another trip at the same moment.
        existing = _by_request(connection, user_id, request.request_id)
        if existing is None:
            raise
        return _replay(existing, request), False
    except CheckViolation as error:
        # The trigger's own check. Unreachable while this code holds the lock, kept as the last line of defence.
        raise DepartureUnavailable(Availability(False, 0, 0, "not_enough_seats")) from error
    booking = get_booking(connection, user_id, booking_id)
    assert booking is not None
    return booking, True


def list_bookings(connection: psycopg.Connection, user_id: int) -> list[Booking]:
    now = utc_now()
    rows = _select_bookings(connection, "b.user_id = %s ORDER BY b.departure_at DESC, b.booking_id DESC", (user_id,))
    return [row.to_booking(now) for row in rows]


def get_booking(connection: psycopg.Connection, user_id: int, booking_id: int) -> Booking | None:
    rows = _select_bookings(connection, "b.booking_id = %s AND b.user_id = %s", (booking_id, user_id))
    return rows[0].to_booking(utc_now()) if rows else None


def cancel_booking(connection: psycopg.Connection, user_id: int, booking_id: int) -> Booking:
    """pending/confirmed → cancelled before departure. Cancelling a cancelled booking again changes nothing."""
    with connection.transaction():
        connection.execute(f"SET LOCAL lock_timeout = '{LOCK_TIMEOUT}'")
        owned = connection.execute(
            "SELECT listing_id FROM bookings WHERE booking_id = %s AND user_id = %s", (booking_id, user_id)
        ).fetchone()
        if owned is None:
            raise BookingNotFound
        try:
            # Same lock order as booking creation: the listing first, then the booking row.
            connection.execute("SELECT 1 FROM trip_listings WHERE listing_id = %s FOR NO KEY UPDATE", (owned[0],))
            status, departure_at = connection.execute(
                "SELECT status, departure_at FROM bookings WHERE booking_id = %s FOR UPDATE", (booking_id,)
            ).fetchone()  # type: ignore[misc]
        except LockNotAvailable as error:
            raise DepartureBusy from error
        if status != "cancelled":
            if status not in CANCELLABLE or departure_at <= utc_now():
                raise CannotCancel
            connection.execute(
                "UPDATE bookings SET status = 'cancelled', cancelled_at = now() WHERE booking_id = %s",
                (booking_id,),
            )
    booking = get_booking(connection, user_id, booking_id)
    assert booking is not None
    return booking
