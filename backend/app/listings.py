"""Boat owners' own listings: input validation, lifecycle rules and SQL.

Every query is scoped by the owner's `owner_id`, which comes from the verified account, never from the request.
An owner publishes a listing directly once the shared eligibility rule (app/eligibility.py) is met: a verified
account, a verified boat and captain and complete details. Administrators no longer approve each listing; they
can suspend one.
"""

from datetime import datetime, time
from decimal import Decimal
from typing import Any, Literal, Self

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, ConfigDict, Field, computed_field, field_validator, model_validator

from app import bookings, fleet, marinas
from app.bookings import BIGINT_MAX
from app.documents import storage_keys_for_listing
from app.eligibility import ELIGIBILITY, Blocker
from app.trips import Amenity, BookingType, TripType
from app.users import ListingStatus, clean_text

ListingAction = Literal["edit", "publish", "unpublish", "archive", "restore", "delete"]
StatusAction = Literal["unpublish", "archive", "restore"]

# Licensed photos bundled with the app (docs/image-sources.md). Owners may pick one as an illustrative cover.
CoverImage = Literal[
    "leisure_sunset_sailboat.jpg",
    "leisure_yacht_marina.jpg",
    "fishing_trawler_open_sea.jpg",
    "fishing_boat_offshore.jpg",
    "diving_boats_island.jpg",
    "diving_reef_yacht.jpg",
]

TITLE_LENGTH = (3, 120)
DESCRIPTION_LENGTH = (20, 2000)
BOAT_DETAILS_LENGTH = (3, 500)
PRICE_MAX = Decimal("100000")
CAPACITY_MAX = 500
DURATION_MINUTES = (30, 720)

EDITABLE: tuple[ListingStatus, ...] = ("draft",)
DELETABLE: tuple[ListingStatus, ...] = ("draft",)
# Suspended listings change only through an administrator, so archiving cannot be used to leave a suspension.
TRANSITIONS: dict[StatusAction, tuple[tuple[ListingStatus, ...], ListingStatus]] = {
    "unpublish": (("published",), "draft"),
    "archive": (("draft", "published"), "archived"),
    "restore": (("archived",), "draft"),
}


class NotPublishable(Exception):
    def __init__(self, blockers: list[Blocker]) -> None:
        super().__init__(", ".join(blockers))
        self.blockers = blockers


class BookedListingChange(Exception):
    """409: upcoming bookings depend on the departure and return times, booking type and marina, and on the seats
    they reserved, so the edit would change what those customers booked."""


def minutes_between(start: time, end: time) -> int:
    return (end.hour * 60 + end.minute) - (start.hour * 60 + start.minute)


class ListingInput(BaseModel):
    """Everything an owner enters for a listing. Used unchanged for creating and for editing."""

    model_config = ConfigDict(extra="forbid")

    title: str = Field(description="Arabic, English or both, as the owner writes it")
    description: str = Field(description="Arabic, English or both, as the owner writes it")
    boat_details: str | None = None
    trip_type: TripType
    booking_type: BookingType
    price_sar: Decimal = Field(gt=0, le=PRICE_MAX, max_digits=10, decimal_places=2, allow_inf_nan=False)
    capacity: int = Field(ge=1, le=CAPACITY_MAX, strict=True)
    marina_id: int = Field(gt=0, le=BIGINT_MAX, strict=True, description="An active marina from `GET /owner/marinas`")
    boat_id: int | None = Field(default=None, gt=0, le=BIGINT_MAX, strict=True, description="One of the owner's boats")
    captain_id: int | None = Field(
        default=None, gt=0, le=BIGINT_MAX, strict=True, description="One of the owner's captains"
    )
    start_time: time = Field(description="Usual departure time, Saudi Arabia local time")
    end_time: time = Field(description="Usual return time on the same day")
    cover_image: CoverImage | None = None

    amenities: list[Amenity] = Field(default=[], description="What is available on board; not a price change")

    @field_validator("boat_details", mode="before")
    @classmethod
    def blank_optional_is_none(cls, value: Any) -> Any:
        return None if isinstance(value, str) and not value.strip() else value

    @field_validator("title")
    @classmethod
    def valid_title(cls, value: str) -> str:
        return clean_text(value, *TITLE_LENGTH)

    @field_validator("description")
    @classmethod
    def valid_description(cls, value: str) -> str:
        return clean_text(value, *DESCRIPTION_LENGTH, multiline=True)

    @field_validator("amenities")
    @classmethod
    def distinct_amenities(cls, value: list[Amenity]) -> list[Amenity]:
        return list(dict.fromkeys(value))

    @field_validator("boat_details")
    @classmethod
    def valid_boat_details(cls, value: str | None) -> str | None:
        return None if value is None else clean_text(value, *BOAT_DETAILS_LENGTH, multiline=True)

    @field_validator("start_time", "end_time")
    @classmethod
    def whole_minutes_local_time(cls, value: time) -> time:
        if value.tzinfo is not None:
            raise ValueError("must be a local time without a time zone")
        if value.second or value.microsecond:
            raise ValueError("must be given in whole minutes")
        return value

    @model_validator(mode="after")
    def reasonable_duration(self) -> Self:
        minutes = minutes_between(self.start_time, self.end_time)
        if minutes <= 0:
            raise ValueError("end_time must be later than start_time on the same day")
        low, high = DURATION_MINUTES
        if not low <= minutes <= high:
            raise ValueError(f"the trip must last between {low} minutes and {high // 60} hours")
        return self


class OwnerListing(BaseModel):
    id: int
    title: str
    description: str | None
    boat_details: str | None
    amenities: list[Amenity]
    trip_type: TripType
    booking_type: BookingType | None
    price_sar: Decimal
    capacity: int
    marina_id: int | None = Field(description="Registered marina; null for a listing typed before the registry.")
    marina_name: str
    marina_name_en: str | None
    marina_maps_url: str | None
    boat_id: int | None
    captain_id: int | None
    start_time: time | None
    end_time: time | None
    cover_image: str | None
    status: ListingStatus
    is_showcase: bool
    moderation_note: str | None = Field(description="Why an administrator suspended the listing.")
    created_at: datetime
    updated_at: datetime
    published_at: datetime | None
    publish_blockers: list[Blocker] = Field(
        description="What must be completed or verified before the listing can be published or booked."
    )

    @computed_field
    @property
    def duration_minutes(self) -> int | None:
        if self.start_time is None or self.end_time is None:
            return None
        return minutes_between(self.start_time, self.end_time)

    @computed_field(description="What the owner may do with the listing now. Showcase listings are read-only.")
    @property
    def allowed_actions(self) -> list[ListingAction]:
        if self.is_showcase:
            return []
        actions: list[ListingAction] = []
        if self.status in EDITABLE:
            actions.append("edit")
        if self.status == "draft" and not self.publish_blockers:
            actions.append("publish")
        actions.extend(action for action, (sources, _) in TRANSITIONS.items() if self.status in sources)
        if self.status in DELETABLE:
            actions.append("delete")
        return actions


SELECT_OWN = f"""
    SELECT l.listing_id AS id, l.title, l.description, l.boat_details, l.amenities, l.trip_type,
        l.booking_type, l.price AS price_sar, l.capacity, lm.marina_id, lm.marina_name, lm.marina_name_en,
        lm.marina_maps_url, l.boat_id, l.captain_id, l.start_time, l.end_time, l.cover_image, l.status,
        l.is_showcase, l.moderation_note, l.created_at, l.updated_at, l.published_at,
        eligibility.blockers AS publish_blockers
    FROM trip_listings l
    JOIN listing_marinas lm ON lm.listing_id = l.listing_id
    {ELIGIBILITY}
    WHERE l.owner_id = %(owner_id)s
"""
OWNED = "listing_id = %(listing_id)s AND owner_id = %(owner_id)s"
WRITABLE = f"{OWNED} AND NOT is_showcase"

INPUT_ASSIGNMENTS = """
    title = %(title)s, description = %(description)s, boat_details = %(boat_details)s, amenities = %(amenities)s,
    trip_type = %(trip_type)s,
    booking_type = %(booking_type)s, price = %(price_sar)s, capacity = %(capacity)s, marina_id = %(marina_id)s,
    marina_location = NULL, marina_location_en = NULL, marina_maps_url = NULL, boat_id = %(boat_id)s,
    captain_id = %(captain_id)s, start_time = %(start_time)s, end_time = %(end_time)s, cover_image = %(cover_image)s
"""


def list_listings(connection: psycopg.Connection, owner_id: int) -> list[OwnerListing]:
    with connection.cursor(row_factory=class_row(OwnerListing)) as cursor:
        return cursor.execute(
            f"{SELECT_OWN} ORDER BY l.updated_at DESC, l.listing_id DESC", {"owner_id": owner_id}
        ).fetchall()


def get_listing(connection: psycopg.Connection, owner_id: int, listing_id: int) -> OwnerListing | None:
    with connection.cursor(row_factory=class_row(OwnerListing)) as cursor:
        return cursor.execute(
            f"{SELECT_OWN} AND l.listing_id = %(listing_id)s", {"owner_id": owner_id, "listing_id": listing_id}
        ).fetchone()


def _write(connection: psycopg.Connection, owner_id: int, query: str, params: dict[str, Any]) -> OwnerListing | None:
    row = connection.execute(query, {**params, "owner_id": owner_id}).fetchone()
    return None if row is None else get_listing(connection, owner_id, row[0])


def _check_references(connection: psycopg.Connection, owner_id: int, data: ListingInput) -> None:
    """Raises UnknownMarina, UnknownBoat or UnknownCaptain for a marina, boat or captain the owner cannot use."""
    marinas.ensure_selectable(connection, data.marina_id)
    fleet.ensure_usable(connection, owner_id, data.boat_id, data.captain_id)


def create_listing(connection: psycopg.Connection, owner_id: int, data: ListingInput) -> OwnerListing:
    """Saves a draft. The boat and captain may still be unverified; publishing checks them."""
    _check_references(connection, owner_id, data)
    listing = _write(
        connection,
        owner_id,
        """
        INSERT INTO trip_listings (
            owner_id, title, description, boat_details, amenities, trip_type, booking_type,
            price, capacity, marina_id, boat_id, captain_id, start_time, end_time, cover_image, status
        )
        VALUES (
            %(owner_id)s, %(title)s, %(description)s, %(boat_details)s, %(amenities)s,
            %(trip_type)s, %(booking_type)s, %(price_sar)s, %(capacity)s, %(marina_id)s, %(boat_id)s,
            %(captain_id)s, %(start_time)s, %(end_time)s, %(cover_image)s, 'draft'
        )
        RETURNING listing_id
        """,
        data.model_dump(),
    )
    assert listing is not None
    return listing


def update_listing(
    connection: psycopg.Connection, owner_id: int, listing_id: int, data: ListingInput
) -> OwnerListing | None:
    """Saves the owner's changes to a draft; returns None for any other status. A published listing must be
    unpublished first, so customers never see a half-edited trip. A listing typed before the marina registry loses
    its typed marina once one is chosen."""
    _check_references(connection, owner_id, data)
    with connection.transaction():
        _check_booked(connection, owner_id, listing_id, data)
        return _write(
            connection,
            owner_id,
            f"""
            UPDATE trip_listings
            SET {INPUT_ASSIGNMENTS}, updated_at = now()
            WHERE {WRITABLE} AND status = ANY(%(editable)s)
            RETURNING listing_id
            """,
            {**data.model_dump(), "listing_id": listing_id, "editable": list(EDITABLE)},
        )


def _check_booked(connection: psycopg.Connection, owner_id: int, listing_id: int, data: ListingInput) -> None:
    """Raises BookedListingChange if the edit would change what upcoming bookings (still holding seats) were made for:
    the schedule, booking type, trip type, marina, boat or captain, an amenity they were offered, or seats they hold.

    Takes the listing lock that bookings take first, so no booking can be made between this check and the update.
    Cancelled bookings, expired unpaid holds and departed trips do not count. Price and text may change (a booking
    keeps the price it was made at), and amenities may be added."""
    current = connection.execute(
        "SELECT start_time, end_time, booking_type, trip_type, marina_id, boat_id, captain_id, amenities "
        "FROM trip_listings "
        "WHERE listing_id = %s AND owner_id = %s AND NOT is_showcase AND status = ANY(%s) FOR NO KEY UPDATE",
        (listing_id, owner_id, list(EDITABLE)),
    ).fetchone()
    if current is None:
        return  # not the owner's editable draft: the update matches no row and the caller explains why
    booked = bookings.most_booked_seats(connection, "l.listing_id", listing_id)
    if booked is None:
        return
    *fixed, amenities = current
    edited = (data.start_time, data.end_time, data.booking_type, data.trip_type, data.marina_id, data.boat_id,
              data.captain_id)
    if edited != tuple(fixed) or not set(amenities) <= set(data.amenities) or data.capacity < booked:
        raise BookedListingChange


def publish(connection: psycopg.Connection, owner_id: int, listing_id: int) -> OwnerListing | None:
    """draft → published when the eligibility rule holds, checked under a lock on the listing.

    Returns None if the owner has no such draft; raises NotPublishable with what is missing.
    """
    with connection.transaction():
        row = connection.execute(
            f"""
            SELECT eligibility.blockers FROM trip_listings l {ELIGIBILITY}
            WHERE l.listing_id = %(listing_id)s AND l.owner_id = %(owner_id)s AND NOT l.is_showcase
                AND l.status = 'draft'
            FOR NO KEY UPDATE OF l
            """,
            {"listing_id": listing_id, "owner_id": owner_id},
        ).fetchone()
        if row is None:
            return None
        if row[0]:
            raise NotPublishable(row[0])
        connection.execute(
            "UPDATE trip_listings SET status = 'published', published_at = now(), updated_at = now() "
            "WHERE listing_id = %s",
            (listing_id,),
        )
    return get_listing(connection, owner_id, listing_id)


def change_status(
    connection: psycopg.Connection, owner_id: int, listing_id: int, action: StatusAction
) -> OwnerListing | None:
    sources, target = TRANSITIONS[action]
    return _write(
        connection,
        owner_id,
        f"""
        UPDATE trip_listings
        SET status = %(target)s, updated_at = now()
        WHERE {WRITABLE} AND status = ANY(%(sources)s)
        RETURNING listing_id
        """,
        {"listing_id": listing_id, "sources": list(sources), "target": target},
    )


def delete_listing(connection: psycopg.Connection, owner_id: int, listing_id: int) -> list[str] | None:
    """Removes a draft for good, with any documents uploaded for it before migration 0010. Raises
    ForeignKeyViolation if bookings refer to it.

    Returns the storage keys of the deleted documents, so the caller can delete the files after the commit,
    or None if nothing was deleted.
    """
    with connection.transaction():
        keys = storage_keys_for_listing(connection, listing_id)
        cursor = connection.execute(
            f"DELETE FROM trip_listings WHERE {WRITABLE} AND status = ANY(%(deletable)s)",
            {"owner_id": owner_id, "listing_id": listing_id, "deletable": list(DELETABLE)},
        )
    return keys if cursor.rowcount == 1 else None
