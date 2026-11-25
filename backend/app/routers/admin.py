"""Administrator endpoints: dashboard counts, the review queue and listing and document decisions.

Every route checks the Firebase token and that the role stored in PostgreSQL is administrator. The reviewer
and the review time are taken from the account and the database clock, never from the request.
"""

from typing import Annotated, Any, NoReturn

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import FileResponse

from app import admin_review, documents, users
from app.admin_review import (
    AdminDocument,
    AdminListing,
    CheckContext,
    DocumentFilter,
    DocumentReview,
    ListingApproval,
    ListingRejection,
    QueueItem,
    ReviewableStatus,
    ReviewRefused,
)
from app.auth import ROLE_ERROR_RESPONSES, Connection, require_role
from app.config import Settings, get_settings
from app.documents import DocumentType
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.routers.documents import DOCUMENT_NOT_FOUND, PRIVATE_FILE_HEADERS
from app.routers.owner import NOT_FOUND, ListingId, Storage
from app.users import AdminSummary, UserAccount

router = APIRouter(
    prefix="/admin",
    tags=["administrator"],
    responses={**ROLE_ERROR_RESPONSES, **VALIDATION_ERROR_RESPONSES},
)

Administrator = Annotated[UserAccount, Depends(require_role("administrator"))]

FILE_MISSING = "The document file is missing; the owner must upload it again"
FILE_DAMAGED = "The stored document file is damaged and cannot be opened"


def _error(code: int, description: str) -> dict[int | str, dict[str, Any]]:
    return {code: {"model": ErrorResponse, "description": description}}


NOT_FOUND_RESPONSE = _error(status.HTTP_404_NOT_FOUND, "Listing not found or not submitted for review")
DECISION_RESPONSES = {
    **NOT_FOUND_RESPONSE,
    **_error(status.HTTP_409_CONFLICT, "Not allowed in the current state, or the item changed since it was loaded"),
}


def get_check_context(settings: Annotated[Settings, Depends(get_settings)], storage: Storage) -> CheckContext:
    return CheckContext(
        storage=storage,
        max_bytes=settings.max_document_bytes,
        warning_days=settings.document_expiry_warning_days,
        today=documents.saudi_today(),
    )


Checks = Annotated[CheckContext, Depends(get_check_context)]


def _admin_id(admin: UserAccount) -> int:
    if admin.admin_id is None:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "You do not have permission for this action")
    return admin.admin_id


def _not_found() -> NoReturn:
    raise HTTPException(status.HTTP_404_NOT_FOUND, NOT_FOUND)


def _conflict(error: ReviewRefused) -> HTTPException:
    return HTTPException(status.HTTP_409_CONFLICT, str(error))


@router.get("/summary")
def read_admin_summary(admin: Administrator, connection: Connection) -> AdminSummary:
    return users.admin_summary(connection)


@router.get("/listings")
def list_review_queue(
    admin: Administrator,
    connection: Connection,
    listing_status: Annotated[ReviewableStatus | None, Query(alias="status")] = None,
    documents_filter: Annotated[
        DocumentFilter | None,
        Query(alias="documents", description="Only listings with a document in this state."),
    ] = None,
) -> list[QueueItem]:
    """Submitted listings, oldest waiting first. Drafts, archived and showcase listings are never included."""
    return admin_review.list_queue(connection, listing_status, documents_filter)


@router.get("/listings/{listing_id}", responses=NOT_FOUND_RESPONSE)
def read_listing(listing_id: ListingId, admin: Administrator, connection: Connection, checks: Checks) -> AdminListing:
    listing = admin_review.get_listing(connection, checks, listing_id)
    if listing is None:
        _not_found()
    return listing


@router.get("/listings/{listing_id}/documents/{document_type}", responses=NOT_FOUND_RESPONSE)
def read_document(
    listing_id: ListingId, document_type: DocumentType, admin: Administrator, connection: Connection, checks: Checks
) -> AdminDocument:
    document = admin_review.get_document(connection, checks, listing_id, document_type)
    if document is None:
        _not_found()
    return document


@router.get(
    "/listings/{listing_id}/documents/{document_type}/file",
    response_class=FileResponse,
    responses={
        **_error(status.HTTP_404_NOT_FOUND, DOCUMENT_NOT_FOUND),
        **_error(status.HTTP_409_CONFLICT, FILE_DAMAGED),
    },
)
def download_document(
    listing_id: ListingId, document_type: DocumentType, admin: Administrator, connection: Connection, storage: Storage
) -> FileResponse:
    """Sends a submitted listing's document for review, as a private attachment. There are no public links."""
    location = admin_review.find_file(connection, listing_id, document_type)
    if location is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, DOCUMENT_NOT_FOUND)
    stored = storage.inspect(location.storage_key)
    if stored is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, FILE_MISSING)
    if stored.content_type != location.content_type:
        raise HTTPException(status.HTTP_409_CONFLICT, FILE_DAMAGED)
    return FileResponse(
        storage.path_for(location.storage_key),
        media_type=location.content_type,
        filename=location.file_name,
        headers=PRIVATE_FILE_HEADERS,
    )


@router.post("/listings/{listing_id}/documents/{document_type}/review", responses=DECISION_RESPONSES)
def review_document(
    listing_id: ListingId,
    document_type: DocumentType,
    body: DocumentReview,
    admin: Administrator,
    connection: Connection,
    checks: Checks,
) -> AdminDocument:
    """Approves or rejects the current file of a document in a listing waiting for review.

    A rejection needs a note for the owner. An approval is refused while the file or expiry checks fail.
    `expected_version` must match the document's current `version`, so a replaced or already re-reviewed
    document is never decided on from an outdated screen (409). Sending the same decision again changes nothing.
    """
    try:
        document = admin_review.review_document(connection, checks, _admin_id(admin), listing_id, document_type, body)
    except ReviewRefused as error:
        raise _conflict(error) from error
    if document is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, DOCUMENT_NOT_FOUND)
    return document


@router.post("/listings/{listing_id}/approve", responses=DECISION_RESPONSES)
def approve_listing(
    listing_id: ListingId, body: ListingApproval, admin: Administrator, connection: Connection, checks: Checks
) -> AdminListing:
    """pending_review → approved, when every required document is approved and passes the checks.

    The listing then appears in the public trip list.
    """
    try:
        listing = admin_review.approve_listing(connection, checks, _admin_id(admin), listing_id, body)
    except ReviewRefused as error:
        raise _conflict(error) from error
    if listing is None:
        _not_found()
    return listing


@router.post("/listings/{listing_id}/reject", responses=DECISION_RESPONSES)
def reject_listing(
    listing_id: ListingId, body: ListingRejection, admin: Administrator, connection: Connection, checks: Checks
) -> AdminListing:
    """pending_review → rejected. The owner sees the reason, can correct the listing and submit it again."""
    try:
        listing = admin_review.reject_listing(connection, checks, _admin_id(admin), listing_id, body)
    except ReviewRefused as error:
        raise _conflict(error) from error
    if listing is None:
        _not_found()
    return listing
