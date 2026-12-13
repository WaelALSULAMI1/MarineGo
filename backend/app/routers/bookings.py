from collections.abc import Callable
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Path, Response, status

from app import bookings, passengers
from app.auth import ROLE_ERROR_RESPONSES, Connection, require_role
from app.booking_strategies import BookingRuleError, DepartureUnavailable
from app.bookings import Booking, BookingRequest, RatingRequest, Reason
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.escrow import REFUSALS, EscrowRefused
from app.passengers import BookingPassengers, PassengerListUpdate
from app.routers.trips import BIGINT_MAX
from app.users import UserAccount

router = APIRouter(
    prefix="/bookings",
    tags=["bookings"],
    responses={**ROLE_ERROR_RESPONSES, **VALIDATION_ERROR_RESPONSES},
)

# Only customers book. Owners and administrators get 403 here, whatever else they may do.
Customer = Annotated[UserAccount, Depends(require_role("customer"))]
BookingId = Annotated[int, Path(gt=0, le=BIGINT_MAX)]

BOOKING_NOT_FOUND = "Booking not found"
TRIP_NOT_FOUND = "Trip not found"
NOT_BOOKABLE = "This trip cannot be booked"
TYPE_MISMATCH = "This trip is not sold with that booking type"
REQUEST_REUSED = "This request ID was already used for a different booking"
BUSY = "This departure is busy right now. Please try again."
CANNOT_CANCEL = "Only upcoming pending or confirmed bookings can be cancelled"
PASSENGERS_LOCKED = "Passenger details can only be changed for upcoming bookings that are not cancelled"
OUTDATED_LIST = "The passenger details were changed elsewhere. Reload them and try again."
PASSENGERS_REQUIRED = "A paid booking must keep a passenger for every seat"
UNKNOWN_PASSENGER = "A passenger in the list does not belong to this booking"
DUPLICATE_ID = "Each passenger needs a different ID number"
LIST_BUSY = "This booking is busy right now. Please try again."
UNAVAILABLE_DETAILS = {
    "sold_out": "This departure is sold out",
    "not_enough_seats": "Not enough seats are left on this departure",
    "chartered": "This departure has been chartered",
    "has_shared_bookings": "This departure already has passengers and cannot be chartered",
}


def _error(code: int, description: str) -> dict[int | str, dict[str, object]]:
    return {code: {"model": ErrorResponse, "description": description}}


def unavailable_detail(error: DepartureUnavailable) -> str:
    return UNAVAILABLE_DETAILS[error.availability.reason or "not_enough_seats"]


@router.post(
    "",
    status_code=status.HTTP_201_CREATED,
    responses={
        status.HTTP_200_OK: {"model": Booking, "description": "The same request was sent before; nothing new booked"},
        **_error(status.HTTP_404_NOT_FOUND, TRIP_NOT_FOUND),
        **_error(status.HTTP_409_CONFLICT, "Departure unavailable, trip not bookable or request ID reused"),
        **_error(status.HTTP_503_SERVICE_UNAVAILABLE, BUSY),
    },
)
def create_booking(request: BookingRequest, customer: Customer, connection: Connection, response: Response) -> Booking:
    """Books a departure. Seats are reserved at once in `pending` status; no payment is taken.

    The server sets the price and status. Sending the same `request_id` again returns the first booking (200)."""
    try:
        booking, created = bookings.create_booking(connection, customer.user_id, request)
    except bookings.TripNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, TRIP_NOT_FOUND) from error
    except bookings.TripNotBookable as error:
        raise HTTPException(status.HTTP_409_CONFLICT, NOT_BOOKABLE) from error
    except bookings.BookingTypeMismatch as error:
        raise HTTPException(status.HTTP_409_CONFLICT, TYPE_MISMATCH) from error
    except bookings.RequestReused as error:
        raise HTTPException(status.HTTP_409_CONFLICT, REQUEST_REUSED) from error
    except DepartureUnavailable as error:
        raise HTTPException(status.HTTP_409_CONFLICT, unavailable_detail(error)) from error
    except BookingRuleError as error:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, str(error)) from error
    except bookings.DepartureBusy as error:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, BUSY) from error
    if not created:
        response.status_code = status.HTTP_200_OK
    return booking


@router.get("")
def list_bookings(customer: Customer, connection: Connection) -> list[Booking]:
    """The customer's own bookings, latest departure first."""
    return bookings.list_bookings(connection, customer.user_id)


@router.get("/{booking_id}", responses=_error(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND))
def read_booking(booking_id: BookingId, customer: Customer, connection: Connection) -> Booking:
    """Another customer's booking is reported as not found, so its existence is not revealed."""
    booking = bookings.get_booking(connection, customer.user_id, booking_id)
    if booking is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND)
    return booking


@router.post(
    "/{booking_id}/cancel",
    responses={
        **_error(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND),
        **_error(status.HTTP_409_CONFLICT, CANNOT_CANCEL),
        **_error(status.HTTP_503_SERVICE_UNAVAILABLE, BUSY),
    },
)
def cancel_booking(booking_id: BookingId, customer: Customer, connection: Connection) -> Booking:
    """Cancels an upcoming booking and releases its seats. Cancelling again returns the cancelled booking."""
    try:
        return bookings.cancel_booking(connection, customer.user_id, booking_id)
    except bookings.BookingNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND) from error
    except bookings.CannotCancel as error:
        raise HTTPException(status.HTTP_409_CONFLICT, CANNOT_CANCEL) from error
    except bookings.DepartureBusy as error:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, BUSY) from error


# --- Simulated payment protection (Issue #11) -----------------------------------------------------
# Prototype only: no money moves. The client names an action, never a status.

ESCROW_RESPONSES = {
    **_error(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND),
    **_error(status.HTTP_409_CONFLICT, "The booking or its simulated payment does not allow this action now"),
    **_error(status.HTTP_503_SERVICE_UNAVAILABLE, BUSY),
}


def run_escrow_action(action: Callable[[], Booking]) -> Booking:
    try:
        return action()
    except bookings.BookingNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND) from error
    except EscrowRefused as error:
        raise HTTPException(status.HTTP_409_CONFLICT, str(error)) from error
    except bookings.DepartureBusy as error:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, BUSY) from error


@router.post("/{booking_id}/pay", responses=ESCROW_RESPONSES)
def pay_booking(booking_id: BookingId, customer: Customer, connection: Connection) -> Booking:
    """Simulated payment: once every passenger's details are saved, the payment is held and the booking confirmed.
    Nothing is charged. Paying again returns the confirmed booking."""
    return run_escrow_action(lambda: bookings.pay_booking(connection, customer.user_id, booking_id))


@router.post("/{booking_id}/confirm-completion", responses=ESCROW_RESPONSES)
def confirm_completion(booking_id: BookingId, customer: Customer, connection: Connection) -> Booking:
    """After the trip's scheduled end and the boat owner's confirmation, the customer confirms the trip took place.
    This releases the simulated payment and completes the booking."""
    return run_escrow_action(lambda: bookings.confirm_completion(connection, customer.user_id, booking_id))


@router.post("/{booking_id}/dispute", responses=ESCROW_RESPONSES)
def dispute_completion(booking_id: BookingId, body: Reason, customer: Customer, connection: Connection) -> Booking:
    """After the trip's scheduled end, the customer reports that it did not take place as booked. The simulated
    payment stays held for review: it is neither released nor refunded automatically."""
    return run_escrow_action(lambda: bookings.dispute_completion(connection, customer.user_id, booking_id, body.reason))


@router.post(
    "/{booking_id}/rating",
    status_code=status.HTTP_201_CREATED,
    responses={
        **_error(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND),
        **_error(status.HTTP_409_CONFLICT, "Not completed yet, cancelled, or already rated"),
    },
)
def rate_booking(booking_id: BookingId, body: RatingRequest, customer: Customer, connection: Connection) -> Booking:
    """Issue #12: 1-5 stars for the customer's own completed trip, once. No comment is accepted."""
    try:
        return bookings.rate_booking(connection, customer.user_id, booking_id, body.rating)
    except bookings.BookingNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND) from error
    except bookings.CannotRate as error:
        raise HTTPException(status.HTTP_409_CONFLICT, "Only completed trips can be rated") from error
    except bookings.AlreadyRated as error:
        raise HTTPException(status.HTTP_409_CONFLICT, "This trip is already rated") from error


# --- Passenger details (Issue #9) -----------------------------------------------------------------
# Only the booking's own customer can read or change its passengers. Owners see names through their manifest
# (/owner/listings/{id}/manifest); administrators have no passenger access.


@router.get("/{booking_id}/passengers", responses=_error(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND))
def read_passengers(booking_id: BookingId, customer: Customer, connection: Connection) -> BookingPassengers:
    """The booking's passenger list, how many are still missing, and whether it can still change."""
    try:
        return passengers.get_passengers(connection, customer.user_id, booking_id)
    except passengers.BookingNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND) from error


@router.put(
    "/{booking_id}/passengers",
    responses={
        **_error(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND),
        **_error(
            status.HTTP_409_CONFLICT,
            "Booking cancelled, completed or departed, the list changed elsewhere, or a paid booking would lose "
            "a passenger",
        ),
        **_error(status.HTTP_503_SERVICE_UNAVAILABLE, LIST_BUSY),
    },
)
def save_passengers(
    booking_id: BookingId, body: PassengerListUpdate, customer: Customer, connection: Connection
) -> BookingPassengers:
    """Saves the whole passenger list. It may be partial, but never longer than the booking's seats.

    Entries with an `id` update that passenger, entries without one are added, and passengers left out are
    removed. Seats, price and status never change."""
    try:
        return passengers.save_passengers(connection, customer.user_id, booking_id, body)
    except passengers.BookingNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND) from error
    except passengers.PassengersLocked as error:
        raise HTTPException(status.HTTP_409_CONFLICT, PASSENGERS_LOCKED) from error
    except passengers.HoldExpired as error:
        raise HTTPException(status.HTTP_409_CONFLICT, REFUSALS["hold_expired"]) from error
    except passengers.OutdatedList as error:
        raise HTTPException(status.HTTP_409_CONFLICT, OUTDATED_LIST) from error
    except passengers.PassengersRequired as error:
        raise HTTPException(status.HTTP_409_CONFLICT, PASSENGERS_REQUIRED) from error
    except passengers.TooManyPassengers as error:
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_CONTENT, f"This booking has room for {error.seat_count} passengers"
        ) from error
    except passengers.UnknownPassenger as error:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, UNKNOWN_PASSENGER) from error
    except passengers.DuplicateIdNumber as error:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, DUPLICATE_ID) from error
    except passengers.ListBusy as error:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, LIST_BUSY) from error
