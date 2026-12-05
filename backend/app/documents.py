"""Verification documents of an owner account, a registered boat or a captain: metadata and SQL.

The file is kept in private storage (app/document_storage.py); PostgreSQL holds its metadata and storage key.
Each upload is a new version waiting for an administrator. An approved version is never overwritten: it stays
in force until a newer version is approved, so a renewal under review or rejected does not remove it.
Documents uploaded per listing before migration 0010 keep their `listing_id` and are history only.
"""

from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone
from typing import Literal

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel, Field

from app.document_storage import DocumentContentType

DocumentType = Literal["owner_id", "captain_license", "boat_license", "boat_registration"]
BoatDocumentType = Literal["boat_license", "boat_registration"]
ValidationStatus = Literal["format_invalid", "pending_review", "approved", "rejected", "revoked", "superseded"]

# Saudi Arabia uses UTC+03:00 all year. Expiry dates are compared with the local date there.
SAUDI_TIME = timezone(timedelta(hours=3))


def saudi_today() -> date:
    return datetime.now(SAUDI_TIME).date()


@dataclass(frozen=True)
class Subject:
    """Whose document it is: the owner's identity, one of their boats, or one of their captains."""

    owner_id: int
    document_type: DocumentType
    boat_id: int | None = None
    captain_id: int | None = None

    @property
    def condition(self) -> str:
        return (
            "d.listing_id IS NULL AND d.owner_id = %(owner_id)s AND d.document_type = %(document_type)s"
            " AND d.boat_id IS NOT DISTINCT FROM %(boat_id)s AND d.captain_id IS NOT DISTINCT FROM %(captain_id)s"
        )

    @property
    def params(self) -> dict[str, object]:
        return {
            "owner_id": self.owner_id,
            "document_type": self.document_type,
            "boat_id": self.boat_id,
            "captain_id": self.captain_id,
        }


class OwnerDocument(BaseModel):
    """What the owner sees about a document version. The storage key and reviewer are never included."""

    id: int
    document_type: DocumentType
    boat_id: int | None
    captain_id: int | None
    file_name: str
    content_type: DocumentContentType
    size_bytes: int
    expiry_date: date | None
    validation_status: ValidationStatus
    review_note: str | None = Field(description="The administrator's note, for example why the file was rejected.")
    uploaded_at: datetime
    reviewed_at: datetime | None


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
    d.document_id AS id, d.document_type, d.boat_id, d.captain_id, d.file_name, d.content_type, d.size_bytes,
    d.expiry_date, d.validation_status, d.review_note, d.uploaded_at, d.reviewed_at
"""


def list_documents(connection: psycopg.Connection, owner_id: int) -> list[OwnerDocument]:
    """Every version of the owner's account, boat and captain documents, newest first."""
    with connection.cursor(row_factory=class_row(OwnerDocument)) as cursor:
        return cursor.execute(
            f"""
            SELECT {DOCUMENT_COLUMNS} FROM documents d
            WHERE d.owner_id = %s AND d.listing_id IS NULL
            ORDER BY d.uploaded_at DESC, d.document_id DESC
            """,
            (owner_id,),
        ).fetchall()


def save_document(
    connection: psycopg.Connection, subject: Subject, new_file: NewFile, expiry_date: date | None
) -> tuple[OwnerDocument, str | None]:
    """Stores the upload as the version waiting for review. Must run inside a transaction.

    A version still waiting for review is replaced; approved versions are never touched. Returns the document
    and the storage key of the replaced file, which the caller deletes after the transaction commits.
    """
    # One upload per owner at a time, so two uploads cannot both create a waiting version.
    connection.execute("SELECT 1 FROM boat_owners WHERE owner_id = %s FOR NO KEY UPDATE", (subject.owner_id,))
    values = {
        **subject.params,
        "expiry_date": expiry_date,
        "storage_key": new_file.storage_key,
        "file_name": new_file.file_name,
        "content_type": new_file.content_type,
        "size_bytes": new_file.size_bytes,
    }
    previous = connection.execute(
        f"SELECT d.document_id, d.storage_key FROM documents d WHERE {subject.condition} "
        "AND d.validation_status = 'pending_review' FOR UPDATE",
        subject.params,
    ).fetchone()
    with connection.cursor(row_factory=class_row(OwnerDocument)) as cursor:
        if previous is None:
            document = cursor.execute(
                f"""
                INSERT INTO documents AS d (owner_id, boat_id, captain_id, document_type, expiry_date, storage_key,
                                           file_name, content_type, size_bytes)
                VALUES (%(owner_id)s, %(boat_id)s, %(captain_id)s, %(document_type)s, %(expiry_date)s,
                        %(storage_key)s, %(file_name)s, %(content_type)s, %(size_bytes)s)
                RETURNING {DOCUMENT_COLUMNS}
                """,
                values,
            ).fetchone()
        else:
            document = cursor.execute(
                f"""
                UPDATE documents AS d
                SET expiry_date = %(expiry_date)s, storage_key = %(storage_key)s, file_name = %(file_name)s,
                    content_type = %(content_type)s, size_bytes = %(size_bytes)s, uploaded_at = now()
                WHERE d.document_id = %(document_id)s
                RETURNING {DOCUMENT_COLUMNS}
                """,
                {**values, "document_id": previous[0]},
            ).fetchone()
    assert document is not None
    return document, None if previous is None else previous[1]


def withdraw_document(connection: psycopg.Connection, owner_id: int, document_id: int) -> tuple[bool, str | None]:
    """Removes a version still waiting for review. Returns whether it existed and its storage key."""
    row = connection.execute(
        """
        DELETE FROM documents
        WHERE document_id = %s AND owner_id = %s AND listing_id IS NULL AND validation_status = 'pending_review'
        RETURNING storage_key
        """,
        (document_id, owner_id),
    ).fetchone()
    return (False, None) if row is None else (True, row[0])


def find_file(connection: psycopg.Connection, document_id: int, owner_id: int | None = None) -> FileLocation | None:
    """The stored file of a document; limited to the owner's own documents when `owner_id` is given."""
    with connection.cursor(row_factory=class_row(FileLocation)) as cursor:
        return cursor.execute(
            """
            SELECT storage_key, file_name, content_type FROM documents
            WHERE document_id = %(document_id)s AND storage_key IS NOT NULL
              AND (%(owner_id)s::bigint IS NULL OR owner_id = %(owner_id)s)
            """,
            {"document_id": document_id, "owner_id": owner_id},
        ).fetchone()


def storage_keys_for_listing(connection: psycopg.Connection, listing_id: int) -> list[str]:
    """Files of the documents uploaded for a listing before migration 0010, deleted with the draft."""
    rows = connection.execute(
        "SELECT storage_key FROM documents WHERE listing_id = %s AND storage_key IS NOT NULL", (listing_id,)
    ).fetchall()
    return [row[0] for row in rows]
