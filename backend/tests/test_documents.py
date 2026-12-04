"""Owner verification documents, boats and captains against a real PostgreSQL schema, real signed tokens and
temporary file storage."""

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
from tests.test_auth import register_customer, register_owner
from tests.test_owner_listings import (  # noqa: F401  (trusted_certificates is an autouse fixture)
    CUSTOMER,
    OTHER_OWNER,
    OTHER_OWNER_UID,
    OWNER,
    auth_settings,
    build_client,
    create,
    trusted_certificates,
)

PDF = b"%PDF-1.7\n1 0 obj << /Type /Catalog >> endobj\ntrailer << /Root 1 0 R >>\n%%EOF\n"
JPEG = b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00" + b"\x11" * 64 + b"\xff\xd9"
PNG = PNG_SIGNATURE + b"\x00\x00\x00\rIHDR" + b"\x00" * 17 + b"\x00\x00\x00\x00IEND\xaeB`\x82"
SAMPLES = {"application/pdf": (PDF, "licence.pdf"), "image/jpeg": (JPEG, "licence.jpg"), "image/png": (PNG, "licence.png")}
IDENTITY = "/owner/documents/owner_id"
BOAT = {"name": "Sea Breeze", "registration_number": "jed-1234", "capacity": 12, "details": "Motor yacht, 12 m."}


@pytest.fixture
def client(db: psycopg.Connection) -> Iterator[TestClient]:
    with build_client(db, auth_settings()) as test_client:
        register_owner(test_client)
        yield test_client


def upload(
    client: TestClient,
    path: str = IDENTITY,
    content: Any = PDF,
    content_type: str = "application/pdf",
    name: str | None = "licence.pdf",
    headers: dict[str, str] = OWNER,
    expiry_date: str | None = None,
) -> Any:
    request_headers = {**headers, "Content-Type": content_type}
    if name is not None:
        request_headers["X-Document-Name"] = quote(name)
    params = {"expiry_date": expiry_date} if expiry_date else None
    return client.put(path, content=content, headers=request_headers, params=params)


def register_boat(client: TestClient, headers: dict[str, str] = OWNER, **overrides: Any) -> dict[str, Any]:
    response = client.post("/owner/boats", headers=headers, json=BOAT | overrides)
    assert response.status_code == 201, response.text
    return response.json()


def register_captain(client: TestClient, body: dict[str, Any] | None = None) -> dict[str, Any]:
    response = client.post("/owner/captains", headers=OWNER, json=body or {"is_owner": True})
    assert response.status_code == 201, response.text
    return response.json()


def stored_files(directory: Path) -> dict[str, bytes]:
    return {path.name: path.read_bytes() for path in directory.iterdir()} if directory.exists() else {}


def document_rows(db: psycopg.Connection) -> list[tuple[Any, ...]]:
    return db.execute(
        "SELECT document_type, storage_key, file_name, content_type, size_bytes, validation_status FROM documents "
        "ORDER BY document_id"
    ).fetchall()


def admin_id(db: psycopg.Connection) -> int:
    admin = db.execute("SELECT admin_id FROM administrators").fetchone()
    if admin is not None:
        return admin[0]
    user_id = db.execute(
        "INSERT INTO users (firebase_uid, full_name, email, role) "
        "VALUES ('adminUid1', 'Admin', 'admin@example.com', 'administrator') RETURNING user_id"
    ).fetchone()[0]
    return db.execute("INSERT INTO administrators (user_id) VALUES (%s) RETURNING admin_id", (user_id,)).fetchone()[0]


def review(db: psycopg.Connection, status: str, note: str | None = None) -> None:
    """Stands in for an administrator decision on every waiting version (test_admin_review.py covers the API)."""
    db.execute(
        "UPDATE documents SET validation_status = %s, review_note = %s, reviewed_by_admin_id = %s, reviewed_at = now() "
        "WHERE validation_status = 'pending_review'",
        (status, note, admin_id(db)),
    )


def approve_boats(db: psycopg.Connection) -> None:
    db.execute(
        "UPDATE boats SET review_status = 'approved', reviewed_by_admin_id = %s, reviewed_at = now()", (admin_id(db),)
    )


# --- Uploading -----------------------------------------------------------------------------------


@pytest.mark.parametrize("content_type", list(SAMPLES))
def test_identity_upload_stores_the_file_privately_and_waits_for_review(
    client: TestClient, db: psycopg.Connection, document_storage_dir: Path, content_type: str
) -> None:
    content, name = SAMPLES[content_type]

    response = upload(client, content=content, content_type=content_type, name=name)

    assert response.status_code == 201, response.text
    body = response.json()
    assert body == {
        "id": body["id"],
        "document_type": "owner_id",
        "boat_id": None,
        "captain_id": None,
        "file_name": name,
        "content_type": content_type,
        "size_bytes": len(content),
        "expiry_date": None,
        "validation_status": "pending_review",
        "review_note": None,
        "uploaded_at": body["uploaded_at"],
        "reviewed_at": None,
    }
    [(key, saved)] = stored_files(document_storage_dir).items()
    assert saved == content and len(key) == 32 and name not in key
    assert document_rows(db) == [("owner_id", key, name, content_type, len(content), "pending_review")]
    assert key not in response.text
    assert client.get("/owner/summary", headers=OWNER).json()["verification_status"] == "pending"


def test_arabic_file_name_and_expiry_date_are_kept(client: TestClient) -> None:
    expiry = (date.today() + timedelta(days=400)).isoformat()

    response = upload(client, name="هوية المالك 2026.pdf", expiry_date=expiry)

    assert response.json()["file_name"] == "هوية المالك 2026.pdf"
    assert response.json()["expiry_date"] == expiry


def test_missing_file_name_gets_a_safe_default(client: TestClient) -> None:
    boat = register_boat(client)

    response = upload(client, f"/owner/boats/{boat['id']}/documents/boat_license", PNG, "image/png", name=None)

    assert response.json()["file_name"] == "boat_license.png"


def test_a_new_upload_replaces_the_version_still_waiting(
    client: TestClient, db: psycopg.Connection, document_storage_dir: Path
) -> None:
    first = upload(client).json()
    [old_key] = stored_files(document_storage_dir)

    response = upload(client, content=PNG, content_type="image/png", name="clearer.png")

    assert (response.status_code, response.json()["id"]) == (200, first["id"])
    [(new_key, content)] = stored_files(document_storage_dir).items()
    assert new_key != old_key and content == PNG
    assert len(document_rows(db)) == 1


def test_renewal_never_overwrites_the_approved_version(
    client: TestClient, db: psycopg.Connection, document_storage_dir: Path
) -> None:
    approved = upload(client).json()
    review(db, "approved")

    renewal = upload(client, content=PNG, content_type="image/png", name="renewed.png")

    assert (renewal.status_code, renewal.json()["validation_status"]) == (201, "pending_review")
    assert renewal.json()["id"] != approved["id"]
    assert [row[5] for row in document_rows(db)] == ["approved", "pending_review"]
    assert len(stored_files(document_storage_dir)) == 2
    assert client.get("/owner/summary", headers=OWNER).json()["verification_status"] == "verified"
    listed = client.get("/owner/documents", headers=OWNER).json()
    assert [item["validation_status"] for item in listed] == ["pending_review", "approved"]


def test_after_a_rejection_a_corrected_version_starts_a_new_review(client: TestClient, db: psycopg.Connection) -> None:
    upload(client)
    review(db, "rejected", "The scan is unreadable")
    summary = client.get("/owner/summary", headers=OWNER).json()
    assert summary["verification_status"] == "rejected"
    assert client.get("/owner/documents", headers=OWNER).json()[0]["review_note"] == "The scan is unreadable"

    response = upload(client, content=PNG, content_type="image/png", name="clear-scan.png")

    assert (response.status_code, response.json()["validation_status"]) == (201, "pending_review")
    assert [row[5] for row in document_rows(db)] == ["rejected", "pending_review"]


def test_owner_withdraws_only_a_waiting_version(
    client: TestClient, db: psycopg.Connection, document_storage_dir: Path
) -> None:
    approved = upload(client).json()
    review(db, "approved")
    waiting = upload(client, content=PNG, content_type="image/png", name="new.png").json()

    assert client.delete(f"/owner/documents/{approved['id']}", headers=OWNER).status_code == 404
    assert client.delete(f"/owner/documents/{waiting['id']}", headers=OWNER).status_code == 204

    assert [row[5] for row in document_rows(db)] == ["approved"]
    assert list(stored_files(document_storage_dir).values()) == [PDF]


# --- Boats and captains --------------------------------------------------------------------------


def test_owner_registers_a_boat_and_its_documents_once(client: TestClient) -> None:
    boat = register_boat(client)
    assert (boat["registration_number"], boat["status"]) == ("JED-1234", "pending")
    assert boat["review_status"] == "pending_review"
    assert (boat["license_state"], boat["registration_state"]) == ("missing", "missing")

    for kind in ("boat_license", "boat_registration"):
        response = upload(client, f"/owner/boats/{boat['id']}/documents/{kind}")
        assert (response.status_code, response.json()["boat_id"]) == (201, boat["id"])

    [listed] = client.get("/owner/boats", headers=OWNER).json()
    assert {listed["license_state"], listed["registration_state"], listed["status"]} == {"pending"}


def test_boat_documents_and_review_make_the_boat_verified(client: TestClient, db: psycopg.Connection) -> None:
    boat = register_boat(client)
    for kind in ("boat_license", "boat_registration"):
        upload(client, f"/owner/boats/{boat['id']}/documents/{kind}")
    review(db, "approved")
    assert client.get("/owner/boats", headers=OWNER).json()[0]["status"] == "pending"

    approve_boats(db)

    assert client.get("/owner/boats", headers=OWNER).json()[0]["status"] == "verified"


def test_changing_reviewed_boat_details_starts_a_new_review_but_other_details_do_not(
    client: TestClient, db: psycopg.Connection
) -> None:
    boat = register_boat(client)
    second = register_boat(client, name="Second boat", registration_number="JED-9999")
    approve_boats(db)
    path = f"/owner/boats/{boat['id']}"

    details = client.put(path, headers=OWNER, json=BOAT | {"details": "Now with a sun deck."}).json()
    assert details["review_status"] == "approved"
    capacity = client.put(path, headers=OWNER, json=BOAT | {"details": "Now with a sun deck.", "capacity": 20}).json()
    assert capacity["review_status"] == "pending_review"

    assert client.get("/owner/boats", headers=OWNER).json()[1]["id"] == second["id"]
    assert db.execute("SELECT review_status FROM boats WHERE boat_id = %s", (second["id"],)).fetchone() == ("approved",)


@pytest.mark.parametrize(
    "overrides",
    [{"name": "!"}, {"registration_number": "?"}, {"capacity": 0}, {"capacity": 501}, {"owner_id": 1}],
)
def test_invalid_boats_are_rejected(client: TestClient, db: psycopg.Connection, overrides: dict[str, Any]) -> None:
    assert client.post("/owner/boats", headers=OWNER, json=BOAT | overrides).status_code == 422
    assert db.execute("SELECT count(*) FROM boats").fetchone() == (0,)


def test_the_same_registration_number_is_registered_once(client: TestClient) -> None:
    register_boat(client)

    response = client.post("/owner/boats", headers=OWNER, json=BOAT | {"registration_number": " Jed-1234 "})

    assert response.status_code == 409


def test_owner_as_captain_and_another_captain(client: TestClient) -> None:
    me = register_captain(client)
    other = register_captain(client, {"full_name": "  Khalid   Al-Harbi "})

    assert (me["full_name"], me["is_owner"], me["status"]) == ("Test Owner", True, "missing")
    assert (other["full_name"], other["is_owner"]) == ("Khalid Al-Harbi", False)
    response = upload(client, f"/owner/captains/{other['id']}/license")
    assert (response.status_code, response.json()["captain_id"]) == (201, other["id"])
    captains = client.get("/owner/captains", headers=OWNER).json()
    assert [captain["status"] for captain in captains] == ["missing", "pending"]
    assert client.post("/owner/captains", headers=OWNER, json={"is_owner": True}).status_code == 409


@pytest.mark.parametrize("body", [{}, {"is_owner": True, "full_name": "Ali"}, {"full_name": "123"}])
def test_captain_needs_exactly_one_valid_name(client: TestClient, body: dict[str, Any]) -> None:
    assert client.post("/owner/captains", headers=OWNER, json=body).status_code == 422


def test_boat_or_captain_used_by_a_published_trip_cannot_be_archived(
    client: TestClient, db: psycopg.Connection
) -> None:
    boat = register_boat(client)
    captain = register_captain(client)
    listing = create(client, boat_id=boat["id"], captain_id=captain["id"])
    db.execute("UPDATE trip_listings SET status = 'published' WHERE listing_id = %s", (listing["id"],))

    assert client.post(f"/owner/boats/{boat['id']}/archive", headers=OWNER).status_code == 409
    assert client.post(f"/owner/captains/{captain['id']}/archive", headers=OWNER).status_code == 409
    db.execute("UPDATE trip_listings SET status = 'archived'")
    assert client.post(f"/owner/boats/{boat['id']}/archive", headers=OWNER).status_code == 204
    assert client.get("/owner/boats", headers=OWNER).json() == []
    assert upload(client, f"/owner/boats/{boat['id']}/documents/boat_license").status_code == 404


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
    document_storage_dir: Path,
    content: bytes,
    content_type: str,
    name: str,
    status: int,
) -> None:
    response = upload(client, content=content, content_type=content_type, name=name)

    assert response.status_code == status
    assert stored_files(document_storage_dir) == {}
    assert document_rows(db) == []


def test_oversized_upload_is_rejected_before_reading_it(db: psycopg.Connection, document_storage_dir: Path) -> None:
    settings = auth_settings().model_copy(update={"max_document_bytes": 2048})
    with build_client(db, settings) as small_limit:
        register_owner(small_limit)
        response = upload(small_limit, content=PDF + b"%" * 4096)

    assert response.status_code == 413
    assert stored_files(document_storage_dir) == {}
    assert document_rows(db) == []


def test_streamed_upload_without_length_stops_at_the_limit(db: psycopg.Connection, document_storage_dir: Path) -> None:
    def chunks() -> Iterator[bytes]:
        yield PDF
        for _ in range(10):
            yield b"%" * 1024

    settings = auth_settings().model_copy(update={"max_document_bytes": 4096})
    with build_client(db, settings) as small_limit:
        register_owner(small_limit)
        response = upload(small_limit, content=chunks())

    assert response.status_code == 413
    assert stored_files(document_storage_dir) == {}


@pytest.mark.parametrize("expiry", ["2000-01-01", (date.today() + timedelta(days=20 * 366 + 30)).isoformat(), "soon"])
def test_invalid_expiry_dates_are_rejected(client: TestClient, document_storage_dir: Path, expiry: str) -> None:
    response = upload(client, expiry_date=expiry)

    assert response.status_code == 422
    assert stored_files(document_storage_dir) == {}


@pytest.mark.parametrize("document_type", ["owner_id", "captain_license", "passport", "..%2F..%2Fsecret"])
def test_boats_accept_only_boat_document_types(client: TestClient, document_type: str) -> None:
    boat = register_boat(client)
    assert upload(client, f"/owner/boats/{boat['id']}/documents/{document_type}").status_code in (404, 422)


# --- Path traversal ------------------------------------------------------------------------------


@pytest.mark.parametrize("name", ["../../../etc/passwd.pdf", "..\\..\\Windows\\win.pdf", "/abs/path/licence.pdf"])
def test_file_names_cannot_choose_the_storage_path(
    client: TestClient, db: psycopg.Connection, document_storage_dir: Path, name: str
) -> None:
    response = upload(client, name=name)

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


def test_owner_downloads_own_document_as_a_private_attachment(client: TestClient) -> None:
    document = upload(client, content=JPEG, content_type="image/jpeg", name="هوية.jpg").json()

    response = client.get(f"/owner/documents/{document['id']}/file", headers=OWNER)

    assert response.status_code == 200
    assert response.content == JPEG
    assert response.headers["content-type"] == "image/jpeg"
    assert response.headers["content-disposition"].startswith("attachment;")
    assert response.headers["x-content-type-options"] == "nosniff"
    assert response.headers["cache-control"] == "no-store"
    assert response.headers["content-security-policy"] == "sandbox"


def test_download_of_a_missing_document_or_file_is_404(client: TestClient, document_storage_dir: Path) -> None:
    assert client.get("/owner/documents/999/file", headers=OWNER).status_code == 404

    document = upload(client).json()
    for path in document_storage_dir.iterdir():
        path.unlink()

    response = client.get(f"/owner/documents/{document['id']}/file", headers=OWNER)
    assert response.status_code == 404
    assert response.json() == {"detail": "The document file is missing; upload it again"}


# --- Access control ------------------------------------------------------------------------------

OWNER_REQUESTS = [
    ("get", "/owner/documents"),
    ("put", IDENTITY),
    ("get", "/owner/documents/1/file"),
    ("delete", "/owner/documents/1"),
    ("get", "/owner/boats"),
    ("post", "/owner/boats"),
    ("put", "/owner/boats/1/documents/boat_license"),
    ("get", "/owner/captains"),
    ("put", "/owner/captains/1/license"),
]


@pytest.mark.parametrize(("method", "path"), OWNER_REQUESTS)
def test_requests_without_a_token_are_rejected(client: TestClient, method: str, path: str) -> None:
    upload(client)

    response = client.request(method, path, content=PDF, headers={"Content-Type": "application/pdf"})

    assert response.status_code == 401
    assert PDF not in response.content


@pytest.mark.parametrize(("method", "path"), OWNER_REQUESTS)
def test_customers_cannot_use_owner_verification_endpoints(
    client: TestClient, document_storage_dir: Path, method: str, path: str
) -> None:
    upload(client)
    register_customer(client)
    before = stored_files(document_storage_dir)

    response = client.request(method, path, content=PNG, headers={**CUSTOMER, "Content-Type": "image/png"})

    assert response.status_code == 403
    assert stored_files(document_storage_dir) == before


def test_another_owners_documents_boats_and_captains_are_out_of_reach(
    client: TestClient, db: psycopg.Connection, document_storage_dir: Path
) -> None:
    document = upload(client).json()
    boat = register_boat(client)
    captain = register_captain(client)
    register_owner(client, OTHER_OWNER_UID, "owner.two@example.com")
    before_files = stored_files(document_storage_dir)
    before_rows = document_rows(db)
    headers = {**OTHER_OWNER, "Content-Type": "image/png", "X-Document-Name": "x.png"}

    for method, path in [
        ("get", f"/owner/documents/{document['id']}/file"),
        ("delete", f"/owner/documents/{document['id']}"),
        ("put", f"/owner/boats/{boat['id']}/documents/boat_license"),
        ("put", f"/owner/boats/{boat['id']}"),
        ("post", f"/owner/boats/{boat['id']}/archive"),
        ("put", f"/owner/captains/{captain['id']}/license"),
        ("post", f"/owner/captains/{captain['id']}/archive"),
    ]:
        if path == f"/owner/boats/{boat['id']}":
            response = client.put(path, json=BOAT, headers=OTHER_OWNER)
        else:
            response = client.request(method, path, content=PNG, headers=headers)
        assert response.status_code == 404, (method, path)
        assert PDF not in response.content
    assert client.get("/owner/documents", headers=OTHER_OWNER).json() == []
    assert client.get("/owner/boats", headers=OTHER_OWNER).json() == []
    assert stored_files(document_storage_dir) == before_files
    assert document_rows(db) == before_rows


# --- Failures leave no orphaned files or rows -----------------------------------------------------


def test_storage_failure_returns_503_and_stores_nothing(
    client: TestClient, db: psycopg.Connection, monkeypatch: pytest.MonkeyPatch
) -> None:
    async def broken_save(self: DocumentStorage, chunks: Any, max_bytes: int) -> None:
        raise PermissionError("disk is read-only")

    monkeypatch.setattr(DocumentStorage, "save", broken_save)

    response = upload(client)

    assert response.status_code == 503
    assert response.json() == {"detail": "Document storage is unavailable"}
    assert document_rows(db) == []


def test_database_failure_after_writing_removes_the_new_file(
    client: TestClient, db: psycopg.Connection, document_storage_dir: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    def broken_save(*args: Any) -> None:
        raise psycopg.OperationalError("server closed the connection")

    monkeypatch.setattr(documents, "save_document", broken_save)

    response = upload(client)

    assert response.status_code == 503
    assert stored_files(document_storage_dir) == {}
    assert document_rows(db) == []


def test_boat_archived_during_the_upload_keeps_nothing(
    client: TestClient, db: psycopg.Connection, document_storage_dir: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    boat = register_boat(client)
    real_save = DocumentStorage.save

    async def archived_meanwhile(self: DocumentStorage, chunks: Any, max_bytes: int) -> Any:
        db.execute("UPDATE boats SET is_archived = true")
        return await real_save(self, chunks, max_bytes)

    monkeypatch.setattr(DocumentStorage, "save", archived_meanwhile)

    response = upload(client, f"/owner/boats/{boat['id']}/documents/boat_license")

    assert response.status_code == 404
    assert stored_files(document_storage_dir) == {}
    assert document_rows(db) == []


def test_failed_file_cleanup_after_a_replacement_keeps_the_database_consistent(
    client: TestClient, db: psycopg.Connection, monkeypatch: pytest.MonkeyPatch
) -> None:
    document = upload(client).json()

    def locked_delete(self: DocumentStorage, key: str) -> None:
        raise PermissionError("file in use")

    monkeypatch.setattr(DocumentStorage, "delete", locked_delete)
    response = upload(client, content=PNG, content_type="image/png", name="new.png")

    assert response.status_code == 200
    assert document_rows(db)[0][3] == "image/png"
    assert client.get(f"/owner/documents/{document['id']}/file", headers=OWNER).content == PNG


# --- Schema (migrations 0004 and 0010) -----------------------------------------------------------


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
def test_database_rejects_invalid_file_metadata(client: TestClient, db: psycopg.Connection, assignment: str) -> None:
    upload(client)

    with pytest.raises(psycopg.errors.CheckViolation):
        db.execute(f"UPDATE documents SET {assignment}")
