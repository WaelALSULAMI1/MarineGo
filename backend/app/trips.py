from datetime import time
from decimal import Decimal
from typing import Any, Literal

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, computed_field, model_validator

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

    @computed_field
    @property
    def is_bookable(self) -> bool:
        """Showcase trips are shown but never booked; listings without a booking type cannot be priced."""
        return not self.is_showcase and self.booking_type is not None


class TripSearch(BaseModel):
    """Optional filters of `GET /trips`. Every value is passed to PostgreSQL as a query parameter."""

    q: str | None = None
    marina: str | None = None
    trip_type: TripType | None = None
    booking_type: BookingType | None = None
    min_price: Decimal | None = None
    max_price: Decimal | None = None
    min_capacity: int | None = None

    @model_validator(mode="after")
    def price_range_in_order(self) -> "TripSearch":
        if self.min_price is not None and self.max_price is not None and self.min_price > self.max_price:
            raise ValueError("min_price must not be greater than max_price")
        return self


class MarinaOption(BaseModel):
    name: str
    name_en: str | None


class TripFilterOptions(BaseModel):
    """What the browse filters can offer, taken from the trips customers can currently see."""

    marinas: list[MarinaOption]
    trip_types: list[TripType]
    min_price_sar: Decimal | None
    max_price_sar: Decimal | None
    max_capacity: int | None


class TripDetail(TripSummary):
    description: str | None
    description_en: str | None
    boat_details: str | None
    operator_name: str
    operator_name_en: str | None
    marina_id: int | None
    marina_maps_url: str | None


SUMMARY_COLUMNS = """
    l.listing_id AS id, l.title, l.title_en, l.trip_type, l.booking_type, l.price AS price_sar, l.capacity,
    lm.marina_name, lm.marina_name_en,
    l.start_time, l.end_time, l.cover_image, l.is_showcase
"""
VISIBLE_TO_CUSTOMERS = "l.status = 'approved' AND l.start_time IS NOT NULL"
LISTINGS = "trip_listings l JOIN listing_marinas lm ON lm.listing_id = l.listing_id"

# Fixed SQL fragments, one per filter. Only the parameter values come from the request.
SEARCH_CONDITIONS: dict[str, str] = {
    # strpos avoids LIKE, so % and _ typed by the user match literally.
    "q": """(
        strpos(lower(l.title), lower(%(q)s)) > 0
        OR strpos(lower(coalesce(l.title_en, '')), lower(%(q)s)) > 0
        OR strpos(lower(lm.marina_name), lower(%(q)s)) > 0
        OR strpos(lower(coalesce(lm.marina_name_en, '')), lower(%(q)s)) > 0
    )""",
    "marina": "(lm.marina_name = %(marina)s OR lm.marina_name_en = %(marina)s)",
    "trip_type": "l.trip_type = %(trip_type)s",
    "booking_type": "l.booking_type = %(booking_type)s",
    "min_price": "l.price >= %(min_price)s",
    "max_price": "l.price <= %(max_price)s",
    "min_capacity": "l.capacity >= %(min_capacity)s",
}

FILTER_OPTIONS = f"""
    SELECT min(l.price), max(l.price), max(l.capacity),
        coalesce(array_agg(DISTINCT l.trip_type ORDER BY l.trip_type), '{{}}')
    FROM trip_listings l
    WHERE {VISIBLE_TO_CUSTOMERS}
"""
MARINAS = f"""
    SELECT DISTINCT ON (lm.marina_name) lm.marina_name AS name, lm.marina_name_en AS name_en
    FROM {LISTINGS}
    WHERE {VISIBLE_TO_CUSTOMERS}
    ORDER BY lm.marina_name, lm.marina_name_en NULLS LAST
"""

GET_TRIP = f"""
    SELECT {SUMMARY_COLUMNS},
        l.description, l.description_en, l.boat_details, lm.marina_id, lm.marina_maps_url,
        o.business_name AS operator_name, o.business_name_en AS operator_name_en
    FROM {LISTINGS}
    JOIN boat_owners o ON o.owner_id = l.owner_id
    WHERE l.listing_id = %s AND {VISIBLE_TO_CUSTOMERS}
"""


def list_trips(connection: psycopg.Connection, search: TripSearch | None = None) -> list[TripSummary]:
    params: dict[str, Any] = {}
    conditions = [VISIBLE_TO_CUSTOMERS]
    for name, value in (search or TripSearch()).model_dump().items():
        if value is not None and value != "":
            conditions.append(SEARCH_CONDITIONS[name])
            params[name] = value
    # Bookable trips first, so showcase content never pushes real inventory down the list.
    query = f"""
        SELECT {SUMMARY_COLUMNS}
        FROM {LISTINGS}
        WHERE {" AND ".join(conditions)}
        ORDER BY l.is_showcase, l.listing_id
    """
    with connection.cursor(row_factory=class_row(TripSummary)) as cursor:
        return cursor.execute(query, params).fetchall()


def filter_options(connection: psycopg.Connection) -> TripFilterOptions:
    row = connection.execute(FILTER_OPTIONS).fetchone()
    assert row is not None
    with connection.cursor(row_factory=class_row(MarinaOption)) as cursor:
        marinas = cursor.execute(MARINAS).fetchall()
    return TripFilterOptions(
        marinas=marinas, trip_types=row[3], min_price_sar=row[0], max_price_sar=row[1], max_capacity=row[2]
    )


def get_trip(connection: psycopg.Connection, trip_id: int) -> TripDetail | None:
    with connection.cursor(row_factory=class_row(TripDetail)) as cursor:
        return cursor.execute(GET_TRIP, (trip_id,)).fetchone()
