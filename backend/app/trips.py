from datetime import time
from decimal import Decimal
from typing import Literal

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, computed_field

TripType = Literal["leisure_cruise", "fishing", "diving", "water_sports", "sea_transport"]
BookingType = Literal["shared", "full_charter"]


class TripSummary(BaseModel):
    id: int
    title: str
    title_en: str | None
    trip_type: TripType
    booking_type: BookingType | None
    price_sar: Decimal
    capacity: int
    marina_name: str
    marina_name_en: str | None
    start_time: time
    end_time: time
    cover_image: str | None
    is_showcase: bool

    @computed_field
    @property
    def duration_minutes(self) -> int:
        start = self.start_time.hour * 60 + self.start_time.minute
        end = self.end_time.hour * 60 + self.end_time.minute
        return end - start


class TripDetail(TripSummary):
    description: str | None
    description_en: str | None
    boat_details: str | None
    operator_name: str
    operator_name_en: str | None
    marina_maps_url: str | None


SUMMARY_COLUMNS = """
    l.listing_id AS id, l.title, l.title_en, l.trip_type, l.booking_type, l.price AS price_sar, l.capacity,
    l.marina_location AS marina_name, l.marina_location_en AS marina_name_en,
    l.start_time, l.end_time, l.cover_image, l.is_showcase
"""
VISIBLE_TO_CUSTOMERS = "l.status = 'approved' AND l.start_time IS NOT NULL"

LIST_TRIPS = f"""
    SELECT {SUMMARY_COLUMNS}
    FROM trip_listings l
    WHERE {VISIBLE_TO_CUSTOMERS}
    ORDER BY l.listing_id
"""

GET_TRIP = f"""
    SELECT {SUMMARY_COLUMNS},
        l.description, l.description_en, l.boat_details, l.marina_maps_url,
        o.business_name AS operator_name, o.business_name_en AS operator_name_en
    FROM trip_listings l
    JOIN boat_owners o ON o.owner_id = l.owner_id
    WHERE l.listing_id = %s AND {VISIBLE_TO_CUSTOMERS}
"""


def list_trips(connection: psycopg.Connection) -> list[TripSummary]:
    with connection.cursor(row_factory=class_row(TripSummary)) as cursor:
        return cursor.execute(LIST_TRIPS).fetchall()


def get_trip(connection: psycopg.Connection, trip_id: int) -> TripDetail | None:
    with connection.cursor(row_factory=class_row(TripDetail)) as cursor:
        return cursor.execute(GET_TRIP, (trip_id,)).fetchone()
