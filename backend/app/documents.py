"""Listing documents uploaded by boat owners: metadata models and SQL.

The file is kept in private storage (app/document_storage.py); PostgreSQL holds its metadata and storage key.
Documents are checked manually by an administrator in Issue #7. Nothing here verifies them with any
government authority.
"""

from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone
from typing import Any, Literal

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, Field, computed_field

from app.document_storage import DocumentContentType

DocumentType = Literal["owner_id", "captain_license", "boat_license", "boat_registration"]
ValidationStatus = Literal["format_invalid", "pending_review", "approved", "rejected"]

# Every type defined in the schema must be uploaded before a listing can be submitted for review.
# Change this tuple if the project team decides some types are optional.
REQUIRED_DOCUMENT_TYPES: tuple[DocumentType, ...] = ("owner_id", "captain_license", "boat_license", "boat_registration")

# A document counts towards submission once it has a file and has not been refused; refused ones must be replaced.
USABLE = "d.storage_key IS NOT NULL AND d.validation_status IN ('pending_review', 'approved')"

# Saudi Arabia uses UTC+03:00 all year. Expiry dates are compared with the local date there.
SAUDI_TIME = timezone(timedelta(hours=3))


def saudi_today() -> date:
    return datetime.now(SAUDI_TIME).date()


class OwnerDocument(BaseModel):
    """What the owner sees about their document. The storage key and reviewer are never included."""

    document_type: DocumentType
    file_name: str | None
    content_type: DocumentContentType | None
    size_bytes: int | None
    expiry_date: date | None
    validation_status: ValidationStatus
    review_note: str | None = Field(description="The administrator's note, for example why the file was rejected.")
    uploaded_at: datetime
    reviewed_at: datetime | None

    @computed_field
    @property
    def has_file(self) -> bool:
        return self.file_name is not None


@dataclass(frozen=True)
class NewFile:
    storage_key: str
    file_name: str
    content_type: DocumentContentType
    size_bytes: int


@dataclass(frozen=True)
class FileLocation:
    storage_key: str
    file_name: str
    content_type: DocumentContentType


DOCUMENT_COLUMNS = """
    document_type, file_name, content_type, size_bytes, expiry_date, validation_status, review_note, uploaded_at,
    reviewed_at
"""


def lock_listing(connection: psycopg.Connection, owner_id: int, listing_id: int) -> tuple[str, bool] | None:
    """Returns the owner's listing status and showcase flag, locking the row until the transaction ends."""
    return connection.execute(
        "SELECT status, is_showcase FROM trip_listings WHERE listing_id = %s AND owner_id = %s FOR UPDATE",
        (listing_id, owner_id),
    ).fetchone()


def list_documents(connection: psycopg.Connection, listing_id: int) -> list[OwnerDocument]:
    with connection.cursor(row_factory=class_row(OwnerDocument)) as cursor:
        return cursor.execute(
            f"""
            SELECT {DOCUMENT_COLUMNS} FROM documents
            WHERE listing_id = %s
            ORDER BY array_position(%s::text[], document_type)
            """,
            (listing_id, list(REQUIRED_DOCUMENT_TYPES)),
        ).fetchall()


def save_document(
    connection: psycopg.Connection,
    listing_id: int,
    document_type: DocumentType,
    new_file: NewFile,
    expiry_date: date | None,
) -> tuple[OwnerDocument, bool, str | None]:
    """Adds the document or replaces the current one of the same type. Must run inside a transaction.

    A replacement starts a new review: any earlier decision is cleared. Returns the document, whether it
    replaced an existing one, and the storage key of the replaced file, which the caller deletes after
    the transaction commits.
    """
    previous = connection.execute(
        "SELECT document_id, storage_key FROM documents WHERE listing_id = %s AND document_type = %s FOR UPDATE",
        (listing_id, document_type),
    ).fetchone()
    values: dict[str, Any] = {
        "listing_id": listing_id,
        "document_type": document_type,
        "expiry_date": expiry_date,
        "storage_key": new_file.storage_key,
        "file_name": new_file.file_name,
        "content_type": new_file.content_type,
        "size_bytes": new_file.size_bytes,
    }
    with connection.cursor(row_factory=class_row(OwnerDocument)) as cursor:
        if previous is None:
            document = cursor.execute(
                f"""
                INSERT INTO documents (listing_id, document_type, expiry_date, storage_key, file_name,
                                       content_type, size_bytes)
                VALUES (%(listing_id)s, %(document_type)s, %(expiry_date)s, %(storage_key)s, %(file_name)s,
                        %(content_type)s, %(size_bytes)s)
                RETURNING {DOCUMENT_COLUMNS}
                """,
                values,
            ).fetchone()
        else:
            document = cursor.execute(
                f"""
                UPDATE documents
                SET expiry_date = %(expiry_date)s, storage_key = %(storage_key)s, file_name = %(file_name)s,
                    content_type = %(content_type)s, size_bytes = %(size_bytes)s,
                    validation_status = 'pending_review', reviewed_by_admin_id = NULL, reviewed_at = NULL,
                    review_note = NULL, uploaded_at = now()
                WHERE document_id = %(document_id)s
                RETURNING {DOCUMENT_COLUMNS}
                """,
                {**values, "document_id": previous[0]},
            ).fetchone()
    connection.execute("UPDATE trip_listings SET updated_at = now() WHERE listing_id = %s", (listing_id,))
    assert document is not None
    if previous is None:
        return document, False, None
    return document, True, previous[1]


def delete_document(
    connection: psycopg.Connection, listing_id: int, document_type: DocumentType
) -> tuple[bool, str | None]:
    """Removes the document row. Must run inside a transaction. Returns whether a row existed and its storage key."""
    row = connection.execute(
        "DELETE FROM documents WHERE listing_id = %s AND document_type = %s RETURNING storage_key",
        (listing_id, document_type),
    ).fetchone()
    if row is None:
        return False, None
    connection.execute("UPDATE trip_listings SET updated_at = now() WHERE listing_id = %s", (listing_id,))
    return True, row[0]


def find_file(
    connection: psycopg.Connection, owner_id: int, listing_id: int, document_type: DocumentType
) -> FileLocation | None:
    with connection.cursor(row_factory=class_row(FileLocation)) as cursor:
        return cursor.execute(
            """
            SELECT d.storage_key, d.file_name, d.content_type
            FROM documents d
            JOIN trip_listings l ON l.listing_id = d.listing_id
            WHERE d.listing_id = %s AND l.owner_id = %s AND d.document_type = %s AND d.storage_key IS NOT NULL
            """,
            (listing_id, owner_id, document_type),
        ).fetchone()


def storage_keys_for_listing(connection: psycopg.Connection, listing_id: int) -> list[str]:
    rows = connection.execute(
        "SELECT storage_key FROM documents WHERE listing_id = %s AND storage_key IS NOT NULL", (listing_id,)
    ).fetchall()
    return [row[0] for row in rows]
