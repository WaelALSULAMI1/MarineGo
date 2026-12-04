"""Boat owners' verification documents: upload, list, download and withdraw.

Identity documents belong to the owner account, licenses and registrations to a registered boat, and captain
licenses to a captain. Each upload is a new version waiting for an administrator; an approved version stays in
force until a newer one is approved. Uploads are sent as the raw request body (no multipart form), so the file
can be streamed to disk with a size limit and no extra dependency.
"""

import os
import unicodedata
from datetime import date, timedelta
from typing import Annotated, Any
from urllib.parse import unquote

import psycopg
from fastapi import APIRouter, Depends, Header, HTTPException, Path, Query, Request, Response, status
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import FileResponse

from app import documents, fleet
from app.auth import ROLE_ERROR_RESPONSES, Connection
from app.config import Settings, get_settings
from app.document_storage import EXTENSIONS, DocumentContentType, DocumentStorage, DocumentTooLarge
from app.documents import BoatDocumentType, DocumentType, NewFile, OwnerDocument, Subject
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.routers.owner import BoatId, BoatOwner, CaptainId, Storage, owner_id_of, remove_file_quietly
from app.routers.trips import BIGINT_MAX

router = APIRouter(
    prefix="/owner",
    tags=["boat owner documents"],
    responses={**ROLE_ERROR_RESPONSES, **VALIDATION_ERROR_RESPONSES},
)

DocumentId = Annotated[int, Path(gt=0, le=BIGINT_MAX)]

DOCUMENT_NOT_FOUND = "Document not found"
BOAT_NOT_FOUND = "Boat not found"
CAPTAIN_NOT_FOUND = "Captain not found"
FILE_MISSING = "The document file is missing; upload it again"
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
ALL_EXTENSIONS = {extension for extensions in EXTENSIONS.values() for extension in extensions}
# Downloads are attachments that browsers must not sniff, cache or run as a page.
PRIVATE_FILE_HEADERS = {
    "X-Content-Type-Options": "nosniff",
    "Cache-Control": "no-store",
    "Content-Security-Policy": "sandbox",
}


def _error(code: int, description: str) -> dict[int | str, dict[str, Any]]:
    return {code: {"model": ErrorResponse, "description": description}}


UPLOAD_RESPONSES = {
    **_error(status.HTTP_404_NOT_FOUND, "Boat or captain not found"),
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
    today = documents.saudi_today()
    if not today <= expiry_date <= today + timedelta(days=EXPIRY_MAX_DAYS):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, INVALID_EXPIRY)


def _save(
    connection: psycopg.Connection, subject: Subject, new_file: NewFile, expiry_date: date | None
) -> tuple[OwnerDocument, str | None]:
    with connection.transaction():
        # Checked again inside the transaction: the boat or captain may have been archived during the upload.
        fleet.ensure_usable(connection, subject.owner_id, subject.boat_id, subject.captain_id)
        return documents.save_document(connection, subject, new_file, expiry_date)


async def _upload(
    subject: Subject,
    request: Request,
    response: Response,
    connection: psycopg.Connection,
    storage: DocumentStorage,
    settings: Settings,
    content_type: str,
    file_name_header: str | None,
    expiry_date: date | None,
) -> OwnerDocument:
    declared = _declared_type(content_type)
    file_name = _display_name(file_name_header, subject.document_type, declared)
    _check_expiry(expiry_date)
    max_bytes = settings.max_document_bytes
    length = request.headers.get("content-length", "")
    if length.isdigit() and int(length) > max_bytes:
        raise HTTPException(status.HTTP_413_CONTENT_TOO_LARGE, TOO_LARGE)
    await run_in_threadpool(fleet.ensure_usable, connection, subject.owner_id, subject.boat_id, subject.captain_id)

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
        document, old_key = await run_in_threadpool(_save, connection, subject, new_file, expiry_date)
    except BaseException:
        # Nothing refers to the new file if the database change failed, so it is removed.
        remove_file_quietly(storage, stored.key)
        raise
    if old_key is not None:
        remove_file_quietly(storage, old_key)
    response.status_code = status.HTTP_200_OK if old_key is not None else status.HTTP_201_CREATED
    return document


Settings_ = Annotated[Settings, Depends(get_settings)]
ContentType = Annotated[str, Header(alias="content-type", description="application/pdf, image/jpeg or image/png")]
DocumentName = Annotated[
    str | None, Header(alias="x-document-name", description="Original file name, percent-encoded UTF-8. Display only.")
]
ExpiryDate = Annotated[date | None, Query(description="Optional expiry date printed on the document")]
UPLOAD_DOC = """The request body is the file itself. It becomes the version waiting for an administrator, replacing
    an earlier upload still waiting (200) or added as a new version (201); an approved version stays in force until
    this one is approved. An empty, corrupt or mismatched file, an invalid name or expiry date returns 422."""


@router.put("/documents/owner_id", responses=UPLOAD_RESPONSES, description=f"Identity document. {UPLOAD_DOC}")
async def upload_identity_document(
    request: Request, response: Response, owner: BoatOwner, connection: Connection, storage: Storage,
    settings: Settings_, content_type: ContentType, x_document_name: DocumentName = None,
    expiry_date: ExpiryDate = None,
) -> OwnerDocument:
    subject = Subject(owner_id_of(owner), "owner_id")
    return await _upload(
        subject, request, response, connection, storage, settings, content_type, x_document_name, expiry_date
    )


@router.put(
    "/boats/{boat_id}/documents/{document_type}", responses=UPLOAD_RESPONSES, description=f"Boat document. {UPLOAD_DOC}"
)
async def upload_boat_document(
    boat_id: BoatId, document_type: BoatDocumentType, request: Request, response: Response, owner: BoatOwner,
    connection: Connection, storage: Storage, settings: Settings_, content_type: ContentType,
    x_document_name: DocumentName = None, expiry_date: ExpiryDate = None,
) -> OwnerDocument:
    subject = Subject(owner_id_of(owner), document_type, boat_id=boat_id)
    try:
        return await _upload(
            subject, request, response, connection, storage, settings, content_type, x_document_name, expiry_date
        )
    except fleet.UnknownBoat as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, BOAT_NOT_FOUND) from error


@router.put("/captains/{captain_id}/license", responses=UPLOAD_RESPONSES, description=f"Captain license. {UPLOAD_DOC}")
async def upload_captain_license(
    captain_id: CaptainId, request: Request, response: Response, owner: BoatOwner, connection: Connection,
    storage: Storage, settings: Settings_, content_type: ContentType, x_document_name: DocumentName = None,
    expiry_date: ExpiryDate = None,
) -> OwnerDocument:
    subject = Subject(owner_id_of(owner), "captain_license", captain_id=captain_id)
    try:
        return await _upload(
            subject, request, response, connection, storage, settings, content_type, x_document_name, expiry_date
        )
    except fleet.UnknownCaptain as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, CAPTAIN_NOT_FOUND) from error


@router.get("/documents")
def list_documents(owner: BoatOwner, connection: Connection) -> list[OwnerDocument]:
    """Every version of the owner's identity, boat and captain documents, newest first, with review results."""
    return documents.list_documents(connection, owner_id_of(owner))


@router.get(
    "/documents/{document_id}/file",
    response_class=FileResponse,
    responses=_error(status.HTTP_404_NOT_FOUND, DOCUMENT_NOT_FOUND),
)
def download_document(
    document_id: DocumentId, owner: BoatOwner, connection: Connection, storage: Storage
) -> FileResponse:
    """Sends the owner's own document as a download. There are no public document links."""
    location = documents.find_file(connection, document_id, owner_id_of(owner))
    if location is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, DOCUMENT_NOT_FOUND)
    path = storage.path_for(location.storage_key)
    if not path.is_file():
        raise HTTPException(status.HTTP_404_NOT_FOUND, FILE_MISSING)
    return FileResponse(path, media_type=location.content_type, filename=location.file_name, headers=PRIVATE_FILE_HEADERS)


@router.delete(
    "/documents/{document_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    responses=_error(status.HTTP_404_NOT_FOUND, "No version of this document is waiting for review"),
)
def withdraw_document(document_id: DocumentId, owner: BoatOwner, connection: Connection, storage: Storage) -> Response:
    """Withdraws a version still waiting for review. Reviewed versions are kept as history."""
    existed, storage_key = documents.withdraw_document(connection, owner_id_of(owner), document_id)
    if not existed:
        raise HTTPException(status.HTTP_404_NOT_FOUND, DOCUMENT_NOT_FOUND)
    if storage_key is not None:
        remove_file_quietly(storage, storage_key)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
