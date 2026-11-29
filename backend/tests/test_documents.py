"""Listing document uploads against a real PostgreSQL schema, real signed tokens and temporary file storage."""

from collections.abc import Iterator
from datetime import date, timedelta
from pathlib import Path
from typing import Any
from urllib.parse import quote

import psycopg
import pytest
from fastapi.testclient import TestClient

from app import documents
from app.document_storage import PNG_SIGNATURE, DocumentStorage, detect_content_type
from app.migrations import DEMO_SEED_FILE, SHOWCASE_SEED_FILE, load_seed
from app.routers import documents as documents_router
from tests.test_auth import register_customer, register_owner
from tests.test_owner_listings import (  # noqa: F401  (trusted_certificates is an autouse fixture)
    CUSTOMER,
    OTHER_OWNER,
    OTHER_OWNER_UID,
    OWNER,
    SHOWCASE_OWNER,
    auth_settings,
    build_client,
    create,
    set_status,
    trusted_certificates,
)

PDF = b"%PDF-1.7\n1 0 obj << /Type /Catalog >> endobj\ntrailer << /Root 1 0 R >>\n%%EOF\n"
JPEG = b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00" + b"\x11" * 64 + b"\xff\xd9"
PNG = PNG_SIGNATURE + b"\x00\x00\x00\rIHDR" + b"\x00" * 17 + b"\x00\x00\x00\x00IEND\xaeB`\x82"
SAMPLES = {"application/pdf": (PDF, "licence.pdf"), "image/jpeg": (JPEG, "licence.jpg"), "image/png": (PNG, "licence.png")}
ALL_TYPES = ["owner_id", "captain_license", "boat_license", "boat_registration"]


@pytest.fixture
def client(db: psycopg.Connection) -> Iterator[TestClient]:
    with build_client(db, auth_settings()) as test_client:
        register_owner(test_client)
        yield test_client


@pytest.fixture
def listing_id(client: TestClient) -> int:
    return create(client)["id"]


def upload(
    client: TestClient,
    listing_id: int,
    document_type: str = "owner_id",
    content: Any = PDF,
    content_type: str = "application/pdf",
    name: str | None = "licence.pdf",
    headers: dict[str, str] = OWNER,
    expiry_date: str | None = None,
) -> Any:
    request_headers = {**headers, "Content-Type": content_type}
    if name is not None:
        request_headers["X-Document-Name"] = quote(name)
    return client.put(
        f"/owner/listings/{listing_id}/documents/{document_type}",
        content=content,
        headers=request_headers,
        params={"expiry_date": expiry_date} if expiry_date else None,
    )


def stored_files(directory: Path) -> dict[str, bytes]:
    return {path.name: path.read_bytes() for path in directory.iterdir()} if directory.exists() else {}


def document_rows(db: psycopg.Connection) -> list[tuple[Any, ...]]:
    return db.execute(
        "SELECT document_type, storage_key, file_name, content_type, size_bytes, validation_status FROM documents"
    ).fetchall()


# --- Uploading -----------------------------------------------------------------------------------


@pytest.mark.parametrize("content_type", list(SAMPLES))
def test_valid_upload_stores_the_file_privately_and_its_metadata(
    client: TestClient, db: psycopg.Connection, listing_id: int, document_storage_dir: Path, content_type: str
) -> None:
    content, name = SAMPLES[content_type]

    response = upload(client, listing_id, content=content, content_type=content_type, name=name)

    assert response.status_code == 201, response.text
    body = response.json()
    assert body == {
        "document_type": "owner_id",
        "file_name": name,
        "content_type": content_type,
        "size_bytes": len(content),
        "expiry_date": None,
        "validation_status": "pending_review",
        "review_note": None,
        "uploaded_at": body["uploaded_at"],
        "reviewed_at": None,
        "has_file": True,
    }
    files = stored_files(document_storage_dir)
    [(key, saved)] = files.items()
    assert saved == content
    assert len(key) == 32 and name not in key
    assert document_rows(db) == [("owner_id", key, name, content_type, len(content), "pending_review")]
    assert key not in response.text


def test_arabic_file_name_and_expiry_date_are_kept(client: TestClient, listing_id: int) -> None:
    expiry = (date.today() + timedelta(days=400)).isoformat()

    response = upload(client, listing_id, "captain_license", name="رخصة القبطان 2026.pdf", expiry_date=expiry)

    assert response.status_code == 201
    assert response.json()["file_name"] == "رخصة القبطان 2026.pdf"
    assert response.json()["expiry_date"] == expiry


def test_missing_file_name_gets_a_safe_default(client: TestClient, listing_id: int) -> None:
    response = upload(client, listing_id, "boat_license", content=PNG, content_type="image/png", name=None)

    assert response.json()["file_name"] == "boat_license.png"


def test_documents_are_listed_and_update_the_listing(client: TestClient, listing_id: int) -> None:
    upload(client, listing_id, "boat_registration")
    upload(client, listing_id, "owner_id")

    listed = client.get(f"/owner/listings/{listing_id}/documents", headers=OWNER).json()
    listing = client.get(f"/owner/listings/{listing_id}", headers=OWNER).json()

    assert [item["document_type"] for item in listed] == ["owner_id", "boat_registration"]
    assert listing["missing_documents"] == ["captain_license", "boat_license"]
    assert "submit" not in listing["allowed_actions"]


def test_all_required_documents_allow_submitting_for_review(client: TestClient, listing_id: int) -> None:
    for document_type in ALL_TYPES:
        assert upload(client, listing_id, document_type).status_code == 201

    listing = client.get(f"/owner/listings/{listing_id}", headers=OWNER).json()
    submitted = client.post(f"/owner/listings/{listing_id}/submit", headers=OWNER)

    assert listing["missing_documents"] == []
    assert "submit" in listing["allowed_actions"]
    assert submitted.json()["status"] == "pending_review"


# --- Rejected files ------------------------------------------------------------------------------


@pytest.mark.parametrize(
    ("content", "content_type", "name", "status"),
    [
        pytest.param(PDF, "text/plain", "notes.txt", 415, id="unsupported-declared-type"),
        pytest.param(PDF, "application/x-msdownload", "setup.exe", 415, id="executable-type"),
        pytest.param(PDF, "application/pdf", "setup.exe", 415, id="executable-extension"),
        pytest.param(PDF, "application/pdf", "licence", 415, id="no-extension"),
        pytest.param(PDF, "application/pdf", "licence.png", 422, id="extension-does-not-match-type"),
        pytest.param(PNG, "application/pdf", "licence.pdf", 422, id="png-content-declared-pdf"),
        pytest.param(PDF, "image/png", "licence.png", 422, id="pdf-content-declared-png"),
        pytest.param(b"<html><script>alert(1)</script></html>", "application/pdf", "page.pdf", 422, id="html-as-pdf"),
        pytest.param(b"MZ\x90\x00" + b"\x00" * 60, "image/jpeg", "photo.jpg", 422, id="executable-as-jpeg"),
        pytest.param(PDF[:-8], "application/pdf", "licence.pdf", 422, id="truncated-pdf"),
        pytest.param(JPEG[:-2], "image/jpeg", "licence.jpg", 422, id="truncated-jpeg"),
        pytest.param(PNG[:-12], "image/png", "licence.png", 422, id="truncated-png"),
        pytest.param(b"", "application/pdf", "licence.pdf", 422, id="empty"),
        pytest.param(PDF, "application/pdf", "bad\x01name.pdf", 422, id="control-character-in-name"),
        pytest.param(PDF, "application/pdf", "x" * 147 + ".pdf", 422, id="name-too-long"),
    ],
)
def test_invalid_files_are_rejected_and_nothing_is_kept(
    client: TestClient,
    db: psycopg.Connection,
    listing_id: int,
    document_storage_dir: Path,
    content: bytes,
    content_type: str,
    name: str,
    status: int,
) -> None:
    response = upload(client, listing_id, content=content, content_type=content_type, name=name)

    assert response.status_code == status
    assert stored_files(document_storage_dir) == {}
    assert document_rows(db) == []


def test_oversized_upload_is_rejected_before_reading_it(
    db: psycopg.Connection, listing_id: int, document_storage_dir: Path
) -> None:
    settings = auth_settings().model_copy(update={"max_document_bytes": 2048})
    with build_client(db, settings) as small_limit:
        response = upload(small_limit, listing_id, content=PDF + b"%" * 4096)

    assert response.status_code == 413
    assert stored_files(document_storage_dir) == {}
    assert document_rows(db) == []


def test_streamed_upload_without_length_stops_at_the_limit(
    db: psycopg.Connection, listing_id: int, document_storage_dir: Path
) -> None:
    def chunks() -> Iterator[bytes]:
        yield PDF
        for _ in range(10):
            yield b"%" * 1024

    settings = auth_settings().model_copy(update={"max_document_bytes": 4096})
    with build_client(db, settings) as small_limit:
        response = upload(small_limit, listing_id, content=chunks())

    assert response.status_code == 413
    assert stored_files(document_storage_dir) == {}


@pytest.mark.parametrize("expiry", ["2000-01-01", (date.today() + timedelta(days=20 * 366 + 30)).isoformat(), "soon"])
def test_invalid_expiry_dates_are_rejected(
    client: TestClient, listing_id: int, document_storage_dir: Path, expiry: str
) -> None:
    response = upload(client, listing_id, expiry_date=expiry)

    assert response.status_code == 422
    assert stored_files(document_storage_dir) == {}


@pytest.mark.parametrize("document_type", ["passport", "OWNER_ID", "..%2F..%2Fsecret"])
def test_unknown_document_types_are_rejected(client: TestClient, listing_id: int, document_type: str) -> None:
    assert upload(client, listing_id, document_type).status_code in (404, 422)


# --- Path traversal ------------------------------------------------------------------------------


@pytest.mark.parametrize("name", ["../../../etc/passwd.pdf", "..\\..\\Windows\\win.pdf", "/abs/path/licence.pdf"])
def test_file_names_cannot_choose_the_storage_path(
    client: TestClient, db: psycopg.Connection, listing_id: int, document_storage_dir: Path, name: str
) -> None:
    response = upload(client, listing_id, name=name)

    assert response.status_code == 201
    assert "/" not in response.json()["file_name"] and "\\" not in response.json()["file_name"]
    [key] = stored_files(document_storage_dir)
    assert db.execute("SELECT storage_key FROM documents").fetchone() == (key,)
    assert all(path.parent == document_storage_dir for path in document_storage_dir.rglob("*"))


@pytest.mark.parametrize("key", ["../secret", "..\\secret", "a" * 31, "A" * 32, "/etc/passwd"])
def test_storage_refuses_keys_it_did_not_generate(tmp_path: Path, key: str) -> None:
    with pytest.raises(ValueError):
        DocumentStorage(tmp_path).path_for(key)


def test_content_detection_needs_both_start_and_end_markers() -> None:
    assert detect_content_type(PDF[:16], PDF[-1024:]) == "application/pdf"
    assert detect_content_type(PNG[:16], PNG[-1024:]) == "image/png"
    assert detect_content_type(JPEG[:16], JPEG[-1024:]) == "image/jpeg"
    assert detect_content_type(b"%PDF-1.7", b"no end") is None
    assert detect_content_type(b"GIF89a", b"\x00;") is None


# --- Download ------------------------------------------------------------------------------------


def test_owner_downloads_own_document_as_a_private_attachment(client: TestClient, listing_id: int) -> None:
    upload(client, listing_id, "boat_license", content=JPEG, content_type="image/jpeg", name="رخصة.jpg")

    response = client.get(f"/owner/listings/{listing_id}/documents/boat_license/file", headers=OWNER)

    assert response.status_code == 200
    assert response.content == JPEG
    assert response.headers["content-type"] == "image/jpeg"
    assert response.headers["content-disposition"].startswith("attachment;")
    assert response.headers["x-content-type-options"] == "nosniff"
    assert response.headers["cache-control"] == "no-store"
    assert response.headers["content-security-policy"] == "sandbox"


def test_download_of_a_missing_document_or_file_is_404(
    client: TestClient, listing_id: int, document_storage_dir: Path
) -> None:
    assert client.get(f"/owner/listings/{listing_id}/documents/owner_id/file", headers=OWNER).status_code == 404

    upload(client, listing_id)
    for path in document_storage_dir.iterdir():
        path.unlink()

    response = client.get(f"/owner/listings/{listing_id}/documents/owner_id/file", headers=OWNER)
    assert response.status_code == 404
    assert response.json() == {"detail": "The document file is missing; upload it again"}


# --- Access control ------------------------------------------------------------------------------

DOCUMENT_REQUESTS = [
    ("get", "/documents"),
    ("put", "/documents/owner_id"),
    ("get", "/documents/owner_id/file"),
    ("delete", "/documents/owner_id"),
]


@pytest.mark.parametrize(("method", "suffix"), DOCUMENT_REQUESTS)
def test_requests_without_a_token_are_rejected(client: TestClient, listing_id: int, method: str, suffix: str) -> None:
    upload(client, listing_id)

    response = client.request(
        method, f"/owner/listings/{listing_id}{suffix}", content=PDF, headers={"Content-Type": "application/pdf"}
    )

    assert response.status_code == 401
    assert PDF not in response.content


@pytest.mark.parametrize(("method", "suffix"), DOCUMENT_REQUESTS)
def test_customers_cannot_use_document_endpoints(
    client: TestClient, listing_id: int, document_storage_dir: Path, method: str, suffix: str
) -> None:
    upload(client, listing_id)
    register_customer(client)
    before = stored_files(document_storage_dir)

    response = client.request(
        method, f"/owner/listings/{listing_id}{suffix}", content=PNG, headers={**CUSTOMER, "Content-Type": "image/png"}
    )

    assert response.status_code == 403
    assert stored_files(document_storage_dir) == before


@pytest.mark.parametrize(("method", "suffix"), DOCUMENT_REQUESTS)
def test_another_owners_documents_cannot_be_read_or_changed(
    client: TestClient, db: psycopg.Connection, listing_id: int, document_storage_dir: Path, method: str, suffix: str
) -> None:
    upload(client, listing_id)
    register_owner(client, OTHER_OWNER_UID, "owner.two@example.com")
    before_files = stored_files(document_storage_dir)
    before_rows = document_rows(db)

    response = client.request(
        method,
        f"/owner/listings/{listing_id}{suffix}",
        content=PNG,
        headers={**OTHER_OWNER, "Content-Type": "image/png", "X-Document-Name": "x.png"},
    )

    assert response.status_code == 404
    assert PDF not in response.content
    assert stored_files(document_storage_dir) == before_files
    assert document_rows(db) == before_rows


# --- Listing status rules ------------------------------------------------------------------------


@pytest.mark.parametrize("status", ["pending_review", "approved", "archived"])
def test_documents_are_locked_outside_draft_and_rejected(
    client: TestClient, db: psycopg.Connection, listing_id: int, document_storage_dir: Path, status: str
) -> None:
    upload(client, listing_id)
    set_status(db, listing_id, status)
    before_files = stored_files(document_storage_dir)
    before_rows = document_rows(db)

    replaced = upload(client, listing_id, content=PNG, content_type="image/png", name="new.png")
    added = upload(client, listing_id, "boat_license")
    deleted = client.delete(f"/owner/listings/{listing_id}/documents/owner_id", headers=OWNER)

    expected = {"detail": "Documents can only be changed while the listing is a draft or rejected"}
    assert [replaced.status_code, added.status_code, deleted.status_code] == [409, 409, 409]
    assert replaced.json() == expected
    assert stored_files(document_storage_dir) == before_files
    assert document_rows(db) == before_rows
    assert client.get(f"/owner/listings/{listing_id}/documents/owner_id/file", headers=OWNER).status_code == 200


def test_showcase_listings_take_no_documents(client: TestClient, db: psycopg.Connection, document_storage_dir: Path) -> None:
    load_seed(db, DEMO_SEED_FILE)
    load_seed(db, SHOWCASE_SEED_FILE)
    showcase_id = db.execute("SELECT min(listing_id) FROM trip_listings WHERE is_showcase").fetchone()[0]

    response = upload(client, showcase_id, headers=SHOWCASE_OWNER)

    assert response.status_code == 409
    assert response.json() == {"detail": "Showcase listings cannot be changed"}
    assert stored_files(document_storage_dir) == {}
    assert upload(client, showcase_id).status_code == 404


def test_replacement_after_a_review_decision_starts_a_new_review(
    client: TestClient, db: psycopg.Connection, listing_id: int, document_storage_dir: Path
) -> None:
    upload(client, listing_id)
    [old_key] = stored_files(document_storage_dir)
    admin_user = db.execute(
        "INSERT INTO users (firebase_uid, full_name, email, role) "
        "VALUES ('adminUid1', 'Admin', 'admin@example.com', 'administrator') RETURNING user_id"
    ).fetchone()[0]
    admin_id = db.execute("INSERT INTO administrators (user_id) VALUES (%s) RETURNING admin_id", (admin_user,)).fetchone()[0]
    db.execute(
        "UPDATE documents SET validation_status = 'rejected', reviewed_by_admin_id = %s, reviewed_at = now(), "
        "review_note = 'The scan is unreadable'",
        (admin_id,),
    )
    set_status(db, listing_id, "rejected")
    assert client.get(f"/owner/listings/{listing_id}", headers=OWNER).json()["missing_documents"][0] == "owner_id"

    response = upload(client, listing_id, content=PNG, content_type="image/png", name="clear-scan.png")

    assert response.status_code == 200
    assert response.json()["validation_status"] == "pending_review"
    assert response.json()["reviewed_at"] is None
    [(new_key, content)] = stored_files(document_storage_dir).items()
    assert new_key != old_key and content == PNG
    assert db.execute("SELECT reviewed_by_admin_id, storage_key FROM documents").fetchone() == (None, new_key)


def test_owner_deletes_a_document_and_its_file(
    client: TestClient, db: psycopg.Connection, listing_id: int, document_storage_dir: Path
) -> None:
    upload(client, listing_id)

    response = client.delete(f"/owner/listings/{listing_id}/documents/owner_id", headers=OWNER)

    assert response.status_code == 204
    assert stored_files(document_storage_dir) == {}
    assert document_rows(db) == []
    assert client.delete(f"/owner/listings/{listing_id}/documents/owner_id", headers=OWNER).status_code == 404


def test_deleting_a_draft_listing_removes_its_files(
    client: TestClient, db: psycopg.Connection, listing_id: int, document_storage_dir: Path
) -> None:
    upload(client, listing_id)
    upload(client, listing_id, "boat_license")

    assert client.delete(f"/owner/listings/{listing_id}", headers=OWNER).status_code == 204

    assert stored_files(document_storage_dir) == {}
    assert document_rows(db) == []


def test_legacy_document_without_a_file_is_listed_but_cannot_be_downloaded(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    db.execute("INSERT INTO documents (listing_id, document_type) VALUES (%s, 'boat_license')", (listing_id,))

    listed = client.get(f"/owner/listings/{listing_id}/documents", headers=OWNER).json()

    assert listed[0]["has_file"] is False
    assert client.get(f"/owner/listings/{listing_id}/documents/boat_license/file", headers=OWNER).status_code == 404
    assert "boat_license" in client.get(f"/owner/listings/{listing_id}", headers=OWNER).json()["missing_documents"]


# --- Failures leave no orphaned files or rows -----------------------------------------------------


def test_storage_failure_returns_503_and_stores_nothing(
    client: TestClient, db: psycopg.Connection, listing_id: int, monkeypatch: pytest.MonkeyPatch
) -> None:
    async def broken_save(self: DocumentStorage, chunks: Any, max_bytes: int) -> None:
        raise PermissionError("disk is read-only")

    monkeypatch.setattr(DocumentStorage, "save", broken_save)

    response = upload(client, listing_id)

    assert response.status_code == 503
    assert response.json() == {"detail": "Document storage is unavailable"}
    assert document_rows(db) == []


def test_database_failure_after_writing_removes_the_new_file(
    client: TestClient, db: psycopg.Connection, listing_id: int, document_storage_dir: Path,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    def broken_save(*args: Any) -> None:
        raise psycopg.OperationalError("server closed the connection")

    monkeypatch.setattr(documents, "save_document", broken_save)

    response = upload(client, listing_id)

    assert response.status_code == 503
    assert stored_files(document_storage_dir) == {}
    assert document_rows(db) == []


def test_listing_submitted_during_the_upload_keeps_its_documents(
    client: TestClient, db: psycopg.Connection, listing_id: int, document_storage_dir: Path,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    upload(client, listing_id)
    before = stored_files(document_storage_dir)

    def submitted_meanwhile(*args: Any) -> None:
        set_status(db, listing_id, "pending_review")

    monkeypatch.setattr(documents_router, "_check_changeable", submitted_meanwhile)

    response = upload(client, listing_id, content=PNG, content_type="image/png", name="late.png")

    assert response.status_code == 409
    assert stored_files(document_storage_dir) == before
    assert document_rows(db)[0][3] == "application/pdf"


def test_failed_file_cleanup_after_a_replacement_keeps_the_database_consistent(
    client: TestClient, db: psycopg.Connection, listing_id: int, monkeypatch: pytest.MonkeyPatch
) -> None:
    upload(client, listing_id)

    def locked_delete(self: DocumentStorage, key: str) -> None:
        raise PermissionError("file in use")

    monkeypatch.setattr(DocumentStorage, "delete", locked_delete)
    response = upload(client, listing_id, content=PNG, content_type="image/png", name="new.png")

    assert response.status_code == 200
    assert document_rows(db)[0][3] == "image/png"
    assert client.get(f"/owner/listings/{listing_id}/documents/owner_id/file", headers=OWNER).content == PNG


# --- Schema (migration 0004) ---------------------------------------------------------------------


@pytest.mark.parametrize(
    "assignment",
    [
        "storage_key = '../../etc/passwd'",
        "content_type = 'text/html'",
        "size_bytes = 0",
        "file_name = '  '",
        "storage_key = NULL",
    ],
)
def test_database_rejects_invalid_file_metadata(
    client: TestClient, db: psycopg.Connection, listing_id: int, assignment: str
) -> None:
    upload(client, listing_id)

    with pytest.raises(psycopg.errors.CheckViolation):
        db.execute(f"UPDATE documents SET {assignment}")


def test_one_document_of_each_type_per_listing(client: TestClient, db: psycopg.Connection, listing_id: int) -> None:
    upload(client, listing_id)

    with pytest.raises(psycopg.errors.UniqueViolation):
        db.execute("INSERT INTO documents (listing_id, document_type) VALUES (%s, 'owner_id')", (listing_id,))
