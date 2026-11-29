"""Boat owners' own listings: input validation, lifecycle rules and SQL.

Every query is scoped by the owner's `owner_id`, which comes from the verified account, never from
the request. Owners can move a listing between draft, pending review and archived; approving or
rejecting a listing is reserved for administrators (Issue #7).
"""

import re
import unicodedata
from datetime import datetime, time
from decimal import Decimal
from typing import Any, Literal, Self

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, ConfigDict, Field, computed_field, field_validator, model_validator

from app.documents import REQUIRED_DOCUMENT_TYPES, USABLE, DocumentType, storage_keys_for_listing
from app.trips import BookingType, TripType
from app.users import ListingStatus

ListingAction = Literal["edit", "submit", "withdraw", "archive", "restore", "delete"]
StatusAction = Literal["submit", "withdraw", "archive", "restore"]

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
MARINA_LENGTH = (3, 150)
PRICE_MAX = Decimal("100000")
CAPACITY_MAX = 500
DURATION_MINUTES = (30, 720)
MAPS_URL_PATTERN = re.compile(r"^https://maps\.app\.goo\.gl/[A-Za-z0-9]+(\?[A-Za-z0-9_=&-]+)?$")

# Bidirectional embedding, override and isolate characters can make text display differently from what is stored.
_BIDI_CONTROLS = {chr(code) for code in (0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069)}

EDITABLE: tuple[ListingStatus, ...] = ("draft", "rejected")
DELETABLE: tuple[ListingStatus, ...] = ("draft",)
TRANSITIONS: dict[StatusAction, tuple[tuple[ListingStatus, ...], ListingStatus]] = {
    "submit": (("draft", "rejected"), "pending_review"),
    "withdraw": (("pending_review",), "draft"),
    "archive": (("draft", "pending_review", "approved", "rejected"), "archived"),
    "restore": (("archived",), "draft"),
}


def clean_text(value: str, min_length: int, max_length: int, *, multiline: bool = False) -> str:
    """Trims and collapses whitespace (keeping single line breaks in multi-line text) and checks the content.

    The same rules are applied in the app (mobile/lib/services/listing_validators.dart).
    """
    if multiline:
        lines = [" ".join(line.split()) for line in value.strip().splitlines()]
        text = re.sub(r"\n{3,}", "\n\n", "\n".join(lines))
    else:
        text = " ".join(value.split())
    if not min_length <= len(text) <= max_length:
        raise ValueError(f"must be between {min_length} and {max_length} characters")
    if not any(character.isalpha() for character in text):
        raise ValueError("must contain letters")
    for character in text:
        if character in _BIDI_CONTROLS or (unicodedata.category(character) == "Cc" and character != "\n"):
            raise ValueError("contains characters that are not allowed")
    return text


def minutes_between(start: time, end: time) -> int:
    return (end.hour * 60 + end.minute) - (start.hour * 60 + start.minute)


class ListingInput(BaseModel):
    """Everything an owner enters for a listing. Used unchanged for creating and for editing."""

    model_config = ConfigDict(extra="forbid")

    title: str
    title_en: str | None = None
    description: str
    description_en: str | None = None
    boat_details: str | None = None
    trip_type: TripType
    booking_type: BookingType
    price_sar: Decimal = Field(gt=0, le=PRICE_MAX, max_digits=10, decimal_places=2, allow_inf_nan=False)
    capacity: int = Field(ge=1, le=CAPACITY_MAX, strict=True)
    marina_name: str
    marina_name_en: str | None = None
    marina_maps_url: str | None = None
    start_time: time = Field(description="Usual departure time, Saudi Arabia local time")
    end_time: time = Field(description="Usual return time on the same day")
    cover_image: CoverImage | None = None

    @field_validator("title_en", "description_en", "boat_details", "marina_name_en", "marina_maps_url", mode="before")
    @classmethod
    def blank_optional_is_none(cls, value: Any) -> Any:
        return None if isinstance(value, str) and not value.strip() else value

    @field_validator("title", "title_en")
    @classmethod
    def valid_title(cls, value: str | None) -> str | None:
        return None if value is None else clean_text(value, *TITLE_LENGTH)

    @field_validator("description", "description_en")
    @classmethod
    def valid_description(cls, value: str | None) -> str | None:
        return None if value is None else clean_text(value, *DESCRIPTION_LENGTH, multiline=True)

    @field_validator("boat_details")
    @classmethod
    def valid_boat_details(cls, value: str | None) -> str | None:
        return None if value is None else clean_text(value, *BOAT_DETAILS_LENGTH, multiline=True)

    @field_validator("marina_name", "marina_name_en")
    @classmethod
    def valid_marina(cls, value: str | None) -> str | None:
        return None if value is None else clean_text(value, *MARINA_LENGTH)

    @field_validator("marina_maps_url")
    @classmethod
    def valid_maps_url(cls, value: str | None) -> str | None:
        if value is None:
            return None
        url = value.strip()
        if not MAPS_URL_PATTERN.fullmatch(url):
            raise ValueError("must be a Google Maps share link starting with https://maps.app.goo.gl/")
        return url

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
    title_en: str | None
    description: str | None
    description_en: str | None
    boat_details: str | None
    trip_type: TripType
    booking_type: BookingType | None
    price_sar: Decimal
    capacity: int
    marina_name: str
    marina_name_en: str | None
    marina_maps_url: str | None
    start_time: time | None
    end_time: time | None
    cover_image: str | None
    status: ListingStatus
    is_showcase: bool
    created_at: datetime
    updated_at: datetime
    review_decision: Literal["approved", "rejected"] | None = Field(
        description="Latest administrator decision. It stays after the owner edits or resubmits the listing."
    )
    review_note: str | None = Field(description="Reason given with the latest decision (always set for a rejection).")
    reviewed_at: datetime | None
    usable_document_types: list[DocumentType] = Field(exclude=True)

    @computed_field(description="Required document types not uploaded yet, or refused and waiting to be replaced.")
    @property
    def missing_documents(self) -> list[DocumentType]:
        return [kind for kind in REQUIRED_DOCUMENT_TYPES if kind not in self.usable_document_types]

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
        for action, (sources, _) in TRANSITIONS.items():
            if self.status in sources and (action != "submit" or self.is_complete):
                actions.append(action)
        if self.status in DELETABLE:
            actions.append("delete")
        return actions

    @property
    def is_complete(self) -> bool:
        """All details customers need (older listings may lack some) and every required document."""
        return None not in (self.description, self.booking_type, self.start_time) and not self.missing_documents


OWNER_COLUMNS = f"""
    listing_id AS id, title, title_en, description, description_en, boat_details, trip_type, booking_type,
    price AS price_sar, capacity, marina_location AS marina_name, marina_location_en AS marina_name_en,
    marina_maps_url, start_time, end_time, cover_image, status, is_showcase, created_at, updated_at,
    review_decision, review_note, reviewed_at,
    ARRAY(
        SELECT d.document_type FROM documents d WHERE d.listing_id = trip_listings.listing_id AND {USABLE}
    ) AS usable_document_types
"""
OWNED = "listing_id = %(listing_id)s AND owner_id = %(owner_id)s"
WRITABLE = f"{OWNED} AND NOT is_showcase"
COMPLETE = f"""
    description IS NOT NULL AND booking_type IS NOT NULL AND start_time IS NOT NULL
    AND NOT EXISTS (
        SELECT 1 FROM unnest(%(required)s::text[]) AS r(document_type)
        WHERE NOT EXISTS (
            SELECT 1 FROM documents d
            WHERE d.listing_id = trip_listings.listing_id AND d.document_type = r.document_type AND {USABLE}
        )
    )
"""

INPUT_ASSIGNMENTS = """
    title = %(title)s, title_en = %(title_en)s, description = %(description)s,
    description_en = %(description_en)s, boat_details = %(boat_details)s, trip_type = %(trip_type)s,
    booking_type = %(booking_type)s, price = %(price_sar)s, capacity = %(capacity)s,
    marina_location = %(marina_name)s, marina_location_en = %(marina_name_en)s,
    marina_maps_url = %(marina_maps_url)s, start_time = %(start_time)s, end_time = %(end_time)s,
    cover_image = %(cover_image)s
"""


def _one(connection: psycopg.Connection, query: str, params: dict[str, Any]) -> OwnerListing | None:
    with connection.cursor(row_factory=class_row(OwnerListing)) as cursor:
        return cursor.execute(query, params).fetchone()


def list_listings(connection: psycopg.Connection, owner_id: int) -> list[OwnerListing]:
    with connection.cursor(row_factory=class_row(OwnerListing)) as cursor:
        return cursor.execute(
            f"SELECT {OWNER_COLUMNS} FROM trip_listings WHERE owner_id = %s ORDER BY updated_at DESC, listing_id DESC",
            (owner_id,),
        ).fetchall()


def get_listing(connection: psycopg.Connection, owner_id: int, listing_id: int) -> OwnerListing | None:
    return _one(
        connection,
        f"SELECT {OWNER_COLUMNS} FROM trip_listings WHERE {OWNED}",
        {"owner_id": owner_id, "listing_id": listing_id},
    )


def create_listing(connection: psycopg.Connection, owner_id: int, data: ListingInput) -> OwnerListing:
    listing = _one(
        connection,
        f"""
        INSERT INTO trip_listings (
            owner_id, title, title_en, description, description_en, boat_details, trip_type, booking_type,
            price, capacity, marina_location, marina_location_en, marina_maps_url, start_time, end_time,
            cover_image, status
        )
        VALUES (
            %(owner_id)s, %(title)s, %(title_en)s, %(description)s, %(description_en)s, %(boat_details)s,
            %(trip_type)s, %(booking_type)s, %(price_sar)s, %(capacity)s, %(marina_name)s, %(marina_name_en)s,
            %(marina_maps_url)s, %(start_time)s, %(end_time)s, %(cover_image)s, 'draft'
        )
        RETURNING {OWNER_COLUMNS}
        """,
        {**data.model_dump(), "owner_id": owner_id},
    )
    assert listing is not None
    return listing


def update_listing(
    connection: psycopg.Connection, owner_id: int, listing_id: int, data: ListingInput
) -> OwnerListing | None:
    """Saves the owner's changes. A rejected listing goes back to draft so it must be submitted again."""
    return _one(
        connection,
        f"""
        UPDATE trip_listings
        SET {INPUT_ASSIGNMENTS}, status = 'draft', updated_at = now()
        WHERE {WRITABLE} AND status = ANY(%(editable)s)
        RETURNING {OWNER_COLUMNS}
        """,
        {**data.model_dump(), "owner_id": owner_id, "listing_id": listing_id, "editable": list(EDITABLE)},
    )


def change_status(
    connection: psycopg.Connection, owner_id: int, listing_id: int, action: StatusAction
) -> OwnerListing | None:
    sources, target = TRANSITIONS[action]
    complete = f"AND {COMPLETE}" if action == "submit" else ""
    return _one(
        connection,
        f"""
        UPDATE trip_listings
        SET status = %(target)s, updated_at = now(),
            submitted_at = CASE WHEN %(target)s = 'pending_review' THEN now() ELSE submitted_at END
        WHERE {WRITABLE} AND status = ANY(%(sources)s) {complete}
        RETURNING {OWNER_COLUMNS}
        """,
        {
            "owner_id": owner_id,
            "listing_id": listing_id,
            "sources": list(sources),
            "target": target,
            "required": list(REQUIRED_DOCUMENT_TYPES),
        },
    )


def delete_listing(connection: psycopg.Connection, owner_id: int, listing_id: int) -> list[str] | None:
    """Removes a draft for good, with its document rows. Raises ForeignKeyViolation if bookings refer to it.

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
