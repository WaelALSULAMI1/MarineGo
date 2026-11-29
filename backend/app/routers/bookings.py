from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Path, Response, status

from app import bookings
from app.auth import ROLE_ERROR_RESPONSES, Connection, require_role
from app.booking_strategies import BookingRuleError, DepartureUnavailable
from app.bookings import Booking, BookingRequest
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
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
