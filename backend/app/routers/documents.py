"""Boat owners' listing documents: upload, list, download and delete.

Uploads are sent as the raw request body (no multipart form), so the file can be streamed to disk with a
size limit and no extra dependency. Every route checks the token, the boat owner role and that the listing
belongs to the signed-in owner.
"""

import os
import unicodedata
from datetime import date, datetime, timedelta, timezone
from typing import Annotated, Any
from urllib.parse import unquote

import psycopg
from fastapi import APIRouter, Depends, Header, HTTPException, Query, Request, Response, status
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import FileResponse

from app import documents, listings
from app.auth import ROLE_ERROR_RESPONSES, Connection
from app.config import Settings, get_settings
from app.document_storage import EXTENSIONS, DocumentContentType, DocumentTooLarge
from app.documents import DocumentType, NewFile, OwnerDocument
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.routers.owner import (
    NOT_FOUND,
    SHOWCASE_READ_ONLY,
    BoatOwner,
    ListingId,
    Storage,
    owner_id_of,
    remove_file_quietly,
)

router = APIRouter(
    prefix="/owner/listings",
    tags=["boat owner documents"],
    responses={**ROLE_ERROR_RESPONSES, **VALIDATION_ERROR_RESPONSES},
)

DOCUMENT_NOT_FOUND = "Document not found"
FILE_MISSING = "The document file is missing; upload it again"
DOCUMENTS_LOCKED = "Documents can only be changed while the listing is a draft or rejected"
UNSUPPORTED_TYPE = "Only PDF, JPEG and PNG files are accepted"
EXTENSION_MISMATCH = "The file name extension does not match the file type"
INVALID_NAME = "The file name contains characters that are not allowed"
NAME_TOO_LONG = "The file name is too long"
EMPTY_FILE = "The file is empty"
CONTENT_MISMATCH = "The file content is not a valid file of the declared type"
TOO_LARGE = "The file is larger than the allowed size"
INVALID_EXPIRY = "The expiry date must be between today and 20 years from now"
STORAGE_UNAVAILABLE = "Document storage is unavailable"

FILE_NAME_MAX_LENGTH = 150
EXPIRY_MAX_DAYS = 20 * 366
SAUDI_TIME = timezone(timedelta(hours=3))
ALL_EXTENSIONS = {extension for extensions in EXTENSIONS.values() for extension in extensions}
# Downloads are attachments that browsers must not sniff, cache or run as a page.
PRIVATE_FILE_HEADERS = {
    "X-Content-Type-Options": "nosniff",
    "Cache-Control": "no-store",
    "Content-Security-Policy": "sandbox",
}


def _error(code: int, description: str) -> dict[int | str, dict[str, Any]]:
    return {code: {"model": ErrorResponse, "description": description}}


CHANGE_RESPONSES = {
    **_error(status.HTTP_404_NOT_FOUND, "Listing or document not found"),
    **_error(status.HTTP_409_CONFLICT, "Documents cannot be changed in the listing's current status"),
}
UPLOAD_RESPONSES = {
    **CHANGE_RESPONSES,
    **_error(status.HTTP_413_CONTENT_TOO_LARGE, TOO_LARGE),
    **_error(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, UNSUPPORTED_TYPE),
    **_error(status.HTTP_503_SERVICE_UNAVAILABLE, STORAGE_UNAVAILABLE),
}


def _declared_type(content_type: str) -> DocumentContentType:
    declared = content_type.split(";")[0].strip().lower()
    if declared not in EXTENSIONS:
        raise HTTPException(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, UNSUPPORTED_TYPE)
    return declared  # type: ignore[return-value]


def _display_name(raw: str | None, document_type: DocumentType, declared: DocumentContentType) -> str:
    """The owner's file name, kept for display only. It is never used to build a path."""
    name = unquote(raw or "").replace("\\", "/").rsplit("/", 1)[-1]
    name = " ".join(name.split())
    if not name:
        return f"{document_type}{EXTENSIONS[declared][0]}"
    if any(unicodedata.category(character) in ("Cc", "Cf") for character in name):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, INVALID_NAME)
    if len(name) > FILE_NAME_MAX_LENGTH:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, NAME_TOO_LONG)
    extension = os.path.splitext(name)[1].lower()
    if extension not in ALL_EXTENSIONS:
        raise HTTPException(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, UNSUPPORTED_TYPE)
    if extension not in EXTENSIONS[declared]:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, EXTENSION_MISMATCH)
    return name


def _check_expiry(expiry_date: date | None) -> None:
    if expiry_date is None:
        return
    today = datetime.now(SAUDI_TIME).date()
    if not today <= expiry_date <= today + timedelta(days=EXPIRY_MAX_DAYS):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, INVALID_EXPIRY)


def _require_changeable(listing: tuple[str, bool] | None) -> None:
    """Documents may change only while the owner can edit the listing, so a listing under review or
    already approved never changes without a new administrator review."""
    if listing is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, NOT_FOUND)
    listing_status, is_showcase = listing
    if is_showcase:
        raise HTTPException(status.HTTP_409_CONFLICT, SHOWCASE_READ_ONLY)
    if listing_status not in listings.EDITABLE:
        raise HTTPException(status.HTTP_409_CONFLICT, DOCUMENTS_LOCKED)


def _check_changeable(connection: psycopg.Connection, owner_id: int, listing_id: int) -> None:
    with connection.transaction():
        _require_changeable(documents.lock_listing(connection, owner_id, listing_id))


def _save(
    connection: psycopg.Connection,
    owner_id: int,
    listing_id: int,
    document_type: DocumentType,
    new_file: NewFile,
    expiry_date: date | None,
) -> tuple[OwnerDocument, bool, str | None]:
    with connection.transaction():
        # Checked again under a row lock: the listing may have been submitted while the file was uploading.
        _require_changeable(documents.lock_listing(connection, owner_id, listing_id))
        return documents.save_document(connection, listing_id, document_type, new_file, expiry_date)


@router.get("/{listing_id}/documents", responses=_error(status.HTTP_404_NOT_FOUND, NOT_FOUND))
def list_listing_documents(listing_id: ListingId, owner: BoatOwner, connection: Connection) -> list[OwnerDocument]:
    if listings.get_listing(connection, owner_id_of(owner), listing_id) is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, NOT_FOUND)
    return documents.list_documents(connection, listing_id)


@router.put("/{listing_id}/documents/{document_type}", responses=UPLOAD_RESPONSES)
async def upload_document(
    listing_id: ListingId,
    document_type: DocumentType,
    request: Request,
    response: Response,
    owner: BoatOwner,
    connection: Connection,
    storage: Storage,
    settings: Annotated[Settings, Depends(get_settings)],
    content_type: Annotated[str, Header(description="application/pdf, image/jpeg or image/png")],
    x_document_name: Annotated[
        str | None, Header(description="Original file name, percent-encoded UTF-8. Display only.")
    ] = None,
    expiry_date: Annotated[date | None, Query(description="Optional expiry date printed on the document")] = None,
) -> OwnerDocument:
    """Uploads the document of this type for the listing, replacing the current one if there is one.

    The request body is the file itself. A replacement starts a new administrator review.
    Returns 201 for a new document and 200 for a replacement. An empty, corrupt or mismatched file,
    an invalid name or expiry date returns 422 with a `detail` message.
    """
    owner_id = owner_id_of(owner)
    declared = _declared_type(content_type)
    file_name = _display_name(x_document_name, document_type, declared)
    _check_expiry(expiry_date)
    max_bytes = settings.max_document_bytes
    length = request.headers.get("content-length", "")
    if length.isdigit() and int(length) > max_bytes:
        raise HTTPException(status.HTTP_413_CONTENT_TOO_LARGE, TOO_LARGE)
    await run_in_threadpool(_check_changeable, connection, owner_id, listing_id)

    try:
        stored = await storage.save(request.stream(), max_bytes)
    except DocumentTooLarge as error:
        raise HTTPException(status.HTTP_413_CONTENT_TOO_LARGE, TOO_LARGE) from error
    except OSError as error:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, STORAGE_UNAVAILABLE) from error
    if stored.size == 0 or stored.content_type != declared:
        remove_file_quietly(storage, stored.key)
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, EMPTY_FILE if stored.size == 0 else CONTENT_MISMATCH)

    new_file = NewFile(stored.key, file_name, declared, stored.size)
    try:
        document, replaced, old_key = await run_in_threadpool(
            _save, connection, owner_id, listing_id, document_type, new_file, expiry_date
        )
    except BaseException:
        # Nothing refers to the new file if the database change failed, so it is removed.
        remove_file_quietly(storage, stored.key)
        raise
    if old_key is not None:
        remove_file_quietly(storage, old_key)
    response.status_code = status.HTTP_200_OK if replaced else status.HTTP_201_CREATED
    return document


@router.get(
    "/{listing_id}/documents/{document_type}/file",
    response_class=FileResponse,
    responses=_error(status.HTTP_404_NOT_FOUND, DOCUMENT_NOT_FOUND),
)
def download_document(
    listing_id: ListingId, document_type: DocumentType, owner: BoatOwner, connection: Connection, storage: Storage
) -> FileResponse:
    """Sends the owner's own document as a download. There are no public document links."""
    location = documents.find_file(connection, owner_id_of(owner), listing_id, document_type)
    if location is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, DOCUMENT_NOT_FOUND)
    path = storage.path_for(location.storage_key)
    if not path.is_file():
        raise HTTPException(status.HTTP_404_NOT_FOUND, FILE_MISSING)
    return FileResponse(path, media_type=location.content_type, filename=location.file_name, headers=PRIVATE_FILE_HEADERS)


@router.delete(
    "/{listing_id}/documents/{document_type}",
    status_code=status.HTTP_204_NO_CONTENT,
    responses=CHANGE_RESPONSES,
)
def delete_document(
    listing_id: ListingId, document_type: DocumentType, owner: BoatOwner, connection: Connection, storage: Storage
) -> Response:
    owner_id = owner_id_of(owner)
    with connection.transaction():
        _require_changeable(documents.lock_listing(connection, owner_id, listing_id))
        existed, storage_key = documents.delete_document(connection, listing_id, document_type)
    if not existed:
        raise HTTPException(status.HTTP_404_NOT_FOUND, DOCUMENT_NOT_FOUND)
    if storage_key is not None:
        remove_file_quietly(storage, storage_key)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
