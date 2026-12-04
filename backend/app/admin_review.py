"""Administrator verification of owners, boats, captains and documents, and moderation of published listings.

Decisions are made by a person. The automatic checks here only look at the stored file and at the expiry date the
owner entered: they cannot tell whether a document is genuine, and nothing is checked with a government authority.
Listings are not approved one by one any more: owners publish them when the eligibility rule holds, and an
administrator can suspend one. Every decision locks the rows it changes, and `version` columns let a decision
based on an older state be refused instead of overwriting a newer one.
"""

from dataclasses import dataclass
from datetime import date, datetime, time
from decimal import Decimal
from typing import Annotated, Literal, Self

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, ConfigDict, Field, computed_field, field_validator, model_validator

from app import eligibility, fleet
from app.document_storage import DocumentContentType, DocumentStorage
from app.documents import DocumentType, ValidationStatus
from app.eligibility import Blocker, BoatStatus, CaptainStatus, OwnerStatus
from app.fleet import Boat, Captain
from app.listings import minutes_between
from app.trips import Amenity, BookingType, TripType
from app.users import ListingStatus, clean_text

DocumentDecision = Literal["approved", "rejected", "revoked"]
BoatDecision = Literal["approved", "rejected"]
EventDecision = Literal["approved", "rejected", "revoked", "suspended", "restored"]
RequestKind = Literal["owner_identity", "captain_license", "boat", "boat_document"]
CheckCode = Literal["file_present", "file_type", "file_size", "expiry_date"]
CheckResult = Literal["passed", "warning", "failed"]
ExpiryState = Literal["not_provided", "valid", "expiring_soon", "expired"]

NOTE_LENGTH = (5, 1000)
VERSION_MAX = 2_147_483_647
LIST_LIMIT = 200

# Document types whose expiry date must be entered before approval. Empty because no project document says
# which documents must carry one; add types here once the team confirms the rule.
EXPIRY_REQUIRED_TYPES: tuple[DocumentType, ...] = ()

NOT_DECIDABLE = "This decision does not apply to the current state; reload and review it again"
CHANGED = "It changed since you opened it; reload it and review it again"
CHECKS_FAILED = "The document does not pass the file and date checks, so it cannot be approved"
ALREADY_SUSPENDED = "Already suspended with a different reason; restore it first"
NOT_PUBLISHED = "Only published listings can be suspended"
STILL_BLOCKED = "The listing cannot be restored until its requirements are met again: {}"


class ReviewRefused(Exception):
    """The request does not fit the current state. The message is safe to show to the administrator."""


@dataclass(frozen=True)
class CheckContext:
    storage: DocumentStorage
    max_bytes: int
    warning_days: int
    today: date


def _clean_note(value: str | None) -> str | None:
    if value is None or not value.strip():
        return None
    return clean_text(value, *NOTE_LENGTH, multiline=True)


Version = Annotated[int, Field(ge=1, le=VERSION_MAX, strict=True, description="`version` shown to the administrator.")]


class _Decision(BaseModel):
    model_config = ConfigDict(extra="forbid")

    decision: str
    note: str | None = Field(default=None, description="Required unless approving: what the owner must correct.")
    expected_version: Version

    @field_validator("note")
    @classmethod
    def valid_note(cls, value: str | None) -> str | None:
        return _clean_note(value)

    @model_validator(mode="after")
    def refusal_is_explained(self) -> Self:
        if self.decision != "approved" and self.note is None:
            raise ValueError("a note is required unless approving")
        return self


class DocumentReview(_Decision):
    """Approve or reject a version waiting for review, or revoke an approved one."""

    decision: DocumentDecision


class BoatReview(_Decision):
    """Approve or reject the boat's name, registration number and capacity."""

    decision: BoatDecision


class Reason(BaseModel):
    model_config = ConfigDict(extra="forbid")

    reason: str = Field(description="Shown to the owner.")

    @field_validator("reason")
    @classmethod
    def valid_reason(cls, value: str) -> str:
        reason = _clean_note(value)
        if reason is None:
            raise ValueError("a reason is required")
        return reason


class DocumentCheck(BaseModel):
    code: CheckCode
    result: CheckResult


class _DocumentRow(BaseModel):
    id: int
    document_type: DocumentType
    owner_id: int
    boat_id: int | None
    boat_name: str | None
    captain_id: int | None
    captain_name: str | None
    listing_id: int | None = Field(description="Set for documents uploaded per listing before migration 0010.")
    storage_key: str | None
    file_name: str | None
    content_type: DocumentContentType | None
    size_bytes: int | None
    expiry_date: date | None
    validation_status: ValidationStatus
    review_note: str | None
    uploaded_at: datetime
    reviewed_at: datetime | None
    reviewer_name: str | None
    version: int
    is_renewal: bool = Field(description="An earlier version was approved: this one would replace it.")


class AdminDocument(_DocumentRow):
    storage_key: str | None = Field(default=None, exclude=True)
    expiry_state: ExpiryState
    checks: list[DocumentCheck]

    @computed_field(description="Worst check result. 'passed' only means the file and dates look right.")
    @property
    def format_checks(self) -> CheckResult:
        results = {check.result for check in self.checks}
        return "failed" if "failed" in results else "warning" if "warning" in results else "passed"


class VerificationRequest(BaseModel):
    kind: RequestKind
    owner_id: int
    business_name: str
    owner_name: str
    boat_id: int | None
    boat_name: str | None
    captain_id: int | None
    captain_name: str | None
    document_id: int | None
    document_type: DocumentType | None
    is_renewal: bool
    submitted_at: datetime


class ReviewEvent(BaseModel):
    decision: EventDecision
    note: str | None
    reviewer_name: str
    created_at: datetime
    listing_id: int | None
    boat_id: int | None
    document_id: int | None
    document_type: DocumentType | None


class OwnerOverview(BaseModel):
    owner_id: int
    business_name: str
    business_name_en: str | None
    owner_name: str
    contact_number: str | None
    verification_status: OwnerStatus
    suspension_note: str | None
    boats: int
    captains: int
    published_listings: int


class OwnerDetail(OwnerOverview):
    registered_boats: list[Boat]
    registered_captains: list[Captain]
    documents: list[AdminDocument] = Field(description="Every version of the owner's documents, newest first.")
    history: list[ReviewEvent]


class AdminBoat(Boat):
    owner_id: int
    business_name: str


class ModerationItem(BaseModel):
    id: int
    title: str
    trip_type: TripType
    status: ListingStatus
    owner_id: int
    business_name: str
    boat_name: str | None
    captain_name: str | None
    moderation_note: str | None
    blockers: list[Blocker]
    published_at: datetime | None
    updated_at: datetime


class AdminListing(ModerationItem):
    description: str | None
    amenities: list[Amenity]
    booking_type: BookingType | None
    price_sar: Decimal
    capacity: int
    marina_name: str
    marina_name_en: str | None
    start_time: time | None
    end_time: time | None
    boat_id: int | None
    boat_status: BoatStatus | None
    captain_id: int | None
    captain_status: CaptainStatus | None
    owner_status: OwnerStatus
    version: int
    legacy_documents: list[AdminDocument] = Field(
        default=[], description="Documents uploaded for this listing before migration 0010, kept as history."
    )
    history: list[ReviewEvent] = []

    @computed_field
    @property
    def duration_minutes(self) -> int | None:
        if self.start_time is None or self.end_time is None:
            return None
        return minutes_between(self.start_time, self.end_time)


# --- Rule-based checks ---------------------------------------------------------------------------

EXPIRY_RESULTS: dict[ExpiryState, CheckResult] = {
    "valid": "passed",
    "expiring_soon": "warning",
    "not_provided": "warning",
    "expired": "failed",
}


def expiry_state(expiry_date: date | None, context: CheckContext) -> ExpiryState:
    if expiry_date is None:
        return "not_provided"
    if expiry_date < context.today:
        return "expired"
    if (expiry_date - context.today).days <= context.warning_days:
        return "expiring_soon"
    return "valid"


def _checks(row: _DocumentRow, state: ExpiryState, context: CheckContext) -> list[DocumentCheck]:
    stored = context.storage.inspect(row.storage_key) if row.storage_key else None
    checks = [DocumentCheck(code="file_present", result="passed" if stored else "failed")]
    if stored is not None:
        type_ok = stored.content_type == row.content_type
        size_ok = stored.size == row.size_bytes and stored.size <= context.max_bytes
        checks.append(DocumentCheck(code="file_type", result="passed" if type_ok else "failed"))
        checks.append(DocumentCheck(code="file_size", result="passed" if size_ok else "failed"))
    expiry = EXPIRY_RESULTS[state]
    if state == "not_provided" and row.document_type in EXPIRY_REQUIRED_TYPES:
        expiry = "failed"
    checks.append(DocumentCheck(code="expiry_date", result=expiry))
    return checks


def _to_document(row: _DocumentRow, context: CheckContext) -> AdminDocument:
    state = expiry_state(row.expiry_date, context)
    return AdminDocument(**row.model_dump(), expiry_state=state, checks=_checks(row, state, context))


# --- Queries -------------------------------------------------------------------------------------

SAME_SUBJECT = """
    p.listing_id IS NULL AND p.owner_id = d.owner_id AND p.document_type = d.document_type
    AND p.boat_id IS NOT DISTINCT FROM d.boat_id AND p.captain_id IS NOT DISTINCT FROM d.captain_id
"""
IS_RENEWAL = f"""
    d.listing_id IS NULL AND EXISTS (
        SELECT 1 FROM documents p
        WHERE {SAME_SUBJECT} AND p.document_id <> d.document_id
            AND p.validation_status IN ('approved', 'superseded', 'revoked')
    )
"""
DOCUMENTS_QUERY = f"""
    SELECT d.document_id AS id, d.document_type, d.owner_id, d.boat_id, b.name AS boat_name, d.captain_id,
        c.full_name AS captain_name, d.listing_id, d.storage_key, d.file_name, d.content_type, d.size_bytes,
        d.expiry_date, d.validation_status, d.review_note, d.uploaded_at, d.reviewed_at,
        reviewer.full_name AS reviewer_name, d.version, {IS_RENEWAL} AS is_renewal
    FROM documents d
    LEFT JOIN boats b ON b.boat_id = d.boat_id
    LEFT JOIN captains c ON c.captain_id = d.captain_id
    LEFT JOIN administrators a ON a.admin_id = d.reviewed_by_admin_id
    LEFT JOIN users reviewer ON reviewer.user_id = a.user_id
"""
HISTORY_QUERY = """
    SELECT e.decision, e.note, reviewer.full_name AS reviewer_name, e.created_at, e.listing_id, e.boat_id,
        e.document_id, e.document_type
    FROM review_events e
    JOIN administrators a ON a.admin_id = e.admin_id
    JOIN users reviewer ON reviewer.user_id = a.user_id
"""
REQUESTS_QUERY = f"""
    SELECT CASE d.document_type WHEN 'owner_id' THEN 'owner_identity' WHEN 'captain_license' THEN 'captain_license'
            ELSE 'boat_document' END AS kind,
        d.owner_id, o.business_name, u.full_name AS owner_name, d.boat_id, b.name AS boat_name, d.captain_id,
        c.full_name AS captain_name, d.document_id, d.document_type, {IS_RENEWAL} AS is_renewal,
        d.uploaded_at AS submitted_at
    FROM documents d
    JOIN boat_owners o ON o.owner_id = d.owner_id
    JOIN users u ON u.user_id = o.user_id
    LEFT JOIN boats b ON b.boat_id = d.boat_id
    LEFT JOIN captains c ON c.captain_id = d.captain_id
    WHERE d.listing_id IS NULL AND d.validation_status = 'pending_review'
    UNION ALL
    SELECT 'boat', b.owner_id, o.business_name, u.full_name, b.boat_id, b.name, NULL, NULL, NULL, NULL,
        EXISTS (
            SELECT 1 FROM review_events e
            WHERE e.boat_id = b.boat_id AND e.document_id IS NULL AND e.decision = 'approved'
        ),
        b.updated_at
    FROM boats b
    JOIN boat_owners o ON o.owner_id = b.owner_id
    JOIN users u ON u.user_id = o.user_id
    WHERE b.review_status = 'pending_review' AND NOT b.is_archived
    ORDER BY submitted_at, document_id NULLS FIRST
    LIMIT %s
"""
OWNERS_QUERY = f"""
    SELECT o.owner_id, o.business_name, o.business_name_en, u.full_name AS owner_name, o.contact_number,
        {eligibility.OWNER_STATUS} AS verification_status, o.suspension_note,
        (SELECT count(*) FROM boats b WHERE b.owner_id = o.owner_id AND NOT b.is_archived) AS boats,
        (SELECT count(*) FROM captains c WHERE c.owner_id = o.owner_id AND NOT c.is_archived) AS captains,
        (SELECT count(*) FROM trip_listings l WHERE l.owner_id = o.owner_id AND l.status = 'published')
            AS published_listings
    FROM boat_owners o
    JOIN users u ON u.user_id = o.user_id
    WHERE NOT EXISTS (SELECT 1 FROM trip_listings l WHERE l.owner_id = o.owner_id AND l.is_showcase)
"""
ADMIN_BOATS = f"""
    SELECT {fleet.BOAT_COLUMNS}, b.owner_id, o.business_name
    FROM boats b JOIN boat_owners o ON o.owner_id = b.owner_id
"""
LISTINGS_QUERY = f"""
    SELECT l.listing_id AS id, l.title, l.trip_type, l.status, l.owner_id, o.business_name,
        b.name AS boat_name, c.full_name AS captain_name, l.moderation_note, eligibility.blockers,
        l.published_at, l.updated_at,
        l.description, l.amenities, l.booking_type, l.price AS price_sar, l.capacity, lm.marina_name,
        lm.marina_name_en, l.start_time, l.end_time, l.boat_id,
        CASE WHEN b.boat_id IS NOT NULL THEN {eligibility.BOAT_STATUS} END AS boat_status, l.captain_id,
        CASE WHEN c.captain_id IS NOT NULL THEN {eligibility.CAPTAIN_STATUS} END AS captain_status,
        {eligibility.OWNER_STATUS} AS owner_status, l.version
    FROM trip_listings l
    JOIN listing_marinas lm ON lm.listing_id = l.listing_id
    JOIN boat_owners o ON o.owner_id = l.owner_id
    LEFT JOIN boats b ON b.boat_id = l.boat_id
    LEFT JOIN captains c ON c.captain_id = l.captain_id
    {eligibility.ELIGIBILITY}
    WHERE NOT l.is_showcase
"""


def list_requests(connection: psycopg.Connection) -> list[VerificationRequest]:
    """Everything waiting for a decision, oldest first: one entry per document version or boat."""
    with connection.cursor(row_factory=class_row(VerificationRequest)) as cursor:
        return cursor.execute(REQUESTS_QUERY, (LIST_LIMIT,)).fetchall()


def _documents(
    connection: psycopg.Connection, where: str, params: tuple[object, ...], *, lock: bool = False
) -> list[_DocumentRow]:
    order = " ORDER BY d.uploaded_at DESC, d.document_id DESC" + (" FOR UPDATE OF d" if lock else "")
    with connection.cursor(row_factory=class_row(_DocumentRow)) as cursor:
        return cursor.execute(f"{DOCUMENTS_QUERY} WHERE {where}{order}", params).fetchall()


def get_document(connection: psycopg.Connection, context: CheckContext, document_id: int) -> AdminDocument | None:
    rows = _documents(connection, "d.document_id = %s", (document_id,))
    return _to_document(rows[0], context) if rows else None


def _history(connection: psycopg.Connection, column: str, value: int) -> list[ReviewEvent]:
    with connection.cursor(row_factory=class_row(ReviewEvent)) as cursor:
        return cursor.execute(
            f"{HISTORY_QUERY} WHERE e.{column} = %s ORDER BY e.created_at DESC, e.event_id DESC", (value,)
        ).fetchall()


def list_owners(connection: psycopg.Connection, status: OwnerStatus | None = None) -> list[OwnerOverview]:
    with connection.cursor(row_factory=class_row(OwnerOverview)) as cursor:
        rows = cursor.execute(f"{OWNERS_QUERY} ORDER BY o.business_name, o.owner_id").fetchall()
    return [row for row in rows if status is None or row.verification_status == status][:LIST_LIMIT]


def get_owner(connection: psycopg.Connection, context: CheckContext, owner_id: int) -> OwnerDetail | None:
    with connection.cursor(row_factory=class_row(OwnerOverview)) as cursor:
        overview = cursor.execute(f"{OWNERS_QUERY} AND o.owner_id = %s", (owner_id,)).fetchone()
    if overview is None:
        return None
    documents = _documents(connection, "d.owner_id = %s AND d.listing_id IS NULL", (owner_id,))
    return OwnerDetail(
        **overview.model_dump(),
        registered_boats=fleet.list_boats(connection, owner_id),
        registered_captains=fleet.list_captains(connection, owner_id),
        documents=[_to_document(row, context) for row in documents],
        history=_history(connection, "owner_id", owner_id),
    )


def list_boats(connection: psycopg.Connection, status: BoatStatus | None = None) -> list[AdminBoat]:
    with connection.cursor(row_factory=class_row(AdminBoat)) as cursor:
        rows = cursor.execute(f"{ADMIN_BOATS} WHERE NOT b.is_archived ORDER BY b.updated_at DESC").fetchall()
    return [row for row in rows if status is None or row.status == status][:LIST_LIMIT]


def list_listings(connection: psycopg.Connection, status: ListingStatus | None = None) -> list[ModerationItem]:
    """Owners' listings (showcase content excluded), most recently changed first."""
    with connection.cursor(row_factory=class_row(ModerationItem)) as cursor:
        return cursor.execute(
            f"{LISTINGS_QUERY} AND (%(status)s::text IS NULL OR l.status = %(status)s)"
            " ORDER BY l.updated_at DESC, l.listing_id DESC LIMIT %(limit)s",
            {"status": status, "limit": LIST_LIMIT},
        ).fetchall()


def get_listing(connection: psycopg.Connection, context: CheckContext, listing_id: int) -> AdminListing | None:
    with connection.cursor(row_factory=class_row(AdminListing)) as cursor:
        listing = cursor.execute(f"{LISTINGS_QUERY} AND l.listing_id = %s", (listing_id,)).fetchone()
    if listing is None:
        return None
    legacy = _documents(connection, "d.listing_id = %s", (listing_id,))
    listing.legacy_documents = [_to_document(row, context) for row in legacy]
    listing.history = _history(connection, "listing_id", listing_id)
    return listing


# --- Decisions -----------------------------------------------------------------------------------


def _record(
    connection: psycopg.Connection,
    admin_id: int,
    owner_id: int,
    decision: EventDecision,
    note: str | None,
    *,
    listing_id: int | None = None,
    boat_id: int | None = None,
    document: _DocumentRow | None = None,
) -> None:
    connection.execute(
        """
        INSERT INTO review_events (owner_id, listing_id, boat_id, document_id, document_type, document_uploaded_at,
                                   admin_id, decision, note)
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)
        """,
        (
            owner_id,
            listing_id,
            document.boat_id if document else boat_id,
            document.id if document else None,
            document.document_type if document else None,
            document.uploaded_at if document else None,
            admin_id,
            decision,
            note,
        ),
    )


def _lock_affected(connection: psycopg.Connection, document: _DocumentRow) -> None:
    if document.captain_id is not None:
        eligibility.lock_listings(connection, "captain_id", document.captain_id)
    elif document.boat_id is not None:
        eligibility.lock_listings(connection, "boat_id", document.boat_id)
    else:
        eligibility.lock_listings(connection, "owner_id", document.owner_id)


DECIDABLE_FROM: dict[DocumentDecision, ValidationStatus] = {
    "approved": "pending_review",
    "rejected": "pending_review",
    "revoked": "approved",
}


def review_document(
    connection: psycopg.Connection, context: CheckContext, admin_id: int, document_id: int, review: DocumentReview
) -> AdminDocument | None:
    """Approving a version makes it the one in force and marks the earlier approved version superseded; until
    then the earlier version keeps counting. Rejecting a renewal leaves the approved version in force."""
    with connection.transaction():
        rows = _documents(connection, "d.document_id = %s AND d.listing_id IS NULL", (document_id,), lock=True)
        if not rows:
            return None
        row = rows[0]
        if row.validation_status == review.decision and row.review_note == review.note:
            return _to_document(row, context)  # The same request again: nothing to change.
        if row.validation_status != DECIDABLE_FROM[review.decision]:
            raise ReviewRefused(NOT_DECIDABLE)
        if row.version != review.expected_version:
            raise ReviewRefused(CHANGED)
        if review.decision == "approved" and _to_document(row, context).format_checks == "failed":
            raise ReviewRefused(CHECKS_FAILED)
        if review.decision != "rejected":
            _lock_affected(connection, row)
        if review.decision == "approved":
            connection.execute(
                f"""
                UPDATE documents p SET validation_status = 'superseded'
                FROM documents d
                WHERE d.document_id = %s AND {SAME_SUBJECT} AND p.validation_status = 'approved'
                """,
                (document_id,),
            )
        connection.execute(
            """
            UPDATE documents
            SET validation_status = %s, review_note = %s, reviewed_by_admin_id = %s, reviewed_at = now()
            WHERE document_id = %s
            """,
            (review.decision, review.note, admin_id, document_id),
        )
        _record(connection, admin_id, row.owner_id, review.decision, review.note, document=row)
    return get_document(connection, context, document_id)


def review_boat(connection: psycopg.Connection, admin_id: int, boat_id: int, review: BoatReview) -> AdminBoat | None:
    with connection.transaction():
        row = connection.execute(
            "SELECT owner_id, review_status, review_note, version FROM boats "
            "WHERE boat_id = %s AND NOT is_archived FOR UPDATE",
            (boat_id,),
        ).fetchone()
        if row is None:
            return None
        owner_id, review_status, note, version = row
        if not (review_status == review.decision and note == review.note):
            if review_status != "pending_review":
                raise ReviewRefused(NOT_DECIDABLE)
            if version != review.expected_version:
                raise ReviewRefused(CHANGED)
            eligibility.lock_listings(connection, "boat_id", boat_id)
            connection.execute(
                """
                UPDATE boats SET review_status = %s, review_note = %s, reviewed_by_admin_id = %s, reviewed_at = now()
                WHERE boat_id = %s
                """,
                (review.decision, review.note, admin_id, boat_id),
            )
            _record(connection, admin_id, owner_id, review.decision, review.note, boat_id=boat_id)
    return _boat(connection, boat_id)


def _boat(connection: psycopg.Connection, boat_id: int) -> AdminBoat | None:
    with connection.cursor(row_factory=class_row(AdminBoat)) as cursor:
        return cursor.execute(f"{ADMIN_BOATS} WHERE b.boat_id = %s", (boat_id,)).fetchone()


def _set_suspension(
    connection: psycopg.Connection,
    admin_id: int,
    table: Literal["boat_owners", "boats"],
    column: Literal["owner_id", "boat_id"],
    item_id: int,
    reason: str | None,
) -> int | None:
    """Suspends (`reason` given) or restores an owner or a boat. Returns the owner, or None if there is no such row."""
    with connection.transaction():
        row = connection.execute(
            f"SELECT owner_id, suspension_note FROM {table} WHERE {column} = %s FOR UPDATE", (item_id,)
        ).fetchone()
        if row is None:
            return None
        owner_id, current = row
        if current == reason:
            return owner_id
        if current is not None and reason is not None:
            raise ReviewRefused(ALREADY_SUSPENDED)
        eligibility.lock_listings(connection, column, item_id)
        connection.execute(
            f"""
            UPDATE {table}
            SET suspended_at = CASE WHEN %(reason)s::text IS NULL THEN NULL ELSE now() END, suspension_note = %(reason)s
            WHERE {column} = %(item_id)s
            """,
            {"reason": reason, "item_id": item_id},
        )
        decision: EventDecision = "suspended" if reason else "restored"
        _record(connection, admin_id, owner_id, decision, reason, boat_id=item_id if table == "boats" else None)
    return owner_id


def set_owner_suspension(
    connection: psycopg.Connection, context: CheckContext, admin_id: int, owner_id: int, reason: str | None
) -> OwnerDetail | None:
    """A suspended owner cannot publish, and none of their listings can be booked; nothing is deleted."""
    if _set_suspension(connection, admin_id, "boat_owners", "owner_id", owner_id, reason) is None:
        return None
    return get_owner(connection, context, owner_id)


def set_boat_suspension(
    connection: psycopg.Connection, admin_id: int, boat_id: int, reason: str | None
) -> AdminBoat | None:
    if _set_suspension(connection, admin_id, "boats", "boat_id", boat_id, reason) is None:
        return None
    return _boat(connection, boat_id)


def set_listing_suspension(
    connection: psycopg.Connection, context: CheckContext, admin_id: int, listing_id: int, reason: str | None
) -> AdminListing | None:
    """published → suspended with a reason, or suspended → published again once the eligibility rule holds.
    Existing bookings are kept; a suspended listing cannot be booked or seen by customers."""
    with connection.transaction():
        row = connection.execute(
            f"""
            SELECT l.owner_id, l.status, l.moderation_note, eligibility.blockers
            FROM trip_listings l {eligibility.ELIGIBILITY}
            WHERE l.listing_id = %s AND NOT l.is_showcase
            FOR NO KEY UPDATE OF l
            """,
            (listing_id,),
        ).fetchone()
        if row is None:
            return None
        owner_id, status, note, blockers = row
        if reason is not None and not (status == "suspended" and note == reason):
            if status == "suspended":
                raise ReviewRefused(ALREADY_SUSPENDED)
            if status != "published":
                raise ReviewRefused(NOT_PUBLISHED)
            connection.execute(
                "UPDATE trip_listings SET status = 'suspended', moderation_note = %s, updated_at = now() "
                "WHERE listing_id = %s",
                (reason, listing_id),
            )
            _record(connection, admin_id, owner_id, "suspended", reason, listing_id=listing_id)
        elif reason is None and status == "suspended":
            if blockers:
                raise ReviewRefused(STILL_BLOCKED.format(", ".join(blockers)))
            connection.execute(
                "UPDATE trip_listings SET status = 'published', moderation_note = NULL, updated_at = now() "
                "WHERE listing_id = %s",
                (listing_id,),
            )
            _record(connection, admin_id, owner_id, "restored", None, listing_id=listing_id)
    return get_listing(connection, context, listing_id)
