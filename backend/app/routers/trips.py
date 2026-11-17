from typing import Annotated

import psycopg
from fastapi import APIRouter, Depends, HTTPException, Path, status

from app import trips
from app.database import get_connection
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.trips import TripDetail, TripSummary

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


@router.get("")
def list_trips(connection: Connection) -> list[TripSummary]:
    return trips.list_trips(connection)


@router.get(
    "/{trip_id}",
    responses={status.HTTP_404_NOT_FOUND: {"model": ErrorResponse, "description": "Trip not found"}},
)
def get_trip(
    trip_id: Annotated[int, Path(gt=0, le=BIGINT_MAX)],
    connection: Connection,
) -> TripDetail:
    trip = trips.get_trip(connection, trip_id)
    if trip is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Trip not found")
    return trip
