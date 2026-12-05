from datetime import time
from decimal import Decimal
from typing import Any, Literal

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, Field, computed_field, model_validator

from app.eligibility import PUBLIC_LISTINGS, VISIBLE_TO_CUSTOMERS

TripType = Literal["leisure_cruise", "fishing", "diving", "water_sports", "sea_transport"]
BookingType = Literal["shared", "full_charter"]
Amenity = Literal[
    "meals", "drinks", "snacks", "fishing_equipment", "snorkeling_equipment", "shaded_seating", "toilet", "audio_system"
]


class TripSummary(BaseModel):
    id: int
    title: str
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
    boat_details: str | None
    amenities: list[Amenity] = Field(description="Available on board as stated by the operator; not included extras")
    operator_name: str
    operator_name_en: str | None
    operator_rating_average: Decimal | None = Field(
        description="Average stars (1-5) over the operator's rated completed trips, on all their listings; null if none"
    )
    operator_rating_count: int
    marina_id: int | None
    marina_maps_url: str | None


SUMMARY_COLUMNS = """
    l.listing_id AS id, l.title, l.trip_type, l.booking_type, l.price AS price_sar, l.capacity,
    lm.marina_name, lm.marina_name_en,
    l.start_time, l.end_time, l.cover_image, l.is_showcase
"""

# Fixed SQL fragments, one per filter. Only the parameter values come from the request.
SEARCH_CONDITIONS: dict[str, str] = {
    # strpos avoids LIKE, so % and _ typed by the user match literally.
    "q": """(
        strpos(lower(l.title), lower(%(q)s)) > 0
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
    FROM {PUBLIC_LISTINGS}
    WHERE {VISIBLE_TO_CUSTOMERS}
"""
MARINAS = f"""
    SELECT DISTINCT ON (lm.marina_name) lm.marina_name AS name, lm.marina_name_en AS name_en
    FROM {PUBLIC_LISTINGS}
    WHERE {VISIBLE_TO_CUSTOMERS}
    ORDER BY lm.marina_name, lm.marina_name_en NULLS LAST
"""

GET_TRIP = f"""
    SELECT {SUMMARY_COLUMNS},
        l.description, l.boat_details, l.amenities, lm.marina_id, lm.marina_maps_url,
        o.business_name AS operator_name, o.business_name_en AS operator_name_en,
        owner_rating.operator_rating_average, owner_rating.operator_rating_count
    FROM {PUBLIC_LISTINGS}
    JOIN boat_owners o ON o.owner_id = l.owner_id
    CROSS JOIN LATERAL (
        -- Issue #12: the owner's reputation from every rated completed booking of any of their listings.
        SELECT round(avg(r.rating), 1) AS operator_rating_average, count(*)::int AS operator_rating_count
        FROM rating_reviews r
        JOIN bookings rb ON rb.booking_id = r.booking_id AND rb.status = 'completed'
        JOIN trip_listings rl ON rl.listing_id = rb.listing_id
        WHERE rl.owner_id = l.owner_id
    ) owner_rating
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
        FROM {PUBLIC_LISTINGS}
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
