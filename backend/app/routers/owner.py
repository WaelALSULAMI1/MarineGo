from typing import Annotated, NoReturn

import psycopg
from fastapi import APIRouter, Depends, HTTPException, Path, Response, status

from app import listings, marinas, passengers, users
from app.auth import ROLE_ERROR_RESPONSES, Connection, require_role
from app.document_storage import DocumentStorage, get_document_storage
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.listings import ListingInput, OwnerListing, StatusAction
from app.marinas import Marina, UnknownMarina
from app.passengers import PassengerManifest
from app.routers.trips import BIGINT_MAX
from app.users import OwnerSummary, UserAccount

router = APIRouter(
    prefix="/owner",
    tags=["boat owner"],
    responses={**ROLE_ERROR_RESPONSES, **VALIDATION_ERROR_RESPONSES},
)

BoatOwner = Annotated[UserAccount, Depends(require_role("boat_owner"))]
ListingId = Annotated[int, Path(gt=0, le=BIGINT_MAX)]
Storage = Annotated[DocumentStorage, Depends(get_document_storage)]


def remove_file_quietly(storage: DocumentStorage, key: str) -> None:
    """Deletes a file whose database row is already gone. A failure leaves an unreferenced file, never a broken row."""
    try:
        storage.delete(key)
    except OSError:
        pass

NOT_FOUND = "Listing not found"
SHOWCASE_READ_ONLY = "Showcase listings cannot be changed"
WRONG_STATUS = "This action is not allowed for the listing's current status"
HAS_BOOKINGS = "Listings with bookings cannot be deleted; archive it instead"
INCOMPLETE = "Complete the listing details and upload every required document before submitting"

NOT_FOUND_RESPONSE = {status.HTTP_404_NOT_FOUND: {"model": ErrorResponse, "description": NOT_FOUND}}
CHANGE_RESPONSES = {
    **NOT_FOUND_RESPONSE,
    status.HTTP_409_CONFLICT: {"model": ErrorResponse, "description": "Not allowed in the current status"},
}


def owner_id_of(owner: UserAccount) -> int:
    if owner.owner_id is None:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "You do not have permission for this action")
    return owner.owner_id


def _refuse_change(connection: psycopg.Connection, owner_id: int, listing_id: int) -> NoReturn:
    """Explains why a change matched no row. Other owners' listings are reported as not found."""
    listing = listings.get_listing(connection, owner_id, listing_id)
    if listing is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, NOT_FOUND)
    raise HTTPException(status.HTTP_409_CONFLICT, SHOWCASE_READ_ONLY if listing.is_showcase else WRONG_STATUS)


@router.get("/summary")
def read_owner_summary(owner: BoatOwner, connection: Connection) -> OwnerSummary:
    return users.owner_summary(connection, owner)


@router.get("/marinas")
def list_marinas(owner: BoatOwner, connection: Connection) -> list[Marina]:
    """The registered departure marinas a listing can use."""
    return marinas.active_marinas(connection)


@router.get("/listings")
def list_own_listings(owner: BoatOwner, connection: Connection) -> list[OwnerListing]:
    return listings.list_listings(connection, owner_id_of(owner))


@router.get("/listings/{listing_id}/manifest", responses=NOT_FOUND_RESPONSE)
def read_passenger_manifest(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> PassengerManifest:
    """Passengers of the listing's upcoming departures, booking by booking, read-only. Cancelled bookings are left
    out. Shows passenger names and the last characters of their ID, never the customers' accounts or payments."""
    try:
        return passengers.get_manifest(connection, owner_id_of(owner), listing_id)
    except passengers.ListingNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, NOT_FOUND) from error


@router.post("/listings", status_code=status.HTTP_201_CREATED)
def create_listing(body: ListingInput, owner: BoatOwner, connection: Connection) -> OwnerListing:
    """Creates a draft. It stays private until submitted for review and approved by an administrator."""
    try:
        return listings.create_listing(connection, owner_id_of(owner), body)
    except UnknownMarina as error:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, str(error)) from error


@router.get("/listings/{listing_id}", responses=NOT_FOUND_RESPONSE)
def read_own_listing(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> OwnerListing:
    listing = listings.get_listing(connection, owner_id_of(owner), listing_id)
    if listing is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, NOT_FOUND)
    return listing


@router.put("/listings/{listing_id}", responses=CHANGE_RESPONSES)
def update_listing(
    listing_id: ListingId, body: ListingInput, owner: BoatOwner, connection: Connection
) -> OwnerListing:
    """Edits a draft or rejected listing. A rejected listing returns to draft."""
    owner_id = owner_id_of(owner)
    try:
        listing = listings.update_listing(connection, owner_id, listing_id, body)
    except UnknownMarina as error:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, str(error)) from error
    if listing is None:
        _refuse_change(connection, owner_id, listing_id)
    return listing


def _change_status(
    connection: psycopg.Connection, owner: UserAccount, listing_id: int, action: StatusAction
) -> OwnerListing:
    owner_id = owner_id_of(owner)
    listing = listings.change_status(connection, owner_id, listing_id, action)
    if listing is None:
        _refuse_change(connection, owner_id, listing_id)
    return listing


@router.post("/listings/{listing_id}/submit", responses=CHANGE_RESPONSES)
def submit_listing(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> OwnerListing:
    """Draft or rejected → pending_review, once the details and every required document are present.

    Only an administrator can then approve or reject it.
    """
    owner_id = owner_id_of(owner)
    listing = listings.change_status(connection, owner_id, listing_id, "submit")
    if listing is not None:
        return listing
    current = listings.get_listing(connection, owner_id, listing_id)
    if current is not None and not current.is_showcase and current.status in listings.TRANSITIONS["submit"][0]:
        raise HTTPException(status.HTTP_409_CONFLICT, INCOMPLETE)
    _refuse_change(connection, owner_id, listing_id)


@router.post("/listings/{listing_id}/withdraw", responses=CHANGE_RESPONSES)
def withdraw_listing(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> OwnerListing:
    """pending_review → draft, so the owner can edit it again."""
    return _change_status(connection, owner, listing_id, "withdraw")


@router.post("/listings/{listing_id}/archive", responses=CHANGE_RESPONSES)
def archive_listing(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> OwnerListing:
    """Any status except archived → archived. Hides an approved listing from customers."""
    return _change_status(connection, owner, listing_id, "archive")


@router.post("/listings/{listing_id}/restore", responses=CHANGE_RESPONSES)
def restore_listing(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> OwnerListing:
    """archived → draft. It must be submitted and approved again before customers see it."""
    return _change_status(connection, owner, listing_id, "restore")


@router.delete("/listings/{listing_id}", status_code=status.HTTP_204_NO_CONTENT, responses=CHANGE_RESPONSES)
def delete_listing(
    listing_id: ListingId, owner: BoatOwner, connection: Connection, storage: Storage
) -> Response:
    """Permanently deletes a draft and its documents. Listings that were ever submitted should be archived."""
    owner_id = owner_id_of(owner)
    try:
        storage_keys = listings.delete_listing(connection, owner_id, listing_id)
    except psycopg.errors.ForeignKeyViolation as error:
        raise HTTPException(status.HTTP_409_CONFLICT, HAS_BOOKINGS) from error
    if storage_keys is None:
        _refuse_change(connection, owner_id, listing_id)
    for key in storage_keys:
        remove_file_quietly(storage, key)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
