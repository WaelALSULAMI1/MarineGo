from collections.abc import Callable
from typing import Annotated, Any, NoReturn

import psycopg
from fastapi import APIRouter, Depends, HTTPException, Path, Response, status
from fastapi.responses import JSONResponse
from pydantic import BaseModel

from app import bookings, fleet, listings, marinas, passengers, users
from app.auth import ROLE_ERROR_RESPONSES, Connection, require_role
from app.bookings import OwnerCancellation
from app.document_storage import DocumentStorage, get_document_storage
from app.eligibility import Blocker
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.escrow import EscrowRefused
from app.fleet import Boat, BoatInput, BookedCapacity, Captain, CaptainInput, InUse, UnknownBoat, UnknownCaptain
from app.listings import BookedListingChange, ListingInput, NotPublishable, OwnerListing, StatusAction
from app.marinas import Marina, UnknownMarina
from app.passengers import PassengerManifest
from app.routers.bookings import BOOKING_NOT_FOUND, BUSY, CANNOT_CANCEL
from app.routers.trips import BIGINT_MAX
from app.users import OwnerSummary, UserAccount

router = APIRouter(
    prefix="/owner",
    tags=["boat owner"],
    responses={**ROLE_ERROR_RESPONSES, **VALIDATION_ERROR_RESPONSES},
)

BoatOwner = Annotated[UserAccount, Depends(require_role("boat_owner"))]
ListingId = Annotated[int, Path(gt=0, le=BIGINT_MAX)]
BoatId = Annotated[int, Path(gt=0, le=BIGINT_MAX)]
BookingId = Annotated[int, Path(gt=0, le=BIGINT_MAX)]
CaptainId = Annotated[int, Path(gt=0, le=BIGINT_MAX)]
Storage = Annotated[DocumentStorage, Depends(get_document_storage)]

NOT_FOUND = "Listing not found"
SHOWCASE_READ_ONLY = "Showcase listings cannot be changed"
WRONG_STATUS = "This action is not allowed for the listing's current status"
HAS_BOOKINGS = "Listings with bookings cannot be deleted; archive it instead"
BOOKED_CHANGE = (
    "This trip has upcoming bookings: its times, booking type, trip type, marina, boat and captain cannot change, "
    "amenities can only be added, and its capacity cannot be lower than the seats already booked on a departure"
)
BOAT_NOT_FOUND = "Boat not found"
CAPTAIN_NOT_FOUND = "Captain not found"
UNKNOWN_BOAT = "Choose one of your registered boats"
UNKNOWN_CAPTAIN = "Choose one of your registered captains"
IN_USE = "A published listing or an upcoming booking uses it; unpublish the listing, or wait until its bookings are over"
BOAT_CAPACITY_BOOKED = "The capacity cannot be lower than the seats already booked on an upcoming trip with this boat"
DUPLICATE = "You already registered this"

NOT_FOUND_RESPONSE = {status.HTTP_404_NOT_FOUND: {"model": ErrorResponse, "description": NOT_FOUND}}
CHANGE_RESPONSES = {
    **NOT_FOUND_RESPONSE,
    status.HTTP_409_CONFLICT: {"model": ErrorResponse, "description": "Not allowed in the current status"},
}


def remove_file_quietly(storage: DocumentStorage, key: str) -> None:
    """Deletes a file whose database row is already gone. A failure leaves an unreferenced file, never a broken row."""
    try:
        storage.delete(key)
    except OSError:
        pass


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


class NotPublishableResponse(BaseModel):
    detail: str
    blockers: list[Blocker]


def _reference_error(error: Exception) -> HTTPException:
    messages = {UnknownMarina: str(error), UnknownBoat: UNKNOWN_BOAT, UnknownCaptain: UNKNOWN_CAPTAIN}
    return HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, messages[type(error)])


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


BOOKING_ACTION_RESPONSES = {
    status.HTTP_404_NOT_FOUND: {"model": ErrorResponse, "description": BOOKING_NOT_FOUND},
    status.HTTP_409_CONFLICT: {"model": ErrorResponse, "description": "Not allowed in the booking's current state"},
    status.HTTP_503_SERVICE_UNAVAILABLE: {"model": ErrorResponse, "description": BUSY},
}


def _booking_action(connection: psycopg.Connection, owner_id: int, action: Callable[[], int]) -> PassengerManifest:
    """Runs an action on a booking of the owner's listings and returns that listing's updated manifest."""
    try:
        listing_id = action()
    except bookings.BookingNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, BOOKING_NOT_FOUND) from error
    except bookings.CannotCancel as error:
        raise HTTPException(status.HTTP_409_CONFLICT, CANNOT_CANCEL) from error
    except EscrowRefused as error:
        raise HTTPException(status.HTTP_409_CONFLICT, str(error)) from error
    except bookings.DepartureBusy as error:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, BUSY) from error
    return passengers.get_manifest(connection, owner_id, listing_id)


@router.post("/bookings/{booking_id}/confirm-completion", responses=BOOKING_ACTION_RESPONSES)
def confirm_trip_completion(booking_id: BookingId, owner: BoatOwner, connection: Connection) -> PassengerManifest:
    """After the trip's scheduled end, the owner confirms that a paid booking's trip took place. The simulated
    payment stays held: it is released only when the customer confirms too, and never by the owner."""
    owner_id = owner_id_of(owner)
    return _booking_action(connection, owner_id, lambda: bookings.confirm_by_owner(connection, owner_id, booking_id))


@router.post("/bookings/{booking_id}/cancel", responses=BOOKING_ACTION_RESPONSES)
def cancel_booking(
    booking_id: BookingId, body: OwnerCancellation, owner: BoatOwner, connection: Connection
) -> PassengerManifest:
    """Cancels a booking of the owner's listing before departure, with a reason sent to the customer. A held
    simulated payment is refunded to the customer in full."""
    owner_id = owner_id_of(owner)
    return _booking_action(
        connection, owner_id, lambda: bookings.cancel_by_owner(connection, owner_id, booking_id, body.reason)
    )


@router.post("/listings", status_code=status.HTTP_201_CREATED)
def create_listing(body: ListingInput, owner: BoatOwner, connection: Connection) -> OwnerListing:
    """Creates a draft. It stays private until the owner publishes it (POST .../publish)."""
    try:
        return listings.create_listing(connection, owner_id_of(owner), body)
    except (UnknownMarina, UnknownBoat, UnknownCaptain) as error:
        raise _reference_error(error) from error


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
    """Edits a draft. Unpublish a published listing first. While upcoming bookings hold seats, the schedule, booking
    type and marina stay as booked and the capacity cannot drop below the seats booked on a departure (409)."""
    owner_id = owner_id_of(owner)
    try:
        listing = listings.update_listing(connection, owner_id, listing_id, body)
    except (UnknownMarina, UnknownBoat, UnknownCaptain) as error:
        raise _reference_error(error) from error
    except BookedListingChange as error:
        raise HTTPException(status.HTTP_409_CONFLICT, BOOKED_CHANGE) from error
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


@router.post(
    "/listings/{listing_id}/publish",
    responses={**CHANGE_RESPONSES, status.HTTP_409_CONFLICT: {"model": NotPublishableResponse}},
)
def publish_listing(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> Any:
    """draft → published, immediately, when the account, boat and captain are verified and the details complete.

    Otherwise 409 with `blockers`, the codes of what is missing. No administrator approval is needed per listing.
    """
    owner_id = owner_id_of(owner)
    try:
        listing = listings.publish(connection, owner_id, listing_id)
    except NotPublishable as error:
        return JSONResponse(
            status_code=status.HTTP_409_CONFLICT,
            content={"detail": "The listing cannot be published yet", "blockers": error.blockers},
        )
    if listing is None:
        _refuse_change(connection, owner_id, listing_id)
    return listing


@router.post("/listings/{listing_id}/unpublish", responses=CHANGE_RESPONSES)
def unpublish_listing(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> OwnerListing:
    """published → draft, hidden from customers so it can be edited. Existing bookings are kept."""
    return _change_status(connection, owner, listing_id, "unpublish")


@router.post("/listings/{listing_id}/archive", responses=CHANGE_RESPONSES)
def archive_listing(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> OwnerListing:
    """Draft or published → archived. Hides a published listing from customers; bookings are kept."""
    return _change_status(connection, owner, listing_id, "archive")


@router.post("/listings/{listing_id}/restore", responses=CHANGE_RESPONSES)
def restore_listing(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> OwnerListing:
    """archived → draft. It must be published again before customers see it."""
    return _change_status(connection, owner, listing_id, "restore")


@router.delete("/listings/{listing_id}", status_code=status.HTTP_204_NO_CONTENT, responses=CHANGE_RESPONSES)
def delete_listing(
    listing_id: ListingId, owner: BoatOwner, connection: Connection, storage: Storage
) -> Response:
    """Permanently deletes a draft. Listings with bookings cannot be deleted and should be archived."""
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


@router.get("/boats")
def list_boats(owner: BoatOwner, connection: Connection) -> list[Boat]:
    """The owner's registered boats with their verification status."""
    return fleet.list_boats(connection, owner_id_of(owner))


@router.post("/boats", status_code=status.HTTP_201_CREATED, responses=CHANGE_RESPONSES)
def register_boat(body: BoatInput, owner: BoatOwner, connection: Connection) -> Boat:
    """Registers a boat for review. Upload its license and registration, then an administrator verifies it."""
    try:
        return fleet.create_boat(connection, owner_id_of(owner), body)
    except psycopg.errors.UniqueViolation as error:
        raise HTTPException(status.HTTP_409_CONFLICT, DUPLICATE) from error


@router.put("/boats/{boat_id}", responses=CHANGE_RESPONSES)
def update_boat(boat_id: BoatId, body: BoatInput, owner: BoatOwner, connection: Connection) -> Boat:
    """Changing the name, registration number or capacity sends the boat back to review; other details do not."""
    try:
        boat = fleet.update_boat(connection, owner_id_of(owner), boat_id, body)
    except psycopg.errors.UniqueViolation as error:
        raise HTTPException(status.HTTP_409_CONFLICT, DUPLICATE) from error
    except BookedCapacity as error:
        raise HTTPException(status.HTTP_409_CONFLICT, BOAT_CAPACITY_BOOKED) from error
    if boat is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, BOAT_NOT_FOUND)
    return boat


@router.post("/boats/{boat_id}/archive", status_code=status.HTTP_204_NO_CONTENT, responses=CHANGE_RESPONSES)
def archive_boat(boat_id: BoatId, owner: BoatOwner, connection: Connection) -> Response:
    try:
        archived = fleet.archive_boat(connection, owner_id_of(owner), boat_id)
    except InUse as error:
        raise HTTPException(status.HTTP_409_CONFLICT, IN_USE) from error
    if not archived:
        raise HTTPException(status.HTTP_404_NOT_FOUND, BOAT_NOT_FOUND)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/captains")
def list_captains(owner: BoatOwner, connection: Connection) -> list[Captain]:
    return fleet.list_captains(connection, owner_id_of(owner))


@router.post("/captains", status_code=status.HTTP_201_CREATED, responses=CHANGE_RESPONSES)
def register_captain(body: CaptainInput, owner: BoatOwner, connection: Connection) -> Captain:
    """Registers a captain, or the owner as captain. Upload their license for an administrator to verify."""
    try:
        return fleet.create_captain(connection, owner_id_of(owner), owner.full_name, body)
    except psycopg.errors.UniqueViolation as error:
        raise HTTPException(status.HTTP_409_CONFLICT, DUPLICATE) from error


@router.post("/captains/{captain_id}/archive", status_code=status.HTTP_204_NO_CONTENT, responses=CHANGE_RESPONSES)
def archive_captain(captain_id: CaptainId, owner: BoatOwner, connection: Connection) -> Response:
    try:
        archived = fleet.archive_captain(connection, owner_id_of(owner), captain_id)
    except InUse as error:
        raise HTTPException(status.HTTP_409_CONFLICT, IN_USE) from error
    if not archived:
        raise HTTPException(status.HTTP_404_NOT_FOUND, CAPTAIN_NOT_FOUND)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
