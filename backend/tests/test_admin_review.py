"""Administrator review of listings and documents against a real PostgreSQL schema, real signed tokens and
temporary file storage."""

import threading
from collections.abc import Iterator
from datetime import date, timedelta
from pathlib import Path
from typing import Any

import psycopg
import pytest
from fastapi.testclient import TestClient

from app import admin_review
from app.admin_review import CheckContext, DocumentReview, ListingApproval, ReviewRefused
from app.document_storage import DocumentStorage
from app.grant_admin import grant_admin
from app.migrations import SHOWCASE_SEED_FILE, load_seed
from tests.conftest import ConnectionFactory
from tests.test_auth import bearer, make_token, register, register_customer, register_owner
from tests.test_documents import ALL_TYPES, JPEG, PDF, PNG, stored_files, upload
from tests.test_owner_listings import (  # noqa: F401  (trusted_certificates is an autouse fixture)
    CUSTOMER,
    OTHER_OWNER,
    OTHER_OWNER_UID,
    OWNER,
    auth_settings,
    build_client,
    create,
    trusted_certificates,
    valid_body,
)

ADMIN_UID = "adminUid0001"
ADMIN_EMAIL = "admin.test@example.com"
ADMIN = bearer(make_token(ADMIN_UID, ADMIN_EMAIL))
SECOND_ADMIN = bearer(make_token("adminUid0002", "admin.two@example.com"))
EXPIRY = (date.today() + timedelta(days=400)).isoformat()


@pytest.fixture
def client(db: psycopg.Connection) -> Iterator[TestClient]:
    with build_client(db, auth_settings()) as test_client:
        register_owner(test_client)
        register_customer(test_client)
        assert register(test_client, ADMIN_UID, ADMIN_EMAIL, full_name="Test Admin", role="customer").status_code == 201
        grant_admin(db, ADMIN_EMAIL)
        yield test_client


def submitted_listing(client: TestClient, headers: dict[str, str] = OWNER, **overrides: Any) -> int:
    """A listing with all four documents uploaded and submitted for review."""
    listing_id = create(client, headers, **overrides)["id"]
    for document_type in ALL_TYPES:
        assert upload(client, listing_id, document_type, headers=headers, expiry_date=EXPIRY).status_code == 201
    assert client.post(f"/owner/listings/{listing_id}/submit", headers=headers).status_code == 200
    return listing_id


@pytest.fixture
def listing_id(client: TestClient) -> int:
    return submitted_listing(client)


def detail(client: TestClient, listing_id: int, headers: dict[str, str] = ADMIN) -> dict[str, Any]:
    response = client.get(f"/admin/listings/{listing_id}", headers=headers)
    assert response.status_code == 200, response.text
    return response.json()


def document(client: TestClient, listing_id: int, document_type: str) -> dict[str, Any]:
    return next(item for item in detail(client, listing_id)["documents"] if item["document_type"] == document_type)


def review(
    client: TestClient,
    listing_id: int,
    document_type: str = "owner_id",
    decision: str = "approved",
    note: str | None = None,
    version: int | None = None,
    headers: dict[str, str] = ADMIN,
) -> Any:
    if version is None:
        version = document(client, listing_id, document_type)["version"]
    body = {"decision": decision, "note": note, "expected_version": version}
    return client.post(f"/admin/listings/{listing_id}/documents/{document_type}/review", headers=headers, json=body)


def approve_documents(client: TestClient, listing_id: int) -> None:
    for document_type in ALL_TYPES:
        assert review(client, listing_id, document_type).status_code == 200


def decide(client: TestClient, listing_id: int, action: str, headers: dict[str, str] = ADMIN, **body: Any) -> Any:
    if "expected_version" not in body:
        body["expected_version"] = detail(client, listing_id)["version"]
    return client.post(f"/admin/listings/{listing_id}/{action}", headers=headers, json=body)


def queue(client: TestClient, **params: str) -> list[dict[str, Any]]:
    response = client.get("/admin/listings", headers=ADMIN, params=params)
    assert response.status_code == 200, response.text
    return response.json()


def trip_ids(client: TestClient) -> list[int]:
    return [trip["id"] for trip in client.get("/trips").json()]


def events(db: psycopg.Connection) -> list[tuple[Any, ...]]:
    return db.execute("SELECT document_type, decision, note FROM review_events ORDER BY event_id").fetchall()


# --- Access control ------------------------------------------------------------------------------

ADMIN_ENDPOINTS = [
    ("get", "/admin/listings", None),
    ("get", "/admin/listings/{id}", None),
    ("get", "/admin/listings/{id}/documents/owner_id", None),
    ("get", "/admin/listings/{id}/documents/owner_id/file", None),
    ("post", "/admin/listings/{id}/documents/owner_id/review", {"decision": "approved", "expected_version": 1}),
    ("post", "/admin/listings/{id}/approve", {"expected_version": 1}),
    ("post", "/admin/listings/{id}/reject", {"reason": "Not acceptable", "expected_version": 1}),
]


@pytest.mark.parametrize(("method", "path", "body"), ADMIN_ENDPOINTS)
def test_admin_endpoints_require_a_token(
    client: TestClient, listing_id: int, method: str, path: str, body: Any
) -> None:
    assert client.request(method, path.format(id=listing_id), json=body).status_code == 401


@pytest.mark.parametrize("headers", [CUSTOMER, OWNER], ids=["customer", "owning boat owner"])
@pytest.mark.parametrize(("method", "path", "body"), ADMIN_ENDPOINTS)
def test_customers_and_owners_cannot_use_admin_endpoints(
    client: TestClient,
    db: psycopg.Connection,
    listing_id: int,
    headers: dict[str, str],
    method: str,
    path: str,
    body: Any,
) -> None:
    response = client.request(method, path.format(id=listing_id), headers=headers, json=body)

    assert response.status_code == 403
    assert db.execute("SELECT status FROM trip_listings").fetchone() == ("pending_review",)
    assert db.execute("SELECT count(*) FROM documents WHERE validation_status <> 'pending_review'").fetchone() == (0,)


def test_reviewer_identity_and_time_cannot_be_sent_by_the_client(client: TestClient, listing_id: int) -> None:
    version = document(client, listing_id, "owner_id")["version"]
    body = {
        "decision": "approved",
        "expected_version": version,
        "reviewed_by_admin_id": 99,
        "reviewed_at": "2020-01-01",
    }

    response = client.post(f"/admin/listings/{listing_id}/documents/owner_id/review", headers=ADMIN, json=body)

    assert response.status_code == 422


# --- Queue and details ---------------------------------------------------------------------------


def test_queue_lists_submitted_listings_only(client: TestClient, db: psycopg.Connection, listing_id: int) -> None:
    load_seed(db, SHOWCASE_SEED_FILE)
    draft_id = create(client)["id"]
    archived_id = submitted_listing(client)
    client.post(f"/owner/listings/{archived_id}/archive", headers=OWNER)

    items = queue(client)

    assert [item["id"] for item in items] == [listing_id]
    item = items[0]
    assert item["title"] == "Sunset family cruise"
    assert item["owner_name"] == "Test Owner"
    assert item["business_name"] == "Test Boats"
    assert item["marina_name"] == "مرسى البحر الأحمر، أبحر الشمالية، جدة"
    assert item["status"] == "pending_review"
    assert item["submitted_at"] is not None
    assert (item["documents_pending_review"], item["documents_approved"], item["documents_missing"]) == (4, 0, 0)
    assert client.get(f"/admin/listings/{draft_id}", headers=ADMIN).status_code == 404
    assert client.get(f"/admin/listings/{archived_id}", headers=ADMIN).status_code == 404


def test_queue_filters_by_listing_and_document_status(client: TestClient, listing_id: int) -> None:
    rejected_id = submitted_listing(client, title="Morning fishing trip")
    assert review(client, rejected_id, "boat_license", "rejected", note="The scan is cut off").status_code == 200
    assert decide(client, rejected_id, "reject", reason="Please upload a complete boat licence").status_code == 200

    assert [item["id"] for item in queue(client, status="pending_review")] == [listing_id]
    assert [item["id"] for item in queue(client, status="rejected")] == [rejected_id]
    assert [item["id"] for item in queue(client, documents="rejected")] == [rejected_id]
    assert {item["id"] for item in queue(client, documents="awaiting_review")} == {listing_id, rejected_id}
    assert queue(client, documents="all_approved") == []
    assert client.get("/admin/listings", headers=ADMIN, params={"status": "draft"}).status_code == 422


def test_details_show_the_listing_operator_and_document_checks_without_private_data(
    client: TestClient, listing_id: int, document_storage_dir: Path
) -> None:
    response = client.get(f"/admin/listings/{listing_id}", headers=ADMIN)
    body = response.json()

    assert body["title"] == "Sunset family cruise"
    assert body["boat_details"].startswith("12 m motor yacht")
    assert (body["trip_type"], body["booking_type"], body["capacity"], body["price_sar"]) == (
        "leisure_cruise", "shared", 10, "175.50",
    )
    assert (body["start_time"], body["end_time"], body["duration_minutes"]) == ("17:00:00", "19:00:00", 120)
    assert body["operator"] == {
        "business_name": "Test Boats",
        "business_name_en": None,
        "owner_name": "Test Owner",
        "contact_number": None,
    }
    assert body["last_review"] is None and body["history"] == []
    assert body["approval_blockers"] == ["documents_not_approved"]
    assert [item["document_type"] for item in body["documents"]] == ALL_TYPES
    first = body["documents"][0]
    assert first["has_file"] and first["validation_status"] == "pending_review"
    assert first["expiry_state"] == "valid" and first["format_checks"] == "passed"
    assert {check["code"] for check in first["checks"]} == {"file_present", "file_type", "file_size", "expiry_date"}
    for key in stored_files(document_storage_dir):
        assert key not in response.text
    assert "owner.test@example.com" not in response.text
    assert str(document_storage_dir) not in response.text


def test_document_details_endpoint_matches_the_checklist(client: TestClient, listing_id: int) -> None:
    response = client.get(f"/admin/listings/{listing_id}/documents/captain_license", headers=ADMIN)

    assert response.status_code == 200
    assert response.json() == document(client, listing_id, "captain_license")


def test_expiry_states_are_reported_and_missing_dates_flagged(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    soon = date.today() + timedelta(days=10)
    db.execute("UPDATE documents SET expiry_date = %s WHERE document_type = 'owner_id'", (soon,))
    db.execute("UPDATE documents SET expiry_date = NULL WHERE document_type = 'boat_license'")
    expired = date.today() - timedelta(days=1)
    db.execute("UPDATE documents SET expiry_date = %s WHERE document_type = 'captain_license'", (expired,))

    by_type = {item["document_type"]: item for item in detail(client, listing_id)["documents"]}

    def state(document_type: str) -> tuple[str, str]:
        return by_type[document_type]["expiry_state"], by_type[document_type]["format_checks"]

    assert state("owner_id") == ("expiring_soon", "warning")
    assert state("boat_license") == ("not_provided", "warning")
    assert state("captain_license") == ("expired", "failed")
    assert by_type["boat_registration"]["format_checks"] == "passed"


# --- Private document access ---------------------------------------------------------------------


def test_admin_downloads_a_document_as_a_private_attachment(client: TestClient, listing_id: int) -> None:
    response = client.get(f"/admin/listings/{listing_id}/documents/owner_id/file", headers=ADMIN)

    assert response.status_code == 200
    assert response.content == PDF
    assert response.headers["content-type"] == "application/pdf"
    assert response.headers["content-disposition"].startswith("attachment;")
    assert response.headers["x-content-type-options"] == "nosniff"
    assert response.headers["cache-control"] == "no-store"
    assert response.headers["content-security-policy"] == "sandbox"


def test_admin_cannot_open_documents_of_unsubmitted_listings(client: TestClient) -> None:
    draft_id = create(client)["id"]
    upload(client, draft_id, "owner_id")

    response = client.get(f"/admin/listings/{draft_id}/documents/owner_id/file", headers=ADMIN)

    assert response.status_code == 404
    assert response.json() == {"detail": "Document not found"}


def test_other_owners_still_cannot_reach_a_document(client: TestClient, listing_id: int) -> None:
    register_owner(client, OTHER_OWNER_UID, "owner.two@example.com")

    assert client.get(f"/owner/listings/{listing_id}/documents/owner_id/file", headers=OTHER_OWNER).status_code == 404
    assert client.get(f"/admin/listings/{listing_id}/documents/owner_id/file", headers=OTHER_OWNER).status_code == 403
    assert client.get(f"/owner/listings/{listing_id}/documents/owner_id/file", headers=ADMIN).status_code == 403


def test_missing_stored_file_is_reported_and_cannot_be_approved(
    client: TestClient, listing_id: int, document_storage_dir: Path
) -> None:
    for path in document_storage_dir.iterdir():
        path.unlink()

    checked = document(client, listing_id, "owner_id")
    download = client.get(f"/admin/listings/{listing_id}/documents/owner_id/file", headers=ADMIN)
    approval = review(client, listing_id, "owner_id")

    assert checked["checks"] == [
        {"code": "file_present", "result": "failed"},
        {"code": "expiry_date", "result": "passed"},
    ]
    assert download.status_code == 404
    assert download.json() == {"detail": "The document file is missing; the owner must upload it again"}
    assert approval.status_code == 409
    assert approval.json()["detail"] == admin_review.CHECKS_FAILED


def test_damaged_stored_file_is_not_sent(client: TestClient, listing_id: int, document_storage_dir: Path) -> None:
    for path in document_storage_dir.iterdir():
        path.write_bytes(b"not a document")

    checks = {check["code"]: check["result"] for check in document(client, listing_id, "owner_id")["checks"]}
    response = client.get(f"/admin/listings/{listing_id}/documents/owner_id/file", headers=ADMIN)

    assert checks["file_type"] == "failed" and checks["file_size"] == "failed"
    assert response.status_code == 409
    assert b"not a document" not in response.content


# --- Document decisions --------------------------------------------------------------------------


def test_approving_a_document_records_the_reviewer_and_time(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    response = review(client, listing_id, "captain_license", note="Licence number and photo are clear")

    body = response.json()
    assert response.status_code == 200
    assert body["validation_status"] == "approved"
    assert body["reviewer_name"] == "Test Admin"
    assert body["reviewed_at"] is not None
    assert body["review_note"] == "Licence number and photo are clear"
    assert db.execute(
        """
        SELECT u.firebase_uid FROM documents d
        JOIN administrators a ON a.admin_id = d.reviewed_by_admin_id JOIN users u USING (user_id)
        WHERE d.document_type = 'captain_license'
        """
    ).fetchone() == (ADMIN_UID,)
    assert events(db) == [("captain_license", "approved", "Licence number and photo are clear")]
    owner_view = client.get(f"/owner/listings/{listing_id}/documents", headers=OWNER).json()[1]
    assert owner_view["validation_status"] == "approved" and owner_view["reviewed_at"] is not None
    assert "reviewer_name" not in owner_view


@pytest.mark.parametrize("note", [None, "", "   ", "ok", "1234567"])
def test_rejecting_a_document_needs_an_explanation(
    client: TestClient, db: psycopg.Connection, listing_id: int, note: str | None
) -> None:
    response = review(client, listing_id, "boat_license", "rejected", note=note)

    assert response.status_code == 422
    assert events(db) == []


def test_rejected_document_reason_is_shown_to_the_owner(client: TestClient, listing_id: int) -> None:
    response = review(client, listing_id, "boat_license", "rejected", note="  The   expiry date is unreadable ")

    assert response.status_code == 200
    assert response.json()["review_note"] == "The expiry date is unreadable"
    owner_view = client.get(f"/owner/listings/{listing_id}/documents", headers=OWNER).json()[2]
    assert owner_view["validation_status"] == "rejected"
    assert owner_view["review_note"] == "The expiry date is unreadable"


def test_expired_document_cannot_be_approved(client: TestClient, db: psycopg.Connection, listing_id: int) -> None:
    db.execute(
        "UPDATE documents SET expiry_date = %s WHERE document_type = 'boat_license'",
        (date.today() - timedelta(days=3),),
    )

    response = review(client, listing_id, "boat_license")

    assert response.status_code == 409
    assert response.json() == {"detail": admin_review.CHECKS_FAILED}
    assert review(client, listing_id, "boat_license", "rejected", note="The licence has expired").status_code == 200


def test_stale_review_is_refused_and_a_repeat_changes_nothing(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    version = document(client, listing_id, "owner_id")["version"]
    assert review(client, listing_id, "owner_id", version=version).status_code == 200

    repeated = review(client, listing_id, "owner_id", version=version)
    conflicting = review(client, listing_id, "owner_id", "rejected", note="Photo is blurred", version=version)

    assert repeated.status_code == 200 and repeated.json()["validation_status"] == "approved"
    assert conflicting.status_code == 409
    assert conflicting.json() == {"detail": admin_review.DOCUMENT_CHANGED}
    assert events(db) == [("owner_id", "approved", None)]


def test_a_second_administrator_can_change_a_decision_only_from_the_current_version(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    register(client, "adminUid0002", "admin.two@example.com", full_name="Second Admin", role="customer")
    grant_admin(db, "admin.two@example.com")
    seen = document(client, listing_id, "owner_id")["version"]
    assert review(client, listing_id, "owner_id", version=seen).status_code == 200
    note = "Name does not match"

    stale = review(client, listing_id, "owner_id", "rejected", note=note, version=seen, headers=SECOND_ADMIN)
    current = review(client, listing_id, "owner_id", "rejected", note=note, headers=SECOND_ADMIN)

    assert stale.status_code == 409
    assert current.status_code == 200
    assert current.json()["reviewer_name"] == "Second Admin"
    assert [event[1] for event in events(db)] == ["approved", "rejected"]


def test_documents_can_be_decided_only_while_the_listing_is_under_review(client: TestClient, listing_id: int) -> None:
    approve_documents(client, listing_id)
    assert decide(client, listing_id, "approve").status_code == 200

    response = review(client, listing_id, "owner_id", "rejected", note="Changing my mind")

    assert response.status_code == 409
    assert response.json() == {"detail": admin_review.NOT_UNDER_REVIEW}


def test_unknown_listing_or_document_returns_404(client: TestClient, db: psycopg.Connection, listing_id: int) -> None:
    db.execute("DELETE FROM documents WHERE document_type = 'boat_registration'")

    assert client.get("/admin/listings/999999", headers=ADMIN).status_code == 404
    assert review(client, listing_id, "boat_registration", version=1).status_code == 404
    download = client.get(f"/admin/listings/{listing_id}/documents/boat_registration/file", headers=ADMIN)
    assert download.status_code == 404


# --- Listing decisions ---------------------------------------------------------------------------


def test_approved_listing_is_published_with_reviewer_and_time(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    assert listing_id not in trip_ids(client)
    approve_documents(client, listing_id)

    response = decide(client, listing_id, "approve")

    body = response.json()
    assert response.status_code == 200
    assert body["status"] == "approved"
    assert body["approval_blockers"] == ["not_pending"]
    assert body["last_review"]["decision"] == "approved"
    assert body["last_review"]["reviewer_name"] == "Test Admin"
    assert body["history"][0]["document_type"] is None and body["history"][0]["decision"] == "approved"
    assert listing_id in trip_ids(client)
    owner_listing = client.get(f"/owner/listings/{listing_id}", headers=OWNER).json()
    assert owner_listing["status"] == "approved" and owner_listing["review_decision"] == "approved"
    assert client.get("/me", headers=OWNER).json()["verified_operator"] is True


def test_listing_with_unreviewed_document_cannot_be_approved(client: TestClient, listing_id: int) -> None:
    for document_type in ALL_TYPES[:3]:
        review(client, listing_id, document_type)

    response = decide(client, listing_id, "approve")

    assert response.status_code == 409
    assert response.json() == {"detail": admin_review.APPROVAL_BLOCKED}
    assert detail(client, listing_id)["status"] == "pending_review"


def test_rejected_document_blocks_listing_approval(client: TestClient, listing_id: int) -> None:
    approve_documents(client, listing_id)
    review(client, listing_id, "boat_registration", "rejected", note="Registration belongs to another boat")

    assert decide(client, listing_id, "approve").status_code == 409
    assert detail(client, listing_id)["approval_blockers"] == ["documents_not_approved"]


def test_missing_required_document_blocks_listing_approval(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    approve_documents(client, listing_id)
    db.execute("DELETE FROM documents WHERE document_type = 'captain_license'")

    response = decide(client, listing_id, "approve")

    assert response.status_code == 409
    assert detail(client, listing_id)["approval_blockers"] == ["documents_missing"]
    assert listing_id not in trip_ids(client)


def test_document_that_expired_after_approval_blocks_listing_approval(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    approve_documents(client, listing_id)
    db.execute(
        "UPDATE documents SET expiry_date = %s WHERE document_type = 'owner_id'", (date.today() - timedelta(days=1),)
    )

    assert decide(client, listing_id, "approve").status_code == 409
    assert detail(client, listing_id)["approval_blockers"] == ["documents_failed_checks"]


def test_listing_decision_from_an_outdated_screen_is_refused(client: TestClient, listing_id: int) -> None:
    approve_documents(client, listing_id)
    seen = detail(client, listing_id)["version"]
    client.post(f"/owner/listings/{listing_id}/withdraw", headers=OWNER)
    client.put(f"/owner/listings/{listing_id}", headers=OWNER, json=valid_body(price_sar="999.00"))
    client.post(f"/owner/listings/{listing_id}/submit", headers=OWNER)

    response = decide(client, listing_id, "approve", expected_version=seen)

    assert response.status_code == 409
    assert response.json() == {"detail": admin_review.LISTING_CHANGED}
    assert detail(client, listing_id)["status"] == "pending_review"


@pytest.mark.parametrize("status", ["draft", "archived"])
def test_listings_not_under_review_cannot_be_decided(
    client: TestClient, db: psycopg.Connection, listing_id: int, status: str
) -> None:
    db.execute("UPDATE trip_listings SET status = %s", (status,))

    assert decide(client, listing_id, "approve", expected_version=1).status_code == 404
    assert decide(client, listing_id, "reject", reason="Not acceptable", expected_version=1).status_code == 404


def test_approved_listing_cannot_be_rejected_and_repeat_approval_changes_nothing(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    approve_documents(client, listing_id)
    assert decide(client, listing_id, "approve").status_code == 200

    assert decide(client, listing_id, "approve").status_code == 200
    rejected = decide(client, listing_id, "reject", reason="Changed my mind about it")

    assert rejected.status_code == 409
    assert [event for event in events(db) if event[0] is None] == [(None, "approved", None)]


@pytest.mark.parametrize("reason", ["", "    ", "no", "!!!!!!!!"])
def test_listing_rejection_needs_a_clear_reason(
    client: TestClient, db: psycopg.Connection, listing_id: int, reason: str
) -> None:
    assert decide(client, listing_id, "reject", reason=reason).status_code == 422
    assert decide(client, listing_id, "reject").status_code == 422
    assert detail(client, listing_id)["status"] == "pending_review"
    assert events(db) == []


def test_rejected_owner_sees_the_reason_corrects_and_resubmits(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    approve_documents(client, listing_id)
    review(client, listing_id, "boat_license", "rejected", note="The licence photo is blurred")
    stale_version = document(client, listing_id, "boat_license")["version"]
    rejection = decide(client, listing_id, "reject", reason="Please upload a clear boat licence")
    assert rejection.status_code == 200
    assert rejection.json()["last_review"]["note"] == "Please upload a clear boat licence"
    assert listing_id not in trip_ids(client)

    owner_listing = client.get(f"/owner/listings/{listing_id}", headers=OWNER).json()
    assert owner_listing["status"] == "rejected"
    assert owner_listing["review_decision"] == "rejected"
    assert owner_listing["review_note"] == "Please upload a clear boat licence"
    assert owner_listing["reviewed_at"] is not None
    assert owner_listing["missing_documents"] == ["boat_license"]
    assert "edit" in owner_listing["allowed_actions"] and "submit" not in owner_listing["allowed_actions"]

    replaced = upload(client, listing_id, "boat_license", content=PNG, content_type="image/png", name="licence.png")
    assert replaced.status_code == 200 and replaced.json()["review_note"] is None
    assert client.post(f"/owner/listings/{listing_id}/submit", headers=OWNER).status_code == 200

    resubmitted = detail(client, listing_id)
    by_type = {item["document_type"]: item for item in resubmitted["documents"]}
    assert resubmitted["status"] == "pending_review"
    assert by_type["boat_license"]["validation_status"] == "pending_review"
    assert by_type["owner_id"]["validation_status"] == "approved"
    assert resubmitted["last_review"]["decision"] == "rejected"
    assert [(event["document_type"], event["decision"]) for event in resubmitted["history"]][:2] == [
        (None, "rejected"),
        ("boat_license", "rejected"),
    ]
    # A decision made on the replaced file cannot apply to the new one.
    assert review(client, listing_id, "boat_license", version=stale_version).status_code == 409

    review(client, listing_id, "boat_license")
    assert decide(client, listing_id, "approve").status_code == 200
    assert listing_id in trip_ids(client)


def test_pending_and_rejected_listings_stay_private_and_showcase_is_kept(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    load_seed(db, SHOWCASE_SEED_FILE)
    showcase = trip_ids(client)
    rejected_id = submitted_listing(client, title="Morning fishing trip")
    decide(client, rejected_id, "reject", reason="Price is not realistic for this trip")

    assert len(showcase) == 6
    assert trip_ids(client) == showcase
    assert queue(client, status="approved") == []
    approve_documents(client, listing_id)
    decide(client, listing_id, "approve")
    assert trip_ids(client) == sorted([*showcase, listing_id])


def test_summary_counts_listings_and_documents_awaiting_review(
    client: TestClient, db: psycopg.Connection, listing_id: int
) -> None:
    load_seed(db, SHOWCASE_SEED_FILE)
    rejected_id = submitted_listing(client, title="Morning fishing trip")
    decide(client, rejected_id, "reject", reason="Price is not realistic for this trip")
    review(client, listing_id, "owner_id")

    summary = client.get("/admin/summary", headers=ADMIN).json()

    assert (summary["listings_pending_review"], summary["listings_approved"], summary["listings_rejected"]) == (1, 0, 1)
    assert summary["documents_pending_review"] == 3


# --- Concurrency ---------------------------------------------------------------------------------


@pytest.fixture
def context(document_storage_dir: Path) -> CheckContext:
    return CheckContext(DocumentStorage(document_storage_dir), 5 * 1024 * 1024, 30, date.today())


def admin_id(db: psycopg.Connection, uid: str = ADMIN_UID) -> int:
    return db.execute(
        "SELECT a.admin_id FROM administrators a JOIN users u USING (user_id) WHERE u.firebase_uid = %s", (uid,)
    ).fetchone()[0]


def run_in_thread(action: Any) -> tuple[threading.Thread, dict[str, Any]]:
    outcome: dict[str, Any] = {}

    def target() -> None:
        try:
            outcome["result"] = action()
        except Exception as error:  # noqa: BLE001  (the test inspects the error)
            outcome["error"] = error

    thread = threading.Thread(target=target)
    thread.start()
    return thread, outcome


def test_concurrent_document_decisions_cannot_both_apply(
    client: TestClient, db: psycopg.Connection, connect: ConnectionFactory, context: CheckContext, listing_id: int
) -> None:
    version = document(client, listing_id, "owner_id")["version"]
    reviewer = admin_id(db)
    with connect() as first, connect() as second:
        with first.transaction():
            admin_review.review_document(
                first, context, reviewer, listing_id, "owner_id",
                DocumentReview(decision="approved", expected_version=version),
            )
            thread, outcome = run_in_thread(
                lambda: admin_review.review_document(
                    second,
                    context,
                    reviewer,
                    listing_id,
                    "owner_id",
                    DocumentReview(decision="rejected", note="Photo is blurred", expected_version=version),
                )
            )
            thread.join(timeout=0.5)
            assert thread.is_alive(), "the second decision must wait for the listing lock"
        thread.join(timeout=10)

    assert isinstance(outcome.get("error"), ReviewRefused)
    assert document(client, listing_id, "owner_id")["validation_status"] == "approved"
    assert events(db) == [("owner_id", "approved", None)]


def test_owner_withdrawing_during_approval_wins_or_waits(
    client: TestClient, db: psycopg.Connection, connect: ConnectionFactory, context: CheckContext, listing_id: int
) -> None:
    approve_documents(client, listing_id)
    version = detail(client, listing_id)["version"]
    reviewer = admin_id(db)
    with connect() as owner_connection, connect() as admin_connection:
        with owner_connection.transaction():
            owner_connection.execute("UPDATE trip_listings SET status = 'draft' WHERE listing_id = %s", (listing_id,))
            thread, outcome = run_in_thread(
                lambda: admin_review.approve_listing(
                    admin_connection, context, reviewer, listing_id, ListingApproval(expected_version=version)
                )
            )
            thread.join(timeout=0.5)
            assert thread.is_alive(), "the approval must wait for the owner's change"
        thread.join(timeout=10)

    assert outcome == {"result": None}
    assert db.execute("SELECT status, review_decision FROM trip_listings").fetchone() == ("draft", None)
    assert listing_id not in trip_ids(client)


# --- Database rules ------------------------------------------------------------------------------


def test_database_requires_explanations_and_bumps_versions(db: psycopg.Connection, listing_id: int) -> None:
    reviewer = admin_id(db)
    before = db.execute("SELECT version FROM trip_listings").fetchone()[0]
    with pytest.raises(psycopg.errors.CheckViolation):
        db.execute(
            "UPDATE documents SET validation_status = 'rejected', reviewed_by_admin_id = %s, reviewed_at = now()",
            (reviewer,),
        )
    with pytest.raises(psycopg.errors.CheckViolation):
        db.execute(
            "UPDATE trip_listings SET review_decision = 'rejected', reviewed_by_admin_id = %s, reviewed_at = now()",
            (reviewer,),
        )
    with pytest.raises(psycopg.errors.CheckViolation):
        db.execute(
            "INSERT INTO review_events (listing_id, admin_id, decision) VALUES (%s, %s, 'rejected')",
            (listing_id, reviewer),
        )
    db.execute("UPDATE trip_listings SET version = 1, title = 'Renamed trip'")

    assert db.execute("SELECT version FROM trip_listings").fetchone()[0] == before + 1


def test_documents_of_each_format_can_be_previewed(client: TestClient) -> None:
    listing_id = create(client)["id"]
    samples = {"owner_id": (PDF, "application/pdf"), "captain_license": (JPEG, "image/jpeg")}
    for document_type in ALL_TYPES:
        content, content_type = samples.get(document_type, (PNG, "image/png"))
        name = "scan." + {"application/pdf": "pdf", "image/jpeg": "jpg", "image/png": "png"}[content_type]
        upload(client, listing_id, document_type, content=content, content_type=content_type, name=name)
    client.post(f"/owner/listings/{listing_id}/submit", headers=OWNER)

    for document_type in ALL_TYPES:
        content, content_type = samples.get(document_type, (PNG, "image/png"))
        response = client.get(f"/admin/listings/{listing_id}/documents/{document_type}/file", headers=ADMIN)
        assert response.status_code == 200
        assert (response.content, response.headers["content-type"]) == (content, content_type)
