import re
import unicodedata
from typing import Literal, Self

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.eligibility import BOAT_STATUS, OWNER_STATUS, OwnerStatus

Role = Literal["customer", "boat_owner", "administrator"]
ListingStatus = Literal["draft", "published", "archived", "suspended"]
LISTING_STATUSES: tuple[ListingStatus, ...] = ("draft", "published", "archived", "suspended")

NAME_MIN_LENGTH = 2
NAME_MAX_LENGTH = 150
# Punctuation that appears in real names ("O'Brien", "Al-Ahmad", "Jr.") and, for businesses, "Reef & Sail (Jeddah)".
NAME_PUNCTUATION = " '’-."
BUSINESS_NAME_PUNCTUATION = NAME_PUNCTUATION + ",&()/"


def clean_name(value: str, *, allowed_punctuation: str = NAME_PUNCTUATION, allow_digits: bool = False) -> str:
    """Normalizes a person or business name and rejects values that cannot be a name.

    Letters of any script (Arabic, Latin, ...) and their accents or diacritics are allowed, runs of
    whitespace are collapsed to one space, and at least one letter is required so values such as
    "12345" or "!!!" are refused. The same rules are applied in the app (mobile/lib/services/validators.dart).
    """
    name = " ".join(value.split())
    if not NAME_MIN_LENGTH <= len(name) <= NAME_MAX_LENGTH:
        raise ValueError(f"must be between {NAME_MIN_LENGTH} and {NAME_MAX_LENGTH} characters")
    if not any(character.isalpha() for character in name):
        raise ValueError("must contain letters")
    for character in name:
        is_mark = unicodedata.category(character) in {"Mn", "Mc"}
        if not (
            character.isalpha()
            or is_mark
            or character in allowed_punctuation
            or (allow_digits and character.isdigit())
        ):
            raise ValueError("contains characters that are not allowed in a name")
    return name


# Bidirectional embedding, override and isolate characters can make text display differently from what is stored.
_BIDI_CONTROLS = {chr(code) for code in (0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069)}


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


class UserAccount(BaseModel):
    user_id: int
    role: Role
    full_name: str
    email: str
    owner_id: int | None
    business_name: str | None
    verification_status: OwnerStatus | None = None
    admin_id: int | None = None


class ProfileCreate(BaseModel):
    """Data a signed-in user sends once to create their MarineGo profile.

    Administrator is deliberately not a choice; see app/grant_admin.py.
    The user ID and email always come from the verified Firebase token, never from this body.
    """

    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    full_name: str = Field(min_length=NAME_MIN_LENGTH, max_length=NAME_MAX_LENGTH)
    role: Literal["customer", "boat_owner"]
    business_name: str | None = Field(default=None, min_length=NAME_MIN_LENGTH, max_length=NAME_MAX_LENGTH)

    @field_validator("full_name")
    @classmethod
    def full_name_is_a_person_name(cls, value: str) -> str:
        return clean_name(value)

    @field_validator("business_name")
    @classmethod
    def business_name_is_a_name(cls, value: str | None) -> str | None:
        if value is None:
            return None
        return clean_name(value, allowed_punctuation=BUSINESS_NAME_PUNCTUATION, allow_digits=True)

    @model_validator(mode="after")
    def business_name_matches_role(self) -> Self:
        if (self.role == "boat_owner") != (self.business_name is not None):
            raise ValueError("business_name is required for boat owners and not allowed for customers")
        return self


class Profile(BaseModel):
    full_name: str
    email: str
    role: Role
    email_verified: bool
    business_name: str | None
    verified_operator: bool | None = Field(
        description="Boat owners only: true while an administrator-approved identity document is valid. "
        "This is MarineGo's own check, not a government certification."
    )


class OwnerSummary(BaseModel):
    business_name: str
    verified_operator: bool
    verification_status: OwnerStatus
    listing_counts: dict[ListingStatus, int]


class AdminSummary(BaseModel):
    """Counts for the administrator dashboard. Listing counts leave out development showcase content."""

    users_by_role: dict[Role, int]
    verification_requests: int = Field(description="Documents and boats waiting for an administrator decision.")
    verified_owners: int
    suspended_owners: int
    registered_boats: int
    boats_awaiting_approval: int
    published_listings: int
    suspended_listings: int


FIND_ACCOUNT = f"""
    SELECT u.user_id, u.role, u.full_name, u.email, o.owner_id, o.business_name,
        CASE WHEN o.owner_id IS NOT NULL THEN {OWNER_STATUS} END AS verification_status,
        a.admin_id
    FROM users u
    LEFT JOIN boat_owners o ON o.user_id = u.user_id
    LEFT JOIN administrators a ON a.user_id = u.user_id
    WHERE u.firebase_uid = %s
"""


def find_account(connection: psycopg.Connection, firebase_uid: str) -> UserAccount | None:
    with connection.cursor(row_factory=class_row(UserAccount)) as cursor:
        return cursor.execute(FIND_ACCOUNT, (firebase_uid,)).fetchone()


def create_account(
    connection: psycopg.Connection, firebase_uid: str, email: str, data: ProfileCreate
) -> UserAccount:
    owner_id = None
    with connection.transaction():
        user_id = connection.execute(
            "INSERT INTO users (firebase_uid, full_name, email, role) VALUES (%s, %s, %s, %s) RETURNING user_id",
            (firebase_uid, data.full_name, email, data.role),
        ).fetchone()[0]
        if data.role == "boat_owner":
            owner_id = connection.execute(
                "INSERT INTO boat_owners (user_id, business_name) VALUES (%s, %s) RETURNING owner_id",
                (user_id, data.business_name),
            ).fetchone()[0]
    return UserAccount(
        user_id=user_id,
        role=data.role,
        full_name=data.full_name,
        email=email,
        owner_id=owner_id,
        business_name=data.business_name,
        verification_status="unverified" if owner_id is not None else None,
    )


def to_profile(account: UserAccount, email_verified: bool) -> Profile:
    is_owner = account.role == "boat_owner"
    return Profile(
        full_name=account.full_name,
        email=account.email,
        role=account.role,
        email_verified=email_verified,
        business_name=account.business_name,
        verified_operator=account.verification_status == "verified" if is_owner else None,
    )


def owner_summary(connection: psycopg.Connection, account: UserAccount) -> OwnerSummary:
    rows = connection.execute(
        "SELECT status, count(*) FROM trip_listings WHERE owner_id = %s GROUP BY status",
        (account.owner_id,),
    ).fetchall()
    status = account.verification_status or "unverified"
    return OwnerSummary(
        business_name=account.business_name or "",
        verified_operator=status == "verified",
        verification_status=status,
        listing_counts=dict.fromkeys(LISTING_STATUSES, 0) | dict(rows),
    )


ADMIN_COUNTS = f"""
    SELECT
        (SELECT count(*) FROM documents WHERE listing_id IS NULL AND validation_status = 'pending_review')
            + (SELECT count(*) FROM boats WHERE review_status = 'pending_review' AND NOT is_archived),
        (SELECT count(*) FILTER (WHERE {OWNER_STATUS} = 'verified') FROM boat_owners o),
        (SELECT count(*) FILTER (WHERE o.suspended_at IS NOT NULL) FROM boat_owners o),
        (SELECT count(*) FROM boats WHERE NOT is_archived),
        (SELECT count(*) FILTER (WHERE {BOAT_STATUS} = 'pending') FROM boats b),
        (SELECT count(*) FILTER (WHERE status = 'published') FROM trip_listings WHERE NOT is_showcase),
        (SELECT count(*) FILTER (WHERE status = 'suspended') FROM trip_listings WHERE NOT is_showcase)
"""


def admin_summary(connection: psycopg.Connection) -> AdminSummary:
    roles = connection.execute("SELECT role, count(*) FROM users GROUP BY role").fetchall()
    counts = connection.execute(ADMIN_COUNTS).fetchone()
    assert counts is not None
    fields = ("verification_requests", "verified_owners", "suspended_owners", "registered_boats",
              "boats_awaiting_approval", "published_listings", "suspended_listings")
    return AdminSummary(
        users_by_role=dict.fromkeys(("customer", "boat_owner", "administrator"), 0) | dict(roles),
        **dict(zip(fields, counts, strict=True)),
    )
