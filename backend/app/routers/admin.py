"""Administrator endpoints: dashboard counts, verification of owners, boats, captains and documents, and
moderation of published listings. There is no per-listing approval: owners publish eligible listings themselves.

Every route checks the Firebase token and that the role stored in PostgreSQL is administrator. The reviewer
and the review time are taken from the account and the database clock, never from the request.
"""

from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Path, Query, status
from fastapi.responses import FileResponse

from app import admin_review, documents, users
from app.admin_review import (
    AdminBoat,
    AdminDocument,
    AdminListing,
    BoatReview,
    CheckContext,
    DocumentReview,
    ModerationItem,
    OwnerDetail,
    OwnerOverview,
    Reason,
    ReviewRefused,
    VerificationRequest,
)
from app.auth import ROLE_ERROR_RESPONSES, Connection, require_role
from app.config import Settings, get_settings
from app.eligibility import BoatStatus, OwnerStatus
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.routers.documents import DOCUMENT_NOT_FOUND, PRIVATE_FILE_HEADERS, DocumentId
from app.routers.owner import BoatId, ListingId, Storage
from app.routers.trips import BIGINT_MAX
from app.users import AdminSummary, ListingStatus, UserAccount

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


OwnerId = Annotated[int, Path(gt=0, le=BIGINT_MAX)]

NOT_FOUND = "Not found"
NOT_FOUND_RESPONSE = _error(status.HTTP_404_NOT_FOUND, NOT_FOUND)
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


def _found[T](item: T | None) -> T:
    if item is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, NOT_FOUND)
    return item


def _conflict(error: ReviewRefused) -> HTTPException:
    return HTTPException(status.HTTP_409_CONFLICT, str(error))


@router.get("/summary")
def read_admin_summary(admin: Administrator, connection: Connection) -> AdminSummary:
    return users.admin_summary(connection)


@router.get("/verification-requests")
def list_verification_requests(admin: Administrator, connection: Connection) -> list[VerificationRequest]:
    """New identity documents, boats, boat documents and captain licenses, and renewals, oldest first."""
    return admin_review.list_requests(connection)


@router.get("/documents/{document_id}", responses=NOT_FOUND_RESPONSE)
def read_document(
    document_id: DocumentId, admin: Administrator, connection: Connection, checks: Checks
) -> AdminDocument:
    return _found(admin_review.get_document(connection, checks, document_id))


@router.get(
    "/documents/{document_id}/file",
    response_class=FileResponse,
    responses={
        **_error(status.HTTP_404_NOT_FOUND, DOCUMENT_NOT_FOUND),
        **_error(status.HTTP_409_CONFLICT, FILE_DAMAGED),
    },
)
def download_document(
    document_id: DocumentId, admin: Administrator, connection: Connection, storage: Storage
) -> FileResponse:
    """Sends a document for review as a private attachment. There are no public links."""
    location = documents.find_file(connection, document_id)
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


@router.post("/documents/{document_id}/review", responses=DECISION_RESPONSES)
def review_document(
    document_id: DocumentId, body: DocumentReview, admin: Administrator, connection: Connection, checks: Checks
) -> AdminDocument:
    """Approves or rejects a version waiting for review, or revokes an approved one (a note is required unless
    approving). Approving a renewal replaces the earlier approved version; rejecting it leaves that version in
    force. `expected_version` must match the document's `version` (409 otherwise)."""
    try:
        return _found(admin_review.review_document(connection, checks, _admin_id(admin), document_id, body))
    except ReviewRefused as error:
        raise _conflict(error) from error


@router.get("/owners")
def list_owners(
    admin: Administrator,
    connection: Connection,
    owner_status: Annotated[OwnerStatus | None, Query(alias="status")] = None,
) -> list[OwnerOverview]:
    return admin_review.list_owners(connection, owner_status)


@router.get("/owners/{owner_id}", responses=NOT_FOUND_RESPONSE)
def read_owner(owner_id: OwnerId, admin: Administrator, connection: Connection, checks: Checks) -> OwnerDetail:
    """The owner's verification, boats, captains, every document version and decision history."""
    return _found(admin_review.get_owner(connection, checks, owner_id))


@router.post("/owners/{owner_id}/suspend", responses=DECISION_RESPONSES)
def suspend_owner(
    owner_id: OwnerId, body: Reason, admin: Administrator, connection: Connection, checks: Checks
) -> OwnerDetail:
    """The owner cannot publish and none of their listings can be booked until restored. Nothing is deleted."""
    try:
        return _found(admin_review.set_owner_suspension(connection, checks, _admin_id(admin), owner_id, body.reason))
    except ReviewRefused as error:
        raise _conflict(error) from error


@router.post("/owners/{owner_id}/restore", responses=NOT_FOUND_RESPONSE)
def restore_owner(owner_id: OwnerId, admin: Administrator, connection: Connection, checks: Checks) -> OwnerDetail:
    return _found(admin_review.set_owner_suspension(connection, checks, _admin_id(admin), owner_id, None))


@router.get("/boats")
def list_boats(
    admin: Administrator,
    connection: Connection,
    boat_status: Annotated[BoatStatus | None, Query(alias="status")] = None,
) -> list[AdminBoat]:
    return admin_review.list_boats(connection, boat_status)


@router.post("/boats/{boat_id}/review", responses=DECISION_RESPONSES)
def review_boat(boat_id: BoatId, body: BoatReview, admin: Administrator, connection: Connection) -> AdminBoat:
    """Approves or rejects the boat's name, registration number and capacity. The boat is verified once this and
    its license and registration documents are approved."""
    try:
        return _found(admin_review.review_boat(connection, _admin_id(admin), boat_id, body))
    except ReviewRefused as error:
        raise _conflict(error) from error


@router.post("/boats/{boat_id}/suspend", responses=DECISION_RESPONSES)
def suspend_boat(boat_id: BoatId, body: Reason, admin: Administrator, connection: Connection) -> AdminBoat:
    try:
        return _found(admin_review.set_boat_suspension(connection, _admin_id(admin), boat_id, body.reason))
    except ReviewRefused as error:
        raise _conflict(error) from error


@router.post("/boats/{boat_id}/restore", responses=NOT_FOUND_RESPONSE)
def restore_boat(boat_id: BoatId, admin: Administrator, connection: Connection) -> AdminBoat:
    return _found(admin_review.set_boat_suspension(connection, _admin_id(admin), boat_id, None))


@router.get("/listings")
def list_listings(
    admin: Administrator,
    connection: Connection,
    listing_status: Annotated[ListingStatus | None, Query(alias="status")] = None,
) -> list[ModerationItem]:
    """Owners' listings for moderation, with what currently blocks each one. Not an approval queue."""
    return admin_review.list_listings(connection, listing_status)


@router.get("/listings/{listing_id}", responses=NOT_FOUND_RESPONSE)
def read_listing(listing_id: ListingId, admin: Administrator, connection: Connection, checks: Checks) -> AdminListing:
    return _found(admin_review.get_listing(connection, checks, listing_id))


@router.post("/listings/{listing_id}/suspend", responses=DECISION_RESPONSES)
def suspend_listing(
    listing_id: ListingId, body: Reason, admin: Administrator, connection: Connection, checks: Checks
) -> AdminListing:
    """published → suspended: hidden from customers and not bookable. Existing bookings are kept."""
    try:
        listing = admin_review.set_listing_suspension(connection, checks, _admin_id(admin), listing_id, body.reason)
        return _found(listing)
    except ReviewRefused as error:
        raise _conflict(error) from error


@router.post("/listings/{listing_id}/restore", responses=DECISION_RESPONSES)
def restore_listing(
    listing_id: ListingId, admin: Administrator, connection: Connection, checks: Checks
) -> AdminListing:
    """suspended → published, only while the owner, boat and captain still meet the requirements."""
    try:
        return _found(admin_review.set_listing_suspension(connection, checks, _admin_id(admin), listing_id, None))
    except ReviewRefused as error:
        raise _conflict(error) from error
