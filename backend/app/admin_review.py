"""Administrator review of submitted listings and their documents (Issue #7).

The decision is made by a person. The automatic checks here only look at the stored file and at the expiry
date the owner entered: they cannot tell whether a document is genuine, and nothing is checked with a
government authority. Every decision first locks the listing row, in the same order as the owner's document
changes, so it always sees the current documents. `version` columns let a decision based on an older state
be refused instead of overwriting a newer one.
"""

from dataclasses import dataclass
from datetime import date, datetime, time
from decimal import Decimal
from typing import Annotated, Literal, Self

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, ConfigDict, Field, computed_field, field_validator, model_validator

from app.document_storage import DocumentContentType, DocumentStorage
from app.documents import REQUIRED_DOCUMENT_TYPES, DocumentType, FileLocation, ValidationStatus
from app.listings import clean_text, minutes_between
from app.trips import BookingType, TripType
from app.users import ListingStatus

Decision = Literal["approved", "rejected"]
ReviewableStatus = Literal["pending_review", "approved", "rejected"]
CheckCode = Literal["file_present", "file_type", "file_size", "expiry_date"]
CheckResult = Literal["passed", "warning", "failed"]
ExpiryState = Literal["not_provided", "valid", "expiring_soon", "expired"]
DocumentFilter = Literal["awaiting_review", "rejected", "incomplete", "all_approved"]
ApprovalBlocker = Literal["not_pending", "documents_missing", "documents_not_approved", "documents_failed_checks"]

# Listings an administrator can open: submitted and not taken back by the owner. Drafts and archived
# listings stay private to their owner; showcase content has no documents to review.
REVIEWABLE: tuple[ReviewableStatus, ...] = ("pending_review", "approved", "rejected")
NOTE_LENGTH = (5, 1000)
VERSION_MAX = 2_147_483_647
QUEUE_LIMIT = 200

# Document types whose expiry date must be entered before approval. Empty because no project document says
# which documents must carry one; add types here once the team confirms the rule.
EXPIRY_REQUIRED_TYPES: tuple[DocumentType, ...] = ()

NOT_UNDER_REVIEW = "Only listings waiting for review can be decided"
LISTING_CHANGED = "The listing changed since you opened it; reload it and review it again"
DOCUMENT_CHANGED = "The document changed since you opened it; reload it and review it again"
CHECKS_FAILED = "The document does not pass the file and date checks, so it cannot be approved"
APPROVAL_BLOCKED = "Every required document must be uploaded, approved and pass the file and date checks"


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


class DocumentReview(BaseModel):
    """An administrator's decision on one document. The reviewer and time come from the server."""

    model_config = ConfigDict(extra="forbid")

    decision: Decision
    note: str | None = Field(default=None, description="Required when rejecting: what the owner must correct.")
    expected_version: Version

    @field_validator("note")
    @classmethod
    def valid_note(cls, value: str | None) -> str | None:
        return _clean_note(value)

    @model_validator(mode="after")
    def rejection_is_explained(self) -> Self:
        if self.decision == "rejected" and self.note is None:
            raise ValueError("a note is required when rejecting a document")
        return self


class ListingApproval(BaseModel):
    model_config = ConfigDict(extra="forbid")

    expected_version: Version


class ListingRejection(BaseModel):
    model_config = ConfigDict(extra="forbid")

    reason: str = Field(description="Shown to the owner: what must change before the listing is submitted again.")
    expected_version: Version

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


class AdminDocument(BaseModel):
    document_type: DocumentType
    has_file: bool
    file_name: str | None = None
    content_type: DocumentContentType | None = None
    size_bytes: int | None = None
    expiry_date: date | None = None
    validation_status: ValidationStatus | None = Field(default=None, description="None if never uploaded.")
    review_note: str | None = None
    uploaded_at: datetime | None = None
    reviewed_at: datetime | None = None
    reviewer_name: str | None = None
    version: int | None = None
    expiry_state: ExpiryState
    checks: list[DocumentCheck]

    @computed_field(description="Worst check result. 'passed' only means the file and dates look right.")
    @property
    def format_checks(self) -> CheckResult:
        results = {check.result for check in self.checks}
        return "failed" if "failed" in results else "warning" if "warning" in results else "passed"


class _DocumentRow(BaseModel):
    document_id: int
    document_type: DocumentType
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


class Operator(BaseModel):
    """The boat owner's business. The owner's email and Firebase identity are not included."""

    business_name: str
    business_name_en: str | None
    owner_name: str
    contact_number: str | None


class LastReview(BaseModel):
    decision: Decision
    note: str | None
    reviewed_at: datetime
    reviewer_name: str


class ReviewEvent(BaseModel):
    document_type: DocumentType | None = Field(description="None for a decision on the whole listing.")
    document_uploaded_at: datetime | None = Field(description="Which upload of the document was reviewed.")
    decision: Decision
    note: str | None
    reviewer_name: str
    created_at: datetime


class _ListingFields(BaseModel):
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
    version: int
    created_at: datetime
    updated_at: datetime
    submitted_at: datetime | None


class _ListingRow(_ListingFields):
    business_name: str
    business_name_en: str | None
    owner_name: str
    contact_number: str | None
    review_decision: Decision | None
    review_note: str | None
    reviewed_at: datetime | None
    reviewer_name: str | None


def approval_blockers(status: str, documents: list[AdminDocument]) -> list[ApprovalBlocker]:
    blockers: list[ApprovalBlocker] = []
    if status != "pending_review":
        blockers.append("not_pending")
    if any(not document.has_file for document in documents):
        blockers.append("documents_missing")
    uploaded = [document for document in documents if document.has_file]
    if any(document.validation_status != "approved" for document in uploaded):
        blockers.append("documents_not_approved")
    if any(document.format_checks == "failed" for document in uploaded):
        blockers.append("documents_failed_checks")
    return blockers


class AdminListing(_ListingFields):
    operator: Operator
    last_review: LastReview | None
    documents: list[AdminDocument] = Field(description="One entry per required document type, uploaded or not.")
    history: list[ReviewEvent] = Field(description="Every administrator decision on this listing, newest first.")

    @computed_field
    @property
    def duration_minutes(self) -> int | None:
        if self.start_time is None or self.end_time is None:
            return None
        return minutes_between(self.start_time, self.end_time)

    @computed_field(description="Why the listing cannot be approved now. Empty when it can.")
    @property
    def approval_blockers(self) -> list[ApprovalBlocker]:
        return approval_blockers(self.status, self.documents)


class QueueItem(BaseModel):
    id: int
    title: str
    title_en: str | None
    trip_type: TripType
    marina_name: str
    marina_name_en: str | None
    status: ListingStatus
    business_name: str
    business_name_en: str | None
    owner_name: str
    submitted_at: datetime | None
    updated_at: datetime
    reviewed_at: datetime | None
    documents_approved: int
    documents_pending_review: int
    documents_rejected: int
    documents_missing: int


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


def _to_document(document_type: DocumentType, row: _DocumentRow | None, context: CheckContext) -> AdminDocument:
    if row is None:
        return AdminDocument(
            document_type=document_type,
            has_file=False,
            expiry_state="not_provided",
            checks=[DocumentCheck(code="file_present", result="failed")],
        )
    state = expiry_state(row.expiry_date, context)
    return AdminDocument(
        **row.model_dump(exclude={"document_id", "storage_key"}),
        has_file=row.storage_key is not None,
        expiry_state=state,
        checks=_checks(row, state, context),
    )


# --- Queries -------------------------------------------------------------------------------------

LISTING_QUERY = """
    SELECT l.listing_id AS id, l.title, l.title_en, l.description, l.description_en, l.boat_details, l.trip_type,
        l.booking_type, l.price AS price_sar, l.capacity, lm.marina_name, lm.marina_name_en, lm.marina_maps_url,
        l.start_time, l.end_time, l.cover_image,
        l.status, l.version, l.created_at, l.updated_at, l.submitted_at,
        o.business_name, o.business_name_en, owner_user.full_name AS owner_name, o.contact_number,
        l.review_decision, l.review_note, l.reviewed_at, reviewer.full_name AS reviewer_name
    FROM trip_listings l
    JOIN listing_marinas lm ON lm.listing_id = l.listing_id
    JOIN boat_owners o ON o.owner_id = l.owner_id
    JOIN users owner_user ON owner_user.user_id = o.user_id
    LEFT JOIN administrators a ON a.admin_id = l.reviewed_by_admin_id
    LEFT JOIN users reviewer ON reviewer.user_id = a.user_id
    WHERE l.listing_id = %(listing_id)s AND NOT l.is_showcase AND l.status = ANY(%(reviewable)s)
"""

DOCUMENTS_QUERY = """
    SELECT d.document_id, d.document_type, d.storage_key, d.file_name, d.content_type, d.size_bytes, d.expiry_date,
        d.validation_status, d.review_note, d.uploaded_at, d.reviewed_at, reviewer.full_name AS reviewer_name,
        d.version
    FROM documents d
    LEFT JOIN administrators a ON a.admin_id = d.reviewed_by_admin_id
    LEFT JOIN users reviewer ON reviewer.user_id = a.user_id
    WHERE d.listing_id = %(listing_id)s AND d.document_type = ANY(%(types)s)
"""

HISTORY_QUERY = """
    SELECT e.document_type, e.document_uploaded_at, e.decision, e.note, reviewer.full_name AS reviewer_name,
        e.created_at
    FROM review_events e
    JOIN administrators a ON a.admin_id = e.admin_id
    JOIN users reviewer ON reviewer.user_id = a.user_id
    WHERE e.listing_id = %s
    ORDER BY e.created_at DESC, e.event_id DESC
"""

QUEUE_QUERY = """
    WITH queue AS (
        SELECT l.listing_id AS id, l.title, l.title_en, l.trip_type, lm.marina_name, lm.marina_name_en, l.status, o.business_name, o.business_name_en,
            u.full_name AS owner_name, l.submitted_at, l.updated_at, l.reviewed_at,
            count(*) FILTER (WHERE d.storage_key IS NOT NULL AND d.validation_status = 'approved')
                AS documents_approved,
            count(*) FILTER (WHERE d.storage_key IS NOT NULL AND d.validation_status = 'pending_review')
                AS documents_pending_review,
            count(*) FILTER (
                WHERE d.storage_key IS NOT NULL AND d.validation_status IN ('rejected', 'format_invalid')
            ) AS documents_rejected,
            %(required_count)s - count(*) FILTER (WHERE d.storage_key IS NOT NULL) AS documents_missing
        FROM trip_listings l
        JOIN listing_marinas lm ON lm.listing_id = l.listing_id
        JOIN boat_owners o ON o.owner_id = l.owner_id
        JOIN users u ON u.user_id = o.user_id
        LEFT JOIN documents d ON d.listing_id = l.listing_id AND d.document_type = ANY(%(required)s)
        WHERE NOT l.is_showcase AND l.status = ANY(%(statuses)s)
        GROUP BY l.listing_id, lm.marina_name, lm.marina_name_en, o.owner_id, u.user_id
    )
    SELECT * FROM queue
    WHERE {document_filter}
    ORDER BY status = 'pending_review' DESC,
        CASE WHEN status = 'pending_review' THEN submitted_at END ASC NULLS LAST,
        updated_at DESC, id DESC
    LIMIT %(limit)s
"""

# Fixed SQL fragments chosen by the filter name; no request text is ever placed in the query.
DOCUMENT_FILTERS: dict[DocumentFilter, str] = {
    "awaiting_review": "documents_pending_review > 0",
    "rejected": "documents_rejected > 0",
    "incomplete": "documents_missing > 0",
    "all_approved": "documents_approved = %(required_count)s",
}


def list_queue(
    connection: psycopg.Connection,
    status: ReviewableStatus | None = None,
    document_filter: DocumentFilter | None = None,
) -> list[QueueItem]:
    """Submitted listings, oldest waiting first, then the most recently decided."""
    query = QUEUE_QUERY.format(document_filter=DOCUMENT_FILTERS[document_filter] if document_filter else "TRUE")
    params = {
        "statuses": [status] if status else list(REVIEWABLE),
        "required": list(REQUIRED_DOCUMENT_TYPES),
        "required_count": len(REQUIRED_DOCUMENT_TYPES),
        "limit": QUEUE_LIMIT,
    }
    with connection.cursor(row_factory=class_row(QueueItem)) as cursor:
        return cursor.execute(query, params).fetchall()


def _document_rows(
    connection: psycopg.Connection, listing_id: int, types: tuple[DocumentType, ...], *, lock: bool = False
) -> dict[DocumentType, _DocumentRow]:
    query = DOCUMENTS_QUERY + (" FOR UPDATE OF d" if lock else "")
    with connection.cursor(row_factory=class_row(_DocumentRow)) as cursor:
        rows = cursor.execute(query, {"listing_id": listing_id, "types": list(types)}).fetchall()
    return {row.document_type: row for row in rows}


def _documents(
    connection: psycopg.Connection, listing_id: int, context: CheckContext, *, lock: bool = False
) -> list[AdminDocument]:
    rows = _document_rows(connection, listing_id, REQUIRED_DOCUMENT_TYPES, lock=lock)
    return [_to_document(kind, rows.get(kind), context) for kind in REQUIRED_DOCUMENT_TYPES]


def get_listing(connection: psycopg.Connection, context: CheckContext, listing_id: int) -> AdminListing | None:
    with connection.cursor(row_factory=class_row(_ListingRow)) as cursor:
        row = cursor.execute(LISTING_QUERY, {"listing_id": listing_id, "reviewable": list(REVIEWABLE)}).fetchone()
    if row is None:
        return None
    with connection.cursor(row_factory=class_row(ReviewEvent)) as cursor:
        history = cursor.execute(HISTORY_QUERY, (listing_id,)).fetchall()
    last_review = None
    if row.review_decision is not None and row.reviewed_at is not None and row.reviewer_name is not None:
        last_review = LastReview(
            decision=row.review_decision,
            note=row.review_note,
            reviewed_at=row.reviewed_at,
            reviewer_name=row.reviewer_name,
        )
    return AdminListing(
        **row.model_dump(include=set(_ListingFields.model_fields)),
        operator=Operator(**row.model_dump(include=set(Operator.model_fields))),
        last_review=last_review,
        documents=_documents(connection, listing_id, context),
        history=history,
    )


def _is_reviewable(connection: psycopg.Connection, listing_id: int) -> bool:
    row = connection.execute(
        "SELECT 1 FROM trip_listings WHERE listing_id = %s AND NOT is_showcase AND status = ANY(%s)",
        (listing_id, list(REVIEWABLE)),
    ).fetchone()
    return row is not None


def get_document(
    connection: psycopg.Connection, context: CheckContext, listing_id: int, document_type: DocumentType
) -> AdminDocument | None:
    if not _is_reviewable(connection, listing_id):
        return None
    rows = _document_rows(connection, listing_id, (document_type,))
    return _to_document(document_type, rows.get(document_type), context)


def find_file(connection: psycopg.Connection, listing_id: int, document_type: DocumentType) -> FileLocation | None:
    with connection.cursor(row_factory=class_row(FileLocation)) as cursor:
        return cursor.execute(
            """
            SELECT d.storage_key, d.file_name, d.content_type
            FROM documents d
            JOIN trip_listings l ON l.listing_id = d.listing_id
            WHERE d.listing_id = %s AND d.document_type = %s AND d.storage_key IS NOT NULL
              AND NOT l.is_showcase AND l.status = ANY(%s)
            """,
            (listing_id, document_type, list(REVIEWABLE)),
        ).fetchone()


# --- Decisions -----------------------------------------------------------------------------------


def _lock_listing(connection: psycopg.Connection, listing_id: int) -> tuple[str, int, str | None] | None:
    """Locks the listing until the transaction ends. Owners lock the same row before changing documents."""
    return connection.execute(
        """
        SELECT status, version, review_note FROM trip_listings
        WHERE listing_id = %s AND NOT is_showcase AND status = ANY(%s)
        FOR UPDATE
        """,
        (listing_id, list(REVIEWABLE)),
    ).fetchone()


def _record(
    connection: psycopg.Connection,
    admin_id: int,
    listing_id: int,
    decision: Decision,
    note: str | None,
    document: _DocumentRow | None = None,
) -> None:
    connection.execute(
        """
        INSERT INTO review_events (listing_id, admin_id, document_type, document_uploaded_at, decision, note)
        VALUES (%s, %s, %s, %s, %s, %s)
        """,
        (
            listing_id,
            admin_id,
            document.document_type if document else None,
            document.uploaded_at if document else None,
            decision,
            note,
        ),
    )


def review_document(
    connection: psycopg.Connection,
    context: CheckContext,
    admin_id: int,
    listing_id: int,
    document_type: DocumentType,
    review: DocumentReview,
) -> AdminDocument | None:
    """Approves or rejects the current file of one document. Returns None if there is nothing to review."""
    with connection.transaction():
        locked = _lock_listing(connection, listing_id)
        if locked is None:
            return None
        row = _document_rows(connection, listing_id, (document_type,), lock=True).get(document_type)
        if row is None or row.storage_key is None:
            return None
        if row.validation_status == review.decision and row.review_note == review.note:
            return _to_document(document_type, row, context)  # The same request again: nothing to change.
        if locked[0] != "pending_review":
            raise ReviewRefused(NOT_UNDER_REVIEW)
        if row.version != review.expected_version:
            raise ReviewRefused(DOCUMENT_CHANGED)
        if review.decision == "approved" and _to_document(document_type, row, context).format_checks == "failed":
            raise ReviewRefused(CHECKS_FAILED)
        connection.execute(
            """
            UPDATE documents
            SET validation_status = %s, review_note = %s, reviewed_by_admin_id = %s, reviewed_at = now()
            WHERE document_id = %s
            """,
            (review.decision, review.note, admin_id, row.document_id),
        )
        _record(connection, admin_id, listing_id, review.decision, review.note, row)
        updated = _document_rows(connection, listing_id, (document_type,))[document_type]
    return _to_document(document_type, updated, context)


def _decide(
    connection: psycopg.Connection, admin_id: int, listing_id: int, decision: Decision, note: str | None
) -> None:
    connection.execute(
        """
        UPDATE trip_listings
        SET status = %(decision)s, review_decision = %(decision)s, review_note = %(note)s,
            reviewed_by_admin_id = %(admin_id)s, reviewed_at = now(), updated_at = now()
        WHERE listing_id = %(listing_id)s
        """,
        {"decision": decision, "note": note, "admin_id": admin_id, "listing_id": listing_id},
    )
    _record(connection, admin_id, listing_id, decision, note)


def approve_listing(
    connection: psycopg.Connection, context: CheckContext, admin_id: int, listing_id: int, approval: ListingApproval
) -> AdminListing | None:
    """pending_review → approved, only when every required document is approved and passes the checks."""
    with connection.transaction():
        locked = _lock_listing(connection, listing_id)
        if locked is None:
            return None
        status, version, _ = locked
        if status != "approved":  # Approving an approved listing again changes nothing.
            if status != "pending_review":
                raise ReviewRefused(NOT_UNDER_REVIEW)
            if version != approval.expected_version:
                raise ReviewRefused(LISTING_CHANGED)
            if approval_blockers(status, _documents(connection, listing_id, context, lock=True)):
                raise ReviewRefused(APPROVAL_BLOCKED)
            _decide(connection, admin_id, listing_id, "approved", None)
    return get_listing(connection, context, listing_id)


def reject_listing(
    connection: psycopg.Connection, context: CheckContext, admin_id: int, listing_id: int, rejection: ListingRejection
) -> AdminListing | None:
    """pending_review → rejected with a reason the owner sees. The owner can then correct and resubmit it."""
    with connection.transaction():
        locked = _lock_listing(connection, listing_id)
        if locked is None:
            return None
        status, version, note = locked
        if not (status == "rejected" and note == rejection.reason):  # The same rejection again changes nothing.
            if status != "pending_review":
                raise ReviewRefused(NOT_UNDER_REVIEW)
            if version != rejection.expected_version:
                raise ReviewRefused(LISTING_CHANGED)
            _decide(connection, admin_id, listing_id, "rejected", rejection.reason)
    return get_listing(connection, context, listing_id)
