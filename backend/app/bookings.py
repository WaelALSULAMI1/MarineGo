"""Customer bookings: availability, price, creation, history and cancellation (Issue #8).

Availability policy for the prototype
-------------------------------------
- A bookable listing is published and still eligible (app/eligibility.py), has a schedule, is not showcase content
  and has a booking type.
- The listing's `start_time` and `end_time` are a daily schedule in Saudi Arabia local time (UTC+03:00, no
  daylight saving). Every day in the booking window has one departure at `start_time`.
- The booking window starts tomorrow (Saudi date) and ends `BOOKING_WINDOW_DAYS` days after today, so the
  operator always has at least a day's notice and nothing is booked in the past.
- A departure is identified by its exact `departure_at` (date + start time). Capacity is counted per departure.
- Bookings in every status except `cancelled` hold seats (`pending`, `confirmed`, `completed`), except that an
  unpaid `pending` booking holds them only for `BOOKING_HOLD_MINUTES` after it was made (see "Unpaid holds").

Unpaid holds
------------
A `pending` booking whose hold has run out (`hold_expired`) counts as cancelled everywhere: it holds no seats, cannot
be paid or edited, and is shown as cancelled. The change is stored lazily, with no background job: the next booking,
payment or cancellation that locks the listing marks it `cancelled` (its payment `cancelled`, `cancelled_at` = the
moment the hold ran out) before it reads the seats, so the `bookings_enforce_capacity` trigger counts the same seats
as this code. Paid bookings are `confirmed` and never expire.

Lifecycle and simulated payment protection (Issue #11)
-------------------------------------------------------
A new booking is `pending`: its seats are reserved at once and it gets a `pending` simulated payment, fixed with
the trip's scheduled end. Once every passenger's details are saved (Issue #9, app/passengers.py) the customer pays:
the payment becomes `held` and the booking `confirmed` together. After the trip has ended, the boat owner and then
the customer confirm it took place; the customer's confirmation releases the payment and completes the booking.
The rules are in app/escrow.py; no money is involved.

The customer can cancel a `pending` or `confirmed` booking until its departure, and so can the boat owner, with a
reason that is sent to the customer. Cancelling releases the seats and refunds a held payment in full; an unpaid
payment is cancelled with nothing to refund.

Concurrency
-----------
Creating and cancelling run in one READ COMMITTED transaction that first locks the listing row
(`FOR NO KEY UPDATE`), the same lock the `bookings_enforce_capacity` trigger takes. Bookings for one listing are
therefore checked one at a time: each transaction reads the reserved seats only after it holds the lock, so it
sees every booking committed before it. The trigger repeats the capacity check inside the INSERT, so the database
refuses an oversold departure even if this code were bypassed.

Every change of a booking's status or payment locks, in this order, the listing (paying and cancelling), then the
booking row, then its payment row, and checks the current state only after holding the locks. Paying and
cancelling therefore run one after the other, as do the completion confirmations and a dispute, and the fixed
order means transactions cannot deadlock.
"""

import math
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass, fields, replace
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
from app.eligibility import ELIGIBILITY, PUBLIC_LISTINGS, TRIP_SUSPENDED, VISIBLE_TO_CUSTOMERS
from app.escrow import (
    CANCELLATION_REASON_MAX_LENGTH,
    DISPUTE_REASON_MAX_LENGTH,
    Escrow,
    EscrowRefused,
    Payment,
    Refusal,
    customer_confirm_refusal,
    dispute_refusal,
    owner_confirm_refusal,
    pay_refusal,
    status_after_cancellation,
)
from app.config import get_settings
from app.notifications import notify_booking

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


# --- Unpaid holds ----------------------------------------------------------------------------------


def hold_duration() -> timedelta:
    return timedelta(minutes=get_settings().booking_hold_minutes)


def hold_expires_at(created_at: datetime) -> datetime:
    return created_at + hold_duration()


def hold_expired(status: str, created_at: datetime, now: datetime) -> bool:
    """An unpaid booking whose hold has run out; from that moment on it is treated as cancelled."""
    return status == "pending" and now >= hold_expires_at(created_at)


def cancelled_by_expiry(
    status: str, payment_status: str | None, created_at: datetime, cancelled_at: datetime | None
) -> bool:
    """A stored expiry: cancelled unpaid, at (or after) the moment the hold ran out. Cancellations before then were
    made by the customer or the boat owner."""
    return (
        status == "cancelled"
        and payment_status == "cancelled"
        and cancelled_at is not None
        and cancelled_at >= hold_expires_at(created_at)
    )


def _expire_holds(connection: psycopg.Connection, scope: str, scope_id: int) -> list[int]:
    """Stores the expiry of the unpaid holds that have run out among the bookings matching `scope` (for example
    `b.listing_id = %s`). The caller holds the listing lock. Returns the bookings that expired now."""
    hold = hold_duration()
    expired = [
        row[0]
        for row in connection.execute(
            f"UPDATE bookings b SET status = 'cancelled', cancelled_at = b.created_at + %s "
            f"WHERE {scope} AND b.status = 'pending' AND b.created_at <= %s RETURNING b.booking_id",
            (hold, scope_id, utc_now() - hold),
        )
    ]
    if expired:
        connection.execute(
            "UPDATE payment_protections SET payment_status = 'cancelled' "
            "WHERE booking_id = ANY(%s) AND payment_status = 'pending'",
            (expired,),
        )
    return expired


def _notify_expired(connection: psycopg.Connection, booking_ids: list[int]) -> None:
    # The boat owner was told about the new booking, so they are told that it was released, as for a cancellation.
    for booking_id in booking_ids:
        notify_booking(connection, booking_id, "booking_cancelled", to_owner=True)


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


class CannotRate(Exception):
    """409: only a completed booking can be rated (Issue #12)."""


class AlreadyRated(Exception):
    """409: the customer already rated this booking."""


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
    payment: Payment | None = Field(description="The simulated payment protection; null for bookings made before it.")
    can_pay: bool
    can_confirm_completion: bool
    can_dispute: bool
    rating: int | None = Field(description="The customer's stars for this completed trip (Issue #12), if given.")
    can_rate: bool
    hold_expires_at: datetime | None = Field(
        description="While the booking is unpaid (`pending`): when its seats are released unless it is paid."
    )
    hold_seconds_left: int | None = Field(
        description="While the booking is unpaid: whole seconds until `hold_expires_at`, by the server's clock. The app "
        "counts down from this with its own elapsed time, so a wrong device clock does not change the countdown."
    )
    hold_expired: bool = Field(description="The booking was cancelled because it was not paid in time.")
    trip_verified: bool = Field(
        description="The trip still meets MarineGo's verification requirements and is not suspended by an "
        "administrator. The app warns about an upcoming booking when it is false."
    )
    completion_on_hold: bool = Field(
        description="The listing, its owner or its boat is suspended, so the trip cannot be confirmed and its "
        "simulated payment stays held until it is restored."
    )


MIN_STARS, MAX_STARS = 1, 5  # the database's rating_reviews_rating_range


class RatingRequest(BaseModel):
    """Stars only: no comment or other text is accepted."""

    model_config = ConfigDict(extra="forbid")

    rating: int = Field(ge=MIN_STARS, le=MAX_STARS)


class Reason(BaseModel):
    """Why a booking is cancelled by its boat owner, or why the customer disputes the trip. Only a reason is
    accepted: no party can send a booking or payment status."""

    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    reason: str = Field(min_length=3, max_length=DISPUTE_REASON_MAX_LENGTH)


class OwnerCancellation(Reason):
    reason: str = Field(min_length=3, max_length=CANCELLATION_REASON_MAX_LENGTH)


@dataclass
class EscrowColumns:
    """The `payment_protections` columns (ESCROW_COLUMNS) of a row joined with LEFT JOIN, so all may be null."""

    payment_status: str | None
    release_status: str | None
    amount: Decimal | None
    trip_ends_at: datetime | None
    owner_confirmed_at: datetime | None
    customer_confirmed_at: datetime | None
    disputed_at: datetime | None
    dispute_reason: str | None


def escrow_of(row: EscrowColumns) -> Escrow | None:
    """The row's payment, or None for a booking without a payment record."""
    if row.payment_status is None:
        return None
    return Escrow(**{name: getattr(row, name) for name in ESCROW_FIELDS})


@dataclass
class _BookingRow(EscrowColumns):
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
    rating: int | None
    trip_verified: bool
    trip_suspended: bool

    def to_booking(self, now: datetime) -> Booking:
        departure = self.departure_at.astimezone(SAUDI_TIME)
        escrow = escrow_of(self)
        expires_at = hold_expires_at(self.created_at)
        if hold_expired(self.status, self.created_at, now):
            # Not stored yet (see "Unpaid holds"); shown exactly as it will be stored.
            self.status, self.cancelled_at = "cancelled", expires_at
            escrow = None if escrow is None else replace(escrow, payment_status="cancelled")
        # The trip end fixed with the payment when the booking was made; a later schedule edit cannot change it.
        if escrow is not None and escrow.trip_ends_at is not None:
            return_at: datetime | None = escrow.trip_ends_at.astimezone(SAUDI_TIME)
        else:
            return_at = None if self.end_time is None else datetime.combine(departure.date(), self.end_time, SAUDI_TIME)
        passengers_complete = self.passengers_submitted >= self.seat_count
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
            payment=None if escrow is None else escrow.view(),
            can_pay=pay_refusal(escrow, self.status, self.departure_at, passengers_complete, now) is None,
            can_confirm_completion=customer_confirm_refusal(escrow, self.status, now, self.trip_suspended) is None,
            can_dispute=dispute_refusal(escrow, self.status, now) is None,
            rating=self.rating,
            can_rate=self.status == "completed" and self.rating is None,
            hold_expires_at=expires_at if self.status == "pending" else None,
            hold_seconds_left=math.ceil((expires_at - now).total_seconds()) if self.status == "pending" else None,
            hold_expired=cancelled_by_expiry(
                self.status, None if escrow is None else escrow.payment_status, self.created_at, self.cancelled_at
            ),
            trip_verified=self.trip_verified,
            completion_on_hold=self.trip_suspended
            and self.status == "confirmed"
            and escrow is not None
            and escrow.status == "held",
        )


# --- Queries --------------------------------------------------------------------------------------

LISTING_COLUMNS = "l.listing_id, l.booking_type, l.price, l.capacity, l.start_time, l.end_time, l.is_showcase"
# The same listings `GET /trips` shows: published, scheduled, and still meeting the verification requirements.
FIND_LISTING = f"""
    SELECT {LISTING_COLUMNS} FROM {PUBLIC_LISTINGS}
    WHERE l.listing_id = %s AND {VISIBLE_TO_CUSTOMERS}
"""

# Bookings (alias b) that hold seats at the hold cutoff `%s` (now minus the hold time): not cancelled, and not an
# unpaid booking whose hold has run out.
HOLDS_SEATS = "b.status <> 'cancelled' AND NOT (b.status = 'pending' AND b.created_at <= %s)"

def most_booked_seats(
    connection: psycopg.Connection, column: Literal["l.listing_id", "l.boat_id", "l.captain_id"], value: int
) -> int | None:
    """The most seats held on one upcoming departure of the listings whose `column` is `value`, or None when no
    upcoming booking holds seats. Callers lock those listings first (as bookings do), so the answer stays true until
    they commit."""
    now = utc_now()
    return connection.execute(
        f"""
        SELECT max(reserved) FROM (
            SELECT sum(b.seat_count) AS reserved
            FROM bookings b JOIN trip_listings l ON l.listing_id = b.listing_id
            WHERE {column} = %s AND b.departure_at > %s AND {HOLDS_SEATS}
            GROUP BY b.listing_id, b.departure_at
        ) departures
        """,
        (value, now, now - hold_duration()),
    ).fetchone()[0]  # type: ignore[index]


OCCUPANCY = f"""
    SELECT coalesce(sum(b.seat_count), 0)::int, coalesce(bool_or(b.booking_type = 'full_charter'), false)
    FROM bookings b
    WHERE b.listing_id = %s AND b.departure_at = %s AND {HOLDS_SEATS}
"""

ESCROW_FIELDS = [field.name for field in fields(Escrow)]
ESCROW_COLUMNS = ", ".join(f"p.{name}" for name in ESCROW_FIELDS)
BOOKING_COLUMNS = f"""
    b.booking_id AS id, b.listing_id AS trip_id, l.title AS trip_title,
    lm.marina_name, lm.marina_name_en, l.cover_image,
    b.booking_type, b.departure_at, l.end_time, b.seat_count, b.unit_price AS unit_price_sar,
    b.total_price AS total_price_sar, b.status, b.created_at, b.cancelled_at, b.request_id,
    (SELECT count(*) FROM passenger_info pi WHERE pi.booking_id = b.booking_id)::int AS passengers_submitted,
    {ESCROW_COLUMNS},
    (SELECT r.rating FROM rating_reviews r WHERE r.booking_id = b.booking_id AND r.user_id = b.user_id) AS rating,
    cardinality(eligibility.blockers) = 0 AND l.status <> 'suspended' AS trip_verified,
    {TRIP_SUSPENDED} AS trip_suspended
"""
SELECT_BOOKINGS = f"""
    SELECT {BOOKING_COLUMNS}
    FROM bookings b
    JOIN trip_listings l ON l.listing_id = b.listing_id
    JOIN listing_marinas lm ON lm.listing_id = l.listing_id
    LEFT JOIN payment_protections p ON p.booking_id = b.booking_id
    {ELIGIBILITY}
"""


def _find_listing(connection: psycopg.Connection, trip_id: int, *, lock: bool = False) -> _Listing | None:
    query = FIND_LISTING + (" FOR NO KEY UPDATE OF l" if lock else "")
    with connection.cursor(row_factory=class_row(_Listing)) as cursor:
        return cursor.execute(query, (trip_id,)).fetchone()


def _occupancy(connection: psycopg.Connection, listing: _Listing, departure_at: datetime) -> Occupancy:
    row = connection.execute(OCCUPANCY, (listing.listing_id, departure_at, utc_now() - hold_duration())).fetchone()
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
    expired: list[int] = []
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
            departure_at, trip_ends_at = departure_times(request.departure_date, listing.start_time, listing.end_time)
            # Under the listing lock, so the trigger's seat count below agrees with this code's.
            expired = _expire_holds(connection, "b.listing_id = %s", listing.listing_id)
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
            connection.execute(
                "INSERT INTO payment_protections (booking_id, amount, trip_ends_at) "
                "SELECT booking_id, total_price, %s FROM bookings WHERE booking_id = %s",
                (trip_ends_at, booking_id),
            )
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
    _notify_expired(connection, expired)
    notify_booking(connection, booking_id, "new_booking", to_owner=True)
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


def rate_booking(connection: psycopg.Connection, user_id: int, booking_id: int, rating: int) -> Booking:
    """The customer rates their completed booking once. The rating_reviews constraints and trigger check it again."""
    booking = get_booking(connection, user_id, booking_id)
    if booking is None:
        raise BookingNotFound
    if not booking.can_rate:
        raise AlreadyRated if booking.rating is not None else CannotRate
    try:
        connection.execute(
            "INSERT INTO rating_reviews (booking_id, user_id, rating) VALUES (%s, %s, %s)", (booking_id, user_id, rating)
        )
    except UniqueViolation as error:  # a parallel request rated it first
        raise AlreadyRated from error
    return _customer_view(connection, user_id, booking_id)


def _customer_view(connection: psycopg.Connection, user_id: int, booking_id: int) -> Booking:
    booking = get_booking(connection, user_id, booking_id)
    assert booking is not None
    return booking


# --- Status and payment changes (Issue #11) -------------------------------------------------------
# A customer acts only on their own bookings and a boat owner only on bookings of their own listings; any other
# booking is reported as not found. Each change locks its rows, then checks the state it is about to change.

CUSTOMER = "b.user_id"
OWNER = "l.owner_id"


@dataclass
class _LockedBooking:
    booking_id: int
    user_id: int
    listing_id: int
    title: str
    status: BookingStatus
    departure_at: datetime
    seat_count: int
    created_at: datetime
    cancelled_at: datetime | None


TRIP_END_GUARD = "payment_protections_completed_after_trip_end"  # migration 0012 trigger


@contextmanager
def _locking_transaction(connection: psycopg.Connection) -> Iterator[None]:
    try:
        with connection.transaction():
            connection.execute(f"SET LOCAL lock_timeout = '{LOCK_TIMEOUT}'")
            yield
    except LockNotAvailable as error:
        raise DepartureBusy from error
    except CheckViolation as error:
        # The database compares completion with its own clock; if this server's clock is a few seconds ahead at
        # the trip's end, the answer is the same refusal the rules give, not a server error.
        if error.diag.constraint_name == TRIP_END_GUARD:
            raise EscrowRefused("trip_not_ended") from error
        raise


def _lock(
    connection: psycopg.Connection, booking_id: int, party: str, party_id: int, *, listing_first: bool
) -> tuple[_LockedBooking, Escrow | None]:
    """Locks the booking of `party` (CUSTOMER or OWNER), and first its listing when seats may be released or the
    listing re-checked, then the booking's payment row. Raises BookingNotFound for anyone else's booking."""
    access = (
        "FROM bookings b JOIN trip_listings l ON l.listing_id = b.listing_id "
        f"WHERE b.booking_id = %s AND {party} = %s"
    )
    if listing_first:
        found = connection.execute(f"SELECT b.listing_id {access}", (booking_id, party_id)).fetchone()
        if found is None:
            raise BookingNotFound
        connection.execute("SELECT 1 FROM trip_listings WHERE listing_id = %s FOR NO KEY UPDATE", (found[0],))
    with connection.cursor(row_factory=class_row(_LockedBooking)) as cursor:
        booking = cursor.execute(
            "SELECT b.booking_id, b.user_id, b.listing_id, l.title, b.status, b.departure_at, b.seat_count, "
            "b.created_at, b.cancelled_at "
            f"{access} FOR UPDATE OF b",
            (booking_id, party_id),
        ).fetchone()
    if booking is None:
        raise BookingNotFound
    with connection.cursor(row_factory=class_row(Escrow)) as cursor:
        escrow = cursor.execute(
            f"SELECT {', '.join(ESCROW_FIELDS)} FROM payment_protections WHERE booking_id = %s FOR UPDATE",
            (booking_id,),
        ).fetchone()
    return booking, escrow


def _refuse(refusal: Refusal | None) -> None:
    if refusal is not None:
        raise EscrowRefused(refusal)


def _set_payment(connection: psycopg.Connection, booking_id: int, assignments: str, params: tuple = ()) -> None:
    connection.execute(f"UPDATE payment_protections SET {assignments} WHERE booking_id = %s", (*params, booking_id))


def _set_status(connection: psycopg.Connection, booking_id: int, status: BookingStatus) -> None:
    connection.execute("UPDATE bookings SET status = %s WHERE booking_id = %s", (status, booking_id))


def _expire_if_due(connection: psycopg.Connection, booking: _LockedBooking) -> bool:
    """Stores the expiry of this locked booking if its unpaid hold has run out (its listing is locked first)."""
    if not hold_expired(booking.status, booking.created_at, utc_now()):
        return False
    _expire_holds(connection, "b.booking_id = %s", booking.booking_id)
    booking.status = "cancelled"
    return True


def _cancel(connection: psycopg.Connection, booking: _LockedBooking, escrow: Escrow | None) -> bool:
    """pending/confirmed → cancelled before departure; a held payment is refunded in full and an unpaid one
    cancelled. Returns False if the booking was already cancelled."""
    if booking.status == "cancelled":
        return False
    if booking.status not in CANCELLABLE or booking.departure_at <= utc_now():
        raise CannotCancel
    connection.execute(
        "UPDATE bookings SET status = 'cancelled', cancelled_at = now() WHERE booking_id = %s", (booking.booking_id,)
    )
    if escrow is not None:
        _set_payment(connection, booking.booking_id, "payment_status = %s", (status_after_cancellation(escrow),))
    return True


def cancel_booking(connection: psycopg.Connection, user_id: int, booking_id: int) -> Booking:
    """The customer cancels before departure. Cancelling a cancelled or expired booking changes nothing."""
    with _locking_transaction(connection):
        booking, escrow = _lock(connection, booking_id, CUSTOMER, user_id, listing_first=True)
        expired = _expire_if_due(connection, booking)
        cancelled = _cancel(connection, booking, escrow)
    if cancelled or expired:
        notify_booking(connection, booking_id, "booking_cancelled", to_owner=True)
    return _customer_view(connection, user_id, booking_id)


def cancel_by_owner(connection: psycopg.Connection, owner_id: int, booking_id: int, reason: str) -> int:
    """The boat owner cancels before departure and the customer is notified with the reason. Returns the listing.
    An expired unpaid booking is already released, so nothing more happens to it."""
    with _locking_transaction(connection):
        booking, escrow = _lock(connection, booking_id, OWNER, owner_id, listing_first=True)
        expired = _expire_if_due(connection, booking)
        cancelled = _cancel(connection, booking, escrow)
    if expired:
        _notify_expired(connection, [booking_id])
    if cancelled:
        notify_booking(connection, booking_id, "booking_cancelled", reason=reason)
    return booking.listing_id


def pay_booking(connection: psycopg.Connection, user_id: int, booking_id: int) -> Booking:
    """Simulated payment: pending → held, and the booking pending → confirmed, together. Paying a booking that is
    already paid changes nothing. Paying after the hold has run out is refused, and the expiry is kept."""
    with _locking_transaction(connection):
        booking, escrow = _lock(connection, booking_id, CUSTOMER, user_id, listing_first=True)
        # The refusal is raised after this transaction commits, so the stored expiry is not undone.
        expired = _expire_if_due(connection, booking)
        payment_status = None if escrow is None else escrow.payment_status
        if cancelled_by_expiry(booking.status, payment_status, booking.created_at, booking.cancelled_at):
            raise EscrowRefused("hold_expired")
        if not expired and not (booking.status == "confirmed" and escrow is not None and escrow.status == "held"):
            submitted = connection.execute(
                "SELECT count(*) FROM passenger_info WHERE booking_id = %s", (booking_id,)
            ).fetchone()[0]  # type: ignore[index]
            _refuse(
                pay_refusal(escrow, booking.status, booking.departure_at, submitted >= booking.seat_count, utc_now())
            )
            # The owner, boat or captain may have lost their verification since the booking was made.
            listing = _find_listing(connection, booking.listing_id)
            if listing is None or not listing.bookable:
                raise EscrowRefused("trip_unavailable")
            _set_payment(connection, booking_id, "payment_status = 'held'")
            _set_status(connection, booking_id, "confirmed")
    if expired:
        _notify_expired(connection, [booking_id])
        raise EscrowRefused("hold_expired")
    notify_booking(connection, booking_id, "booking_confirmation")
    return _customer_view(connection, user_id, booking_id)


def trip_suspended(connection: psycopg.Connection, listing_id: int) -> bool:
    """Whether the listing, its owner or its boat is suspended (eligibility.TRIP_SUSPENDED)."""
    row = connection.execute(f"SELECT {TRIP_SUSPENDED} FROM trip_listings l WHERE l.listing_id = %s", (listing_id,))
    return bool(row.fetchone()[0])  # type: ignore[index]


def confirm_by_owner(connection: psycopg.Connection, owner_id: int, booking_id: int) -> int:
    """The boat owner confirms the trip took place. It never releases the payment. Returns the listing.

    The listing is locked first, as administrator suspensions lock it, so a suspension either commits before this
    check or waits for it."""
    with _locking_transaction(connection):
        booking, escrow = _lock(connection, booking_id, OWNER, owner_id, listing_first=True)
        if escrow is None or escrow.owner_confirmed_at is None:
            suspended = trip_suspended(connection, booking.listing_id)
            _refuse(owner_confirm_refusal(escrow, booking.status, utc_now(), suspended))
            _set_payment(connection, booking_id, "owner_confirmed_at = statement_timestamp()")
    return booking.listing_id


def confirm_completion(connection: psycopg.Connection, user_id: int, booking_id: int) -> Booking:
    """The customer confirms the trip after the owner did: held → released, and the booking → completed. This is the
    only way a payment is released; it is refused while the listing, owner or boat is suspended (the listing is
    locked first)."""
    with _locking_transaction(connection):
        booking, escrow = _lock(connection, booking_id, CUSTOMER, user_id, listing_first=True)
        if escrow is None or escrow.status != "released":
            suspended = trip_suspended(connection, booking.listing_id)
            _refuse(customer_confirm_refusal(escrow, booking.status, utc_now(), suspended))
            _set_payment(
                connection, booking_id, "customer_confirmed_at = statement_timestamp(), release_status = 'released'"
            )
            _set_status(connection, booking_id, "completed")
    notify_booking(connection, booking_id, "rating_request")
    return _customer_view(connection, user_id, booking_id)


def dispute_completion(connection: psycopg.Connection, user_id: int, booking_id: int, reason: str) -> Booking:
    """The customer disputes the trip: the payment stays held for review and can no longer be released."""
    with _locking_transaction(connection):
        booking, escrow = _lock(connection, booking_id, CUSTOMER, user_id, listing_first=False)
        if escrow is None or escrow.disputed_at is None:
            _refuse(dispute_refusal(escrow, booking.status, utc_now()))
            _set_payment(connection, booking_id, "disputed_at = statement_timestamp(), dispute_reason = %s", (reason,))
    return _customer_view(connection, user_id, booking_id)
