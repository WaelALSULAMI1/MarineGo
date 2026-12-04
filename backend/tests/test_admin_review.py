"""Administrator verification and moderation against a real PostgreSQL schema, real signed tokens and temporary
file storage: owners, boats and captains are verified once, and verified owners publish trips themselves."""

import threading
from collections.abc import Iterator
from datetime import date, timedelta
from pathlib import Path
from typing import Any

import psycopg
import pytest
from fastapi.testclient import TestClient

from app import admin_review
from app.admin_review import CheckContext, DocumentReview, ReviewRefused
from app.document_storage import DocumentStorage
from app.grant_admin import grant_admin
from app.migrations import SHOWCASE_SEED_FILE, load_seed
from tests.conftest import ConnectionFactory
from tests.test_auth import bearer, make_token, register, register_customer, register_owner
from tests.test_documents import BOAT, JPEG, PDF, PNG, register_captain, upload
from tests.test_owner_listings import (  # noqa: F401  (trusted_certificates is an autouse fixture)
    CUSTOMER,
    OTHER_OWNER_UID,
    OWNER,
    auth_settings,
    build_client,
    create,
    trusted_certificates,
)

ADMIN_UID = "adminUid0001"
ADMIN_EMAIL = "admin.test@example.com"
ADMIN = bearer(make_token(ADMIN_UID, ADMIN_EMAIL))
EXPIRY = (date.today() + timedelta(days=400)).isoformat()


@pytest.fixture
def client(db: psycopg.Connection) -> Iterator[TestClient]:
    with build_client(db, auth_settings()) as test_client:
        register_owner(test_client)
        register_customer(test_client)
        assert register(test_client, ADMIN_UID, ADMIN_EMAIL, full_name="Test Admin", role="customer").status_code == 201
        grant_admin(db, ADMIN_EMAIL)
        yield test_client


def requests(client: TestClient) -> list[dict[str, Any]]:
    response = client.get("/admin/verification-requests", headers=ADMIN)
    assert response.status_code == 200, response.text
    return response.json()


def review_document(client: TestClient, document_id: int, decision: str = "approved", note: str | None = None) -> Any:
    version = client.get(f"/admin/documents/{document_id}", headers=ADMIN).json()["version"]
    body = {"decision": decision, "note": note, "expected_version": version}
    return client.post(f"/admin/documents/{document_id}/review", headers=ADMIN, json=body)


def review_boat(client: TestClient, boat_id: int, decision: str = "approved", note: str | None = None) -> Any:
    boats = client.get("/admin/boats", headers=ADMIN).json()
    version = next(boat for boat in boats if boat["id"] == boat_id)["version"]
    body = {"decision": decision, "note": note, "expected_version": version}
    return client.post(f"/admin/boats/{boat_id}/review", headers=ADMIN, json=body)


def approve_everything_waiting(client: TestClient) -> None:
    for item in requests(client):
        if item["kind"] == "boat":
            assert review_boat(client, item["boat_id"]).status_code == 200
        else:
            assert review_document(client, item["document_id"]).status_code == 200


def boat_with_documents(client: TestClient, **overrides: Any) -> int:
    boat_id = client.post("/owner/boats", headers=OWNER, json=BOAT | overrides).json()["id"]
    for kind in ("boat_license", "boat_registration"):
        assert upload(client, f"/owner/boats/{boat_id}/documents/{kind}", expiry_date=EXPIRY).status_code == 201
    return boat_id


def captain_with_license(client: TestClient) -> int:
    captain_id = register_captain(client)["id"]
    assert upload(client, f"/owner/captains/{captain_id}/license", expiry_date=EXPIRY).status_code == 201
    return captain_id


def verified_owner(client: TestClient) -> dict[str, int]:
    """Runs the whole verification: identity, one boat and one captain, each approved by the administrator."""
    upload(client, expiry_date=EXPIRY)
    resources = {"boat_id": boat_with_documents(client), "captain_id": captain_with_license(client)}
    approve_everything_waiting(client)
    return resources


def publish(client: TestClient, listing_id: int) -> Any:
    return client.post(f"/owner/listings/{listing_id}/publish", headers=OWNER)


def public_ids(client: TestClient) -> set[int]:
    return {trip["id"] for trip in client.get("/trips").json()}


def owner_id(db: psycopg.Connection, uid: str = "ownerUid0001") -> int:
    return db.execute(
        "SELECT o.owner_id FROM boat_owners o JOIN users u USING (user_id) WHERE u.firebase_uid = %s", (uid,)
    ).fetchone()[0]


def identity_document(client: TestClient) -> int:
    return next(item["id"] for item in client.get("/owner/documents", headers=OWNER).json()
                if item["document_type"] == "owner_id" and item["validation_status"] == "approved")


# --- End-to-end verification and publishing -----------------------------------------------------


def test_owner_verification_then_direct_publishing(client: TestClient, db: psycopg.Connection) -> None:
    assert client.get("/owner/summary", headers=OWNER).json()["verification_status"] == "unverified"

    upload(client, expiry_date=EXPIRY)
    [identity] = requests(client)
    assert (identity["kind"], identity["owner_name"], identity["is_renewal"]) == ("owner_identity", "Test Owner", False)
    assert review_document(client, identity["document_id"]).status_code == 200
    assert client.get("/owner/summary", headers=OWNER).json()["verification_status"] == "verified"
    assert client.get("/me", headers=OWNER).json()["verified_operator"] is True

    boat_id = boat_with_documents(client)
    captain_id = captain_with_license(client)
    assert sorted(item["kind"] for item in requests(client)) == [
        "boat", "boat_document", "boat_document", "captain_license",
    ]
    approve_everything_waiting(client)
    assert requests(client) == []
    assert client.get("/owner/boats", headers=OWNER).json()[0]["status"] == "verified"
    assert client.get("/owner/captains", headers=OWNER).json()[0]["status"] == "verified"

    first = create(client, title="رحلة صباحية Morning trip", boat_id=boat_id, captain_id=captain_id)["id"]
    published = publish(client, first)
    assert (published.status_code, published.json()["status"]) == (200, "published")
    second = create(client, title="Evening trip", boat_id=boat_id, captain_id=captain_id)["id"]
    assert publish(client, second).status_code == 200

    assert public_ids(client) == {first, second}
    assert requests(client) == []
    assert db.execute("SELECT count(*) FROM review_events WHERE listing_id IS NOT NULL").fetchone() == (0,)


def test_a_new_boat_waits_for_review_while_the_verified_one_stays_usable(client: TestClient) -> None:
    verified = verified_owner(client)
    new_boat = boat_with_documents(client, name="Second boat", registration_number="JED-2")
    first = create(client, **verified)["id"]
    second = create(client, boat_id=new_boat, captain_id=verified["captain_id"])["id"]

    assert publish(client, first).status_code == 200
    assert publish(client, second).json()["blockers"] == ["boat_not_verified"]

    approve_everything_waiting(client)
    assert publish(client, second).status_code == 200


def test_rejected_boat_needs_a_reason_and_shows_it_to_the_owner(client: TestClient) -> None:
    boat_id = boat_with_documents(client)

    assert review_boat(client, boat_id, "rejected").status_code == 422
    rejected = review_boat(client, boat_id, "rejected", "The registration number does not match the document")

    assert (rejected.status_code, rejected.json()["status"]) == (200, "rejected")
    owner_view = client.get("/owner/boats", headers=OWNER).json()[0]
    assert owner_view["review_note"] == "The registration number does not match the document"
    changed = client.put(f"/owner/boats/{boat_id}", headers=OWNER, json=BOAT | {"registration_number": "JED-1235"})
    assert changed.json()["review_status"] == "pending_review"
    assert "boat" in [item["kind"] for item in requests(client)]


def test_renewal_keeps_the_approved_document_until_its_replacement_is_approved(
    client: TestClient, db: psycopg.Connection
) -> None:
    verified = verified_owner(client)
    listing_id = create(client, **verified)["id"]
    publish(client, listing_id)
    old_id = identity_document(client)

    renewal = upload(client, content=PNG, content_type="image/png", name="renewed.png", expiry_date=EXPIRY).json()
    [item] = requests(client)
    assert (item["document_id"], item["is_renewal"]) == (renewal["id"], True)
    assert listing_id in public_ids(client)

    assert review_document(client, renewal["id"], "rejected", "The photo is blurred").status_code == 200
    assert client.get("/owner/summary", headers=OWNER).json()["verification_status"] == "verified"
    assert listing_id in public_ids(client)

    second = upload(client, content=PNG, content_type="image/png", name="sharper.png", expiry_date=EXPIRY).json()
    assert review_document(client, second["id"]).status_code == 200
    statuses = dict(db.execute("SELECT document_id, validation_status FROM documents WHERE document_type = 'owner_id'"))
    assert statuses == {old_id: "superseded", renewal["id"]: "rejected", second["id"]: "approved"}
    assert listing_id in public_ids(client)
    history = client.get(f"/admin/owners/{owner_id(db)}", headers=ADMIN).json()["history"]
    assert [event["decision"] for event in history if event["document_type"] == "owner_id"] == [
        "approved", "rejected", "approved",
    ]


def test_expired_or_revoked_documents_stop_publishing_and_booking(client: TestClient, db: psycopg.Connection) -> None:
    verified = verified_owner(client)
    listing_id = create(client, **verified)["id"]
    publish(client, listing_id)
    draft = create(client, **verified)["id"]

    db.execute("UPDATE documents SET expiry_date = current_date - 1 WHERE document_type = 'captain_license'")
    assert listing_id not in public_ids(client)
    assert publish(client, draft).json()["blockers"] == ["captain_not_verified"]
    db.execute("UPDATE documents SET expiry_date = NULL")
    assert listing_id in public_ids(client)

    assert review_document(client, identity_document(client), "revoked").status_code == 422
    revoked = review_document(client, identity_document(client), "revoked", "The identity document was forged")
    assert revoked.json()["validation_status"] == "revoked"
    assert listing_id not in public_ids(client)
    assert client.get(f"/trips/{listing_id}/availability").status_code == 404
    assert publish(client, draft).json()["blockers"] == ["owner_not_verified"]
    assert client.get("/owner/summary", headers=OWNER).json()["verification_status"] == "rejected"


def test_owner_suspension_hides_listings_and_restoring_brings_them_back(
    client: TestClient, db: psycopg.Connection
) -> None:
    listing_id = create(client, **verified_owner(client))["id"]
    publish(client, listing_id)
    path = f"/admin/owners/{owner_id(db)}"

    assert client.post(f"{path}/suspend", headers=ADMIN, json={"reason": ""}).status_code == 422
    suspended = client.post(f"{path}/suspend", headers=ADMIN, json={"reason": "Customer safety complaints"})
    assert suspended.json()["verification_status"] == "suspended"
    assert listing_id not in public_ids(client)
    assert client.get("/owner/summary", headers=OWNER).json()["verification_status"] == "suspended"
    assert client.post(f"{path}/suspend", headers=ADMIN, json={"reason": "Another reason"}).status_code == 409

    restored = client.post(f"{path}/restore", headers=ADMIN)
    assert restored.json()["verification_status"] == "verified"
    assert listing_id in public_ids(client)
    assert [event["decision"] for event in restored.json()["history"]][:2] == ["restored", "suspended"]


def test_boat_suspension_affects_only_that_boat(client: TestClient) -> None:
    verified = verified_owner(client)
    other_boat = boat_with_documents(client, name="Other boat", registration_number="JED-7")
    approve_everything_waiting(client)
    on_suspended = create(client, **verified)["id"]
    on_other = create(client, boat_id=other_boat, captain_id=verified["captain_id"])["id"]
    publish(client, on_suspended)
    publish(client, on_other)

    suspend = f"/admin/boats/{verified['boat_id']}/suspend"
    response = client.post(suspend, headers=ADMIN, json={"reason": "Failed inspection"})

    assert response.json()["status"] == "suspended"
    assert public_ids(client) == {on_other}
    client.post(f"/admin/boats/{verified['boat_id']}/restore", headers=ADMIN)
    assert public_ids(client) == {on_suspended, on_other}


def test_trip_moderation_suspends_and_restores_without_an_approval_queue(
    client: TestClient, db: psycopg.Connection
) -> None:
    listing_id = create(client, **verified_owner(client))["id"]
    publish(client, listing_id)
    draft = create(client)["id"]
    path = f"/admin/listings/{listing_id}"

    listed = client.get("/admin/listings", headers=ADMIN, params={"status": "published"}).json()
    assert [(item["id"], item["blockers"]) for item in listed] == [(listing_id, [])]
    refused = client.post(f"/admin/listings/{draft}/suspend", headers=ADMIN, json={"reason": "Spam text"})
    assert refused.status_code == 409

    suspended = client.post(f"{path}/suspend", headers=ADMIN, json={"reason": "Misleading photos"}).json()
    assert (suspended["status"], suspended["moderation_note"]) == ("suspended", "Misleading photos")
    assert listing_id not in public_ids(client)
    assert client.post(f"/owner/listings/{listing_id}/publish", headers=OWNER).status_code == 409

    db.execute("UPDATE boats SET suspended_at = now(), suspension_note = 'Inspection due'")
    blocked = client.post(f"{path}/restore", headers=ADMIN)
    assert blocked.status_code == 409 and "boat_not_verified" in blocked.json()["detail"]
    db.execute("UPDATE boats SET suspended_at = NULL, suspension_note = NULL")

    restored = client.post(f"{path}/restore", headers=ADMIN).json()
    assert (restored["status"], restored["moderation_note"]) == ("published", None)
    assert listing_id in public_ids(client)
    assert [event["decision"] for event in restored["history"]] == ["restored", "suspended"]


def test_old_approval_routes_are_gone(client: TestClient) -> None:
    listing_id = create(client)["id"]

    for action in ("approve", "reject"):
        response = client.post(f"/admin/listings/{listing_id}/{action}", headers=ADMIN, json={"expected_version": 1})
        assert response.status_code in (404, 405)
    assert client.post(f"/owner/listings/{listing_id}/submit", headers=OWNER).status_code in (404, 405)


# --- Document decisions -------------------------------------------------------------------------


def test_rejection_needs_a_note_and_the_owner_sees_it(client: TestClient) -> None:
    document_id = upload(client).json()["id"]

    assert review_document(client, document_id, "rejected").status_code == 422
    assert review_document(client, document_id, "rejected", "  The scan is unreadable  ").status_code == 200

    owner_view = client.get("/owner/documents", headers=OWNER).json()[0]
    assert (owner_view["validation_status"], owner_view["review_note"]) == ("rejected", "The scan is unreadable")


def test_decisions_on_an_outdated_version_or_state_are_refused(client: TestClient) -> None:
    document_id = upload(client).json()["id"]
    version = client.get(f"/admin/documents/{document_id}", headers=ADMIN).json()["version"]
    upload(client, content=PNG, content_type="image/png", name="new.png")

    stale = client.post(
        f"/admin/documents/{document_id}/review",
        headers=ADMIN,
        json={"decision": "approved", "expected_version": version},
    )

    assert stale.status_code == 409
    assert review_document(client, document_id).status_code == 200
    assert review_document(client, document_id).status_code == 200  # The same decision again changes nothing.
    assert review_document(client, document_id, "rejected", "Too late").status_code == 409


def test_a_document_failing_the_file_checks_cannot_be_approved(
    client: TestClient, document_storage_dir: Path
) -> None:
    document_id = upload(client).json()["id"]
    for path in document_storage_dir.iterdir():
        path.write_bytes(PNG)

    document = client.get(f"/admin/documents/{document_id}", headers=ADMIN).json()
    assert document["format_checks"] == "failed"
    response = review_document(client, document_id)

    assert response.status_code == 409
    assert response.json()["detail"] == "The document does not pass the file and date checks, so it cannot be approved"


def test_admin_downloads_a_document_as_a_private_attachment(client: TestClient) -> None:
    document_id = upload(client).json()["id"]

    response = client.get(f"/admin/documents/{document_id}/file", headers=ADMIN)

    assert (response.status_code, response.content) == (200, PDF)
    assert response.headers["content-disposition"].startswith("attachment;")
    assert response.headers["cache-control"] == "no-store"


def test_legacy_listing_documents_stay_visible_as_history(client: TestClient, db: psycopg.Connection) -> None:
    listing_id = create(client)["id"]
    db.execute(
        "INSERT INTO documents (listing_id, owner_id, document_type) VALUES (%s, %s, 'boat_license')",
        (listing_id, owner_id(db)),
    )

    listing = client.get(f"/admin/listings/{listing_id}", headers=ADMIN).json()

    assert [(item["document_type"], item["listing_id"]) for item in listing["legacy_documents"]] == [
        ("boat_license", listing_id),
    ]
    assert requests(client) == []
    legacy_id = listing["legacy_documents"][0]["id"]
    assert review_document(client, legacy_id).status_code == 404


# --- Overview pages ------------------------------------------------------------------------------


def test_owner_and_boat_overviews(client: TestClient, db: psycopg.Connection) -> None:
    verified_owner(client)
    register_owner(client, OTHER_OWNER_UID, "owner.two@example.com")
    load_seed(db, SHOWCASE_SEED_FILE)

    owners = client.get("/admin/owners", headers=ADMIN).json()
    assert [(owner["business_name"], owner["verification_status"], owner["boats"]) for owner in owners] == [
        ("Test Boats", "verified", 1), ("Test Boats", "unverified", 0),
    ]
    assert [owner["owner_name"] for owner in client.get("/admin/owners", headers=ADMIN,
                                                         params={"status": "unverified"}).json()] == ["Test Owner"]
    detail = client.get(f"/admin/owners/{owner_id(db)}", headers=ADMIN).json()
    assert len(detail["registered_boats"]) == len(detail["registered_captains"]) == 1
    assert {item["document_type"] for item in detail["documents"]} == {
        "owner_id", "boat_license", "boat_registration", "captain_license",
    }
    boats = client.get("/admin/boats", headers=ADMIN, params={"status": "verified"}).json()
    assert [(boat["name"], boat["business_name"]) for boat in boats] == [("Sea Breeze", "Test Boats")]


def test_summary_counts_follow_the_new_workflow(client: TestClient) -> None:
    listing_id = create(client, **verified_owner(client))["id"]
    publish(client, listing_id)
    boat_with_documents(client, name="Waiting boat", registration_number="JED-3")

    summary = client.get("/admin/summary", headers=ADMIN).json()

    assert {key: value for key, value in summary.items() if key != "users_by_role"} == {
        "verification_requests": 3,
        "verified_owners": 1,
        "suspended_owners": 0,
        "registered_boats": 2,
        "boats_awaiting_approval": 1,
        "published_listings": 1,
        "suspended_listings": 0,
    }


# --- Access control ------------------------------------------------------------------------------

ADMIN_ENDPOINTS = [
    ("get", "/admin/verification-requests", None),
    ("get", "/admin/documents/1", None),
    ("get", "/admin/documents/1/file", None),
    ("post", "/admin/documents/1/review", {"decision": "approved", "expected_version": 1}),
    ("get", "/admin/owners", None),
    ("get", "/admin/owners/1", None),
    ("post", "/admin/owners/1/suspend", {"reason": "Fraud check"}),
    ("post", "/admin/owners/1/restore", None),
    ("get", "/admin/boats", None),
    ("post", "/admin/boats/1/review", {"decision": "approved", "expected_version": 1}),
    ("post", "/admin/boats/1/suspend", {"reason": "Inspection"}),
    ("post", "/admin/boats/1/restore", None),
    ("get", "/admin/listings", None),
    ("get", "/admin/listings/1", None),
    ("post", "/admin/listings/1/suspend", {"reason": "Misleading"}),
    ("post", "/admin/listings/1/restore", None),
]


@pytest.mark.parametrize(("method", "path", "body"), ADMIN_ENDPOINTS)
def test_only_administrators_reach_admin_endpoints(
    client: TestClient, db: psycopg.Connection, method: str, path: str, body: Any
) -> None:
    upload(client)
    before = db.execute("SELECT validation_status FROM documents").fetchall()

    assert client.request(method, path, json=body).status_code == 401
    for headers in (CUSTOMER, OWNER):
        assert client.request(method, path, headers=headers, json=body).status_code == 403
    assert db.execute("SELECT validation_status FROM documents").fetchall() == before
    assert db.execute("SELECT count(*) FROM review_events").fetchone() == (0,)


def test_verified_owner_gains_no_administrator_access(client: TestClient) -> None:
    verified_owner(client)

    for method, path, body in ADMIN_ENDPOINTS:
        assert client.request(method, path, headers=OWNER, json=body).status_code == 403


def test_unknown_items_are_404(client: TestClient) -> None:
    for method, path, body in ADMIN_ENDPOINTS:
        if "/1" in path:
            response = client.request(method, path.replace("/1", "/999999"), headers=ADMIN, json=body)
            assert response.status_code == 404, path


# --- Document checks, notes and privacy ----------------------------------------------------------


@pytest.mark.parametrize("note", ["", "   ", "abc", "12345", "x" * 1001])
def test_refusals_need_a_clear_note(client: TestClient, note: str) -> None:
    document_id = upload(client).json()["id"]

    assert review_document(client, document_id, "rejected", note).status_code == 422
    assert client.get(f"/admin/documents/{document_id}", headers=ADMIN).json()["validation_status"] == "pending_review"


def test_reviewer_and_time_cannot_be_sent_by_the_client(client: TestClient) -> None:
    document_id = upload(client).json()["id"]
    body = {"decision": "approved", "expected_version": 1, "reviewed_by_admin_id": 99, "reviewed_at": "2020-01-01"}

    assert client.post(f"/admin/documents/{document_id}/review", headers=ADMIN, json=body).status_code == 422


def test_expiry_states_are_reported_and_an_expired_document_cannot_be_approved(
    client: TestClient, db: psycopg.Connection
) -> None:
    soon = upload(client, expiry_date=(date.today() + timedelta(days=5)).isoformat()).json()["id"]
    assert client.get(f"/admin/documents/{soon}", headers=ADMIN).json()["expiry_state"] == "expiring_soon"
    db.execute("UPDATE documents SET expiry_date = NULL")
    assert client.get(f"/admin/documents/{soon}", headers=ADMIN).json()["expiry_state"] == "not_provided"
    db.execute("UPDATE documents SET expiry_date = current_date - 1")

    document = client.get(f"/admin/documents/{soon}", headers=ADMIN).json()
    assert (document["expiry_state"], document["format_checks"]) == ("expired", "failed")
    assert review_document(client, soon).status_code == 409


def test_missing_or_damaged_stored_files_are_reported(client: TestClient, document_storage_dir: Path) -> None:
    document_id = upload(client).json()["id"]
    [stored] = list(document_storage_dir.iterdir())

    stored.write_bytes(PNG)
    assert client.get(f"/admin/documents/{document_id}/file", headers=ADMIN).status_code == 409
    stored.unlink()
    missing = client.get(f"/admin/documents/{document_id}/file", headers=ADMIN)
    assert (missing.status_code, missing.json()["detail"]) == (
        404, "The document file is missing; the owner must upload it again",
    )
    checks = {check["code"]: check["result"] for check in client.get(
        f"/admin/documents/{document_id}", headers=ADMIN).json()["checks"]}
    assert checks["file_present"] == "failed"
    assert review_document(client, document_id).status_code == 409


@pytest.mark.parametrize(("content", "content_type", "name"), [(PDF, "application/pdf", "id.pdf"),
                                                               (PNG, "image/png", "id.png"),
                                                               (JPEG, "image/jpeg", "id.jpg")])
def test_each_format_is_sent_to_the_administrator_unchanged(
    client: TestClient, content: bytes, content_type: str, name: str
) -> None:
    document_id = upload(client, content=content, content_type=content_type, name=name).json()["id"]

    response = client.get(f"/admin/documents/{document_id}/file", headers=ADMIN)

    assert (response.status_code, response.content, response.headers["content-type"]) == (200, content, content_type)


def test_admin_responses_keep_storage_keys_and_accounts_private(client: TestClient, db: psycopg.Connection) -> None:
    verified_owner(client)
    upload(client, content=PNG, content_type="image/png", name="renewal.png")
    key = db.execute("SELECT storage_key FROM documents LIMIT 1").fetchone()[0]
    texts = "".join(
        client.get(path, headers=ADMIN).text
        for path in ("/admin/verification-requests", f"/admin/owners/{owner_id(db)}", "/admin/boats", "/admin/owners")
    )

    for private in (key, "storage_key", "ownerUid0001", "owner.test@example.com", "firebase"):
        assert private not in texts


def test_concurrent_decisions_on_one_document_cannot_both_apply(
    client: TestClient, db: psycopg.Connection, connect: ConnectionFactory, document_storage_dir: Path
) -> None:
    document_id = upload(client).json()["id"]
    version = client.get(f"/admin/documents/{document_id}", headers=ADMIN).json()["version"]
    admin_id = db.execute("SELECT admin_id FROM administrators").fetchone()[0]
    context = CheckContext(DocumentStorage(document_storage_dir), 5 * 1024 * 1024, 30, date.today())
    reviews = [
        DocumentReview(decision="approved", expected_version=version),
        DocumentReview(decision="rejected", note="The scan is unreadable", expected_version=version),
    ]
    barrier = threading.Barrier(len(reviews))
    outcomes: list[object] = []

    def decide(review: DocumentReview) -> None:
        with connect() as connection:
            barrier.wait()
            try:
                outcomes.append(admin_review.review_document(connection, context, admin_id, document_id, review))
            except ReviewRefused as error:
                outcomes.append(error)

    threads = [threading.Thread(target=decide, args=(review,)) for review in reviews]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join(timeout=30)

    assert sorted(type(outcome).__name__ for outcome in outcomes) == ["AdminDocument", "ReviewRefused"]
    assert db.execute("SELECT count(*) FROM review_events").fetchone() == (1,)
