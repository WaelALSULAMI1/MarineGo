from datetime import date
from decimal import Decimal
from typing import Annotated

import psycopg
from fastapi import APIRouter, Depends, HTTPException, Path, Query, status
from pydantic import ValidationError

from app import bookings, trips
from app.booking_strategies import BookingRuleError
from app.database import get_connection
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.trips import BookingType, TripDetail, TripFilterOptions, TripSearch, TripSummary, TripType
from app.weather import (
    InvalidWeatherDate,
    TimeWindowComparison,
    WeatherAssessment,
    WeatherAssessmentService,
    get_weather_service,
)

BIGINT_MAX = 9_223_372_036_854_775_807

router = APIRouter(
    prefix="/trips",
    tags=["trips"],
    responses={
        **VALIDATION_ERROR_RESPONSES,
        status.HTTP_503_SERVICE_UNAVAILABLE: {"model": ErrorResponse, "description": "Database unavailable"},
    },
)

Connection = Annotated[psycopg.Connection, Depends(get_connection)]
WeatherService = Annotated[WeatherAssessmentService, Depends(get_weather_service)]
TripId = Annotated[int, Path(gt=0, le=BIGINT_MAX)]
WeatherDate = Annotated[
    date, Query(alias="date", description="Departure date in Saudi time, from today to the end of the booking window")
]
Price = Annotated[Decimal | None, Query(ge=0, le=Decimal("99999999.99"), max_digits=10, decimal_places=2)]

TRIP_NOT_FOUND = "Trip not found"
NOT_BOOKABLE = "This trip cannot be booked"


@router.get("")
def list_trips(
    connection: Connection,
    q: Annotated[str | None, Query(max_length=100, description="Words in the trip title or marina")] = None,
    marina: Annotated[str | None, Query(max_length=150)] = None,
    trip_type: TripType | None = None,
    booking_type: BookingType | None = None,
    min_price: Price = None,
    max_price: Price = None,
    min_capacity: Annotated[int | None, Query(ge=1, le=500, description="Passengers the boat must take")] = None,
) -> list[TripSummary]:
    """Approved trips customers can see, optionally filtered. Without parameters, every visible trip."""
    try:
        search = TripSearch(
            q=q.strip() if q else None,
            marina=marina,
            trip_type=trip_type,
            booking_type=booking_type,
            min_price=min_price,
            max_price=max_price,
            min_capacity=min_capacity,
        )
    except ValidationError as error:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "min_price must not be greater than max_price") from error
    return trips.list_trips(connection, search)


@router.get("/filters")
def read_filter_options(connection: Connection) -> TripFilterOptions:
    """Marinas, price range and largest capacity among the visible trips, for the browse filters."""
    return trips.filter_options(connection)


@router.get(
    "/{trip_id}",
    responses={status.HTTP_404_NOT_FOUND: {"model": ErrorResponse, "description": TRIP_NOT_FOUND}},
)
def get_trip(trip_id: TripId, connection: Connection) -> TripDetail:
    trip = trips.get_trip(connection, trip_id)
    if trip is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=TRIP_NOT_FOUND)
    return trip


@router.get(
    "/{trip_id}/availability",
    responses={
        status.HTTP_404_NOT_FOUND: {"model": ErrorResponse, "description": TRIP_NOT_FOUND},
        status.HTTP_409_CONFLICT: {"model": ErrorResponse, "description": NOT_BOOKABLE},
    },
)
def read_availability(
    trip_id: TripId,
    connection: Connection,
    departure_date: Annotated[
        date | None, Query(alias="date", description="Departure date in Saudi time; defaults to the first bookable day")
    ] = None,
    seats: Annotated[int | None, Query(ge=1, le=500, description="Party size to price")] = None,
) -> bookings.DepartureAvailability:
    """Seats left on one departure and, with `seats`, the price. Informative only: booking checks again."""
    try:
        return bookings.get_availability(connection, trip_id, departure_date, seats)
    except bookings.TripNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, TRIP_NOT_FOUND) from error
    except bookings.TripNotBookable as error:
        raise HTTPException(status.HTTP_409_CONFLICT, NOT_BOOKABLE) from error
    except BookingRuleError as error:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, str(error)) from error


@router.get(
    "/{trip_id}/weather",
    responses={status.HTTP_404_NOT_FOUND: {"model": ErrorResponse, "description": TRIP_NOT_FOUND}},
)
def read_weather(
    trip_id: TripId, departure_date: WeatherDate, connection: Connection, service: WeatherService
) -> WeatherAssessment:
    """Forecast weather risk from departure to return on the chosen date. Decision support only.

    An unknown marina location, a date beyond the forecast or an unreachable provider is still a 200 response, with
    `overall_risk` UNKNOWN and the reason in `status`; `retryable` says whether trying again later may help.
    """
    try:
        return service.assess_trip(connection, trip_id, departure_date)
    except bookings.TripNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, TRIP_NOT_FOUND) from error
    except InvalidWeatherDate as error:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, str(error)) from error


@router.get(
    "/{trip_id}/weather/windows",
    responses={status.HTTP_404_NOT_FOUND: {"model": ErrorResponse, "description": TRIP_NOT_FOUND}},
)
def read_weather_windows(
    trip_id: TripId, departure_date: WeatherDate, connection: Connection, service: WeatherService
) -> TimeWindowComparison:
    """Morning, afternoon and evening forecast risk on the chosen date. Weather insight, not booking availability."""
    try:
        return service.compare_time_windows(connection, trip_id, departure_date)
    except bookings.TripNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, TRIP_NOT_FOUND) from error
    except InvalidWeatherDate as error:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, str(error)) from error
