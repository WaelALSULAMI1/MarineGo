"""Authentication and role tests.

Tokens are real RS256 JWTs checked by the Firebase Admin SDK's normal (non-emulator) code path.
Only the download of Google's public certificates is replaced by a certificate generated here,
so signature, expiry, audience and issuer checks all run exactly as in production.
"""

import base64
import json
import re
import time
from collections.abc import Iterator
from datetime import UTC, datetime, timedelta
from typing import Any

import google.oauth2.id_token
import psycopg
import pytest
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID
from fastapi.testclient import TestClient
from google.auth import crypt, jwt

from app.config import Settings, get_settings
from app.database import get_connection
from app.grant_admin import GrantAdminError, grant_admin
from app.main import create_app
from app.migrations import DEMO_SEED_FILE, SHOWCASE_SEED_FILE, load_seed
from tests.conftest import approved_document

PROJECT_ID = "marinego-test"
KEY_ID = "test-key-1"
CUSTOMER_UID = "customerUid0001"
OWNER_UID = "ownerUid0001"


def make_signing_key() -> tuple[bytes, str]:
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "marinego-test")])
    now = datetime.now(UTC)
    certificate = (
        x509.CertificateBuilder()
        .subject_name(name)
        .issuer_name(name)
        .public_key(key.public_key())
        .serial_number(x509.random_serial_number())
        .not_valid_before(now - timedelta(days=1))
        .not_valid_after(now + timedelta(days=1))
        .sign(key, hashes.SHA256())
    )
    private_pem = key.private_bytes(
        serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()
    )
    return private_pem, certificate.public_bytes(serialization.Encoding.PEM).decode()


TRUSTED_KEY, TRUSTED_CERT = make_signing_key()
UNTRUSTED_KEY, _ = make_signing_key()


def make_token(
    uid: str = CUSTOMER_UID,
    email: str | None = "customer.test@example.com",
    *,
    expires_in: int = 3600,
    project: str = PROJECT_ID,
    key: bytes = TRUSTED_KEY,
    **claims: Any,
) -> str:
    now = int(time.time())
    payload: dict[str, Any] = {
        "iss": f"https://securetoken.google.com/{project}",
        "aud": project,
        "sub": uid,
        "auth_time": now - 60,
        "iat": now - 60,
        "exp": now + expires_in,
        "email_verified": False,
        **claims,
    }
    if email is not None:
        payload["email"] = email
    signer = crypt.RSASigner.from_string(key, KEY_ID)
    return jwt.encode(signer, payload).decode()


def bearer(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture(autouse=True)
def trusted_certificates(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("FIREBASE_AUTH_EMULATOR_HOST", raising=False)
    monkeypatch.setattr(google.oauth2.id_token, "_fetch_certs", lambda request, url: {KEY_ID: TRUSTED_CERT})


def auth_settings(project_id: str | None = PROJECT_ID) -> Settings:
    return Settings(
        _env_file=None,
        database_url="postgresql://test-only@localhost/unused",
        app_env="development",
        firebase_project_id=project_id,
    )


def build_client(db: psycopg.Connection | None, settings: Settings) -> TestClient:
    application = create_app()
    application.dependency_overrides[get_settings] = lambda: settings
    if db is not None:
        application.dependency_overrides[get_connection] = lambda: db
    return TestClient(application)


@pytest.fixture
def client(db: psycopg.Connection) -> Iterator[TestClient]:
    with build_client(db, auth_settings()) as test_client:
        yield test_client


def register(client: TestClient, uid: str, email: str, **body: Any) -> Any:
    return client.post("/me", headers=bearer(make_token(uid, email)), json=body)


def register_customer(client: TestClient, uid: str = CUSTOMER_UID, email: str = "customer.test@example.com") -> None:
    assert register(client, uid, email, full_name="Test Customer", role="customer").status_code == 201


def register_owner(client: TestClient, uid: str = OWNER_UID, email: str = "owner.test@example.com") -> None:
    response = register(client, uid, email, full_name="Test Owner", role="boat_owner", business_name="Test Boats")
    assert response.status_code == 201


# --- Token verification: every protected endpoint rejects bad tokens with 401 -----------------

PROTECTED = [("get", "/me"), ("post", "/me"), ("get", "/owner/summary"), ("get", "/admin/summary")]


@pytest.mark.parametrize(("method", "path"), PROTECTED)
def test_missing_token_returns_401(client: TestClient, method: str, path: str) -> None:
    response = client.request(method, path, json={"full_name": "Test", "role": "customer"})

    assert response.status_code == 401
    assert response.headers["www-authenticate"] == "Bearer"
    assert response.json() == {"detail": "Invalid or missing authentication token"}


@pytest.mark.parametrize(
    "authorization",
    [
        "Basic dXNlcjpwYXNz",
        "Bearer",
        "Bearer not-a-jwt",
        "Bearer a.b.c",
        f"Token {make_token()}",
    ],
)
def test_malformed_authorization_returns_401(client: TestClient, authorization: str) -> None:
    response = client.get("/me", headers={"Authorization": authorization})

    assert response.status_code == 401


@pytest.mark.parametrize(
    "token",
    [
        pytest.param(make_token(expires_in=-120), id="expired"),
        pytest.param(make_token(key=UNTRUSTED_KEY), id="forged-signature"),
        pytest.param(make_token(project="another-project"), id="other-firebase-project"),
        pytest.param(make_token(uid=""), id="empty-uid"),
        pytest.param(make_token(uid="bad uid with spaces"), id="unsupported-uid"),
    ],
)
def test_invalid_tokens_return_401(client: TestClient, token: str) -> None:
    response = client.get("/me", headers=bearer(token))

    assert response.status_code == 401
    assert response.json() == {"detail": "Invalid or missing authentication token"}


def test_unsigned_emulator_style_token_is_rejected_outside_emulator(client: TestClient) -> None:
    def encode(part: dict[str, Any]) -> str:
        return base64.urlsafe_b64encode(json.dumps(part).encode()).rstrip(b"=").decode()

    now = int(time.time())
    claims = {
        "iss": f"https://securetoken.google.com/{PROJECT_ID}",
        "aud": PROJECT_ID,
        "sub": CUSTOMER_UID,
        "iat": now,
        "exp": now + 3600,
    }
    unsigned = f"{encode({'alg': 'none', 'typ': 'JWT'})}.{encode(claims)}."

    response = client.get("/me", headers=bearer(unsigned))

    assert response.status_code == 401


def test_error_response_does_not_echo_the_token(client: TestClient) -> None:
    token = make_token(expires_in=-120)

    response = client.get("/me", headers=bearer(token))

    assert token not in response.text
    assert CUSTOMER_UID not in response.text


def test_missing_token_is_rejected_before_body_validation(client: TestClient) -> None:
    response = client.post("/me", json={"role": "administrator"})

    assert response.status_code == 401


def test_unconfigured_firebase_returns_503_but_missing_token_still_401(db: psycopg.Connection) -> None:
    with build_client(db, auth_settings(project_id=None)) as unconfigured:
        assert unconfigured.get("/me").status_code == 401
        response = unconfigured.get("/me", headers=bearer(make_token()))

    assert response.status_code == 503
    assert response.json() == {"detail": "Authentication is not configured"}


def test_public_trip_browsing_needs_no_token(client: TestClient, db: psycopg.Connection) -> None:
    load_seed(db, DEMO_SEED_FILE)
    load_seed(db, SHOWCASE_SEED_FILE)

    trips = client.get("/trips")

    assert trips.status_code == 200
    assert len(trips.json()) == 6
    assert client.get(f"/trips/{trips.json()[0]['id']}").status_code == 200


PUBLIC_PREFIXES = ("/health", "/trips")


def test_every_route_outside_public_browsing_requires_a_token(client: TestClient) -> None:
    """Guards against a future endpoint being added without authentication by mistake."""
    protected = set()
    for path, operations in client.app.openapi()["paths"].items():
        for method in operations:
            response = client.request(method, re.sub(r"\{[^}]+\}", "1", path), json={})
            if path.startswith(PUBLIC_PREFIXES):
                assert response.status_code != 401, f"{method} {path} should be public"
            else:
                assert response.status_code == 401, f"{method} {path} must require a token"
                protected.add(path)
    assert protected == {
        "/me",
        "/me/notifications",
        "/me/notifications/read-all",
        "/me/notifications/{notification_id}/read",
        "/owner/summary",
        "/owner/marinas",
        "/owner/listings",
        "/owner/listings/{listing_id}",
        "/owner/listings/{listing_id}/publish",
        "/owner/listings/{listing_id}/unpublish",
        "/owner/listings/{listing_id}/archive",
        "/owner/listings/{listing_id}/restore",
        "/owner/listings/{listing_id}/manifest",
        "/owner/boats",
        "/owner/boats/{boat_id}",
        "/owner/boats/{boat_id}/archive",
        "/owner/boats/{boat_id}/documents/{document_type}",
        "/owner/captains",
        "/owner/captains/{captain_id}/archive",
        "/owner/captains/{captain_id}/license",
        "/owner/documents",
        "/owner/documents/owner_id",
        "/owner/documents/{document_id}",
        "/owner/documents/{document_id}/file",
        "/admin/summary",
        "/admin/verification-requests",
        "/admin/documents/{document_id}",
        "/admin/documents/{document_id}/file",
        "/admin/documents/{document_id}/review",
        "/admin/owners",
        "/admin/owners/{owner_id}",
        "/admin/owners/{owner_id}/suspend",
        "/admin/owners/{owner_id}/restore",
        "/admin/boats",
        "/admin/boats/{boat_id}/review",
        "/admin/boats/{boat_id}/suspend",
        "/admin/boats/{boat_id}/restore",
        "/admin/listings",
        "/admin/listings/{listing_id}",
        "/admin/listings/{listing_id}/suspend",
        "/admin/listings/{listing_id}/restore",
        "/bookings",
        "/bookings/{booking_id}",
        "/bookings/{booking_id}/cancel",
        "/bookings/{booking_id}/passengers",
        "/bookings/{booking_id}/pay",
        "/bookings/{booking_id}/confirm-completion",
        "/bookings/{booking_id}/dispute",
        "/bookings/{booking_id}/rating",
        "/owner/bookings/{booking_id}/confirm-completion",
        "/owner/bookings/{booking_id}/cancel",
    }


# --- Profile registration and mapping ----------------------------------------------------------


def test_signed_in_user_without_profile_gets_404(client: TestClient) -> None:
    response = client.get("/me", headers=bearer(make_token()))

    assert response.status_code == 404
    assert response.json() == {"detail": "Profile not found"}


def test_customer_registration_maps_firebase_uid_to_profile(client: TestClient, db: psycopg.Connection) -> None:
    response = register(client, CUSTOMER_UID, "customer.test@example.com", full_name="  Sara Test  ", role="customer")

    assert response.status_code == 201
    assert response.json() == {
        "full_name": "Sara Test",
        "email": "customer.test@example.com",
        "role": "customer",
        "email_verified": False,
        "business_name": None,
        "verified_operator": None,
    }
    row = db.execute("SELECT firebase_uid, email, role FROM users WHERE firebase_uid = %s", (CUSTOMER_UID,)).fetchone()
    assert row == (CUSTOMER_UID, "customer.test@example.com", "customer")
    assert client.get("/me", headers=bearer(make_token())).json()["full_name"] == "Sara Test"


def test_profile_response_hides_internal_identifiers(client: TestClient) -> None:
    register_customer(client)

    text = client.get("/me", headers=bearer(make_token())).text

    for private_value in [CUSTOMER_UID, "user_id", "firebase_uid", "owner_id", "password"]:
        assert private_value not in text


def test_email_verified_comes_from_the_token(client: TestClient) -> None:
    register_customer(client)

    verified = client.get("/me", headers=bearer(make_token(email_verified=True)))

    assert verified.json()["email_verified"] is True


def test_boat_owner_registration_creates_unverified_operator(client: TestClient, db: psycopg.Connection) -> None:
    register_owner(client)

    profile = client.get("/me", headers=bearer(make_token(OWNER_UID, "owner.test@example.com"))).json()

    assert profile["role"] == "boat_owner"
    assert profile["business_name"] == "Test Boats"
    assert profile["verified_operator"] is False
    owners = db.execute(
        "SELECT o.business_name FROM boat_owners o JOIN users u USING (user_id) WHERE u.firebase_uid = %s",
        (OWNER_UID,),
    ).fetchall()
    assert owners == [("Test Boats",)]


def test_published_listings_alone_do_not_verify_an_owner(client: TestClient, db: psycopg.Connection) -> None:
    load_seed(db, DEMO_SEED_FILE)
    load_seed(db, SHOWCASE_SEED_FILE)
    token = make_token("showcase-owner-001", "showcase.owner.one@example.com")

    profile = client.get("/me", headers=bearer(token)).json()
    summary = client.get("/owner/summary", headers=bearer(token)).json()

    assert profile["role"] == "boat_owner"
    assert profile["verified_operator"] is False
    assert (summary["verification_status"], summary["listing_counts"]["published"]) == ("unverified", 4)


def test_an_approved_identity_document_verifies_the_owner(client: TestClient, db: psycopg.Connection) -> None:
    register_owner(client)
    owner_id = db.execute("SELECT owner_id FROM boat_owners").fetchone()[0]
    headers = bearer(make_token(OWNER_UID, "owner.test@example.com"))
    approved_document(db, owner_id, "owner_id")

    assert client.get("/me", headers=headers).json()["verified_operator"] is True
    assert client.get("/owner/summary", headers=headers).json()["verification_status"] == "verified"
    db.execute("UPDATE documents SET expiry_date = current_date - 1")
    assert client.get("/owner/summary", headers=headers).json()["verification_status"] == "expired"


@pytest.mark.parametrize(
    "body",
    [
        pytest.param({"full_name": "Test", "role": "administrator"}, id="admin-role"),
        pytest.param({"full_name": "Test", "role": "Administrator"}, id="admin-role-case"),
        pytest.param({"full_name": "Test", "role": "customer", "is_admin": True}, id="extra-admin-flag"),
        pytest.param({"full_name": "Test", "role": "customer", "firebase_uid": OWNER_UID}, id="client-uid"),
        pytest.param({"full_name": "Test", "role": "customer", "email": "other@example.com"}, id="client-email"),
        pytest.param({"full_name": "Test", "role": "boat_owner"}, id="owner-without-business"),
        pytest.param({"full_name": "Test", "role": "customer", "business_name": "Boats"}, id="customer-with-business"),
        pytest.param({"full_name": "   ", "role": "customer"}, id="blank-name"),
        pytest.param({"full_name": "A", "role": "customer"}, id="name-too-short"),
        pytest.param({"full_name": "A" * 151, "role": "customer"}, id="name-too-long"),
        pytest.param({"full_name": "12345", "role": "customer"}, id="name-without-letters"),
        pytest.param({"full_name": "!!!", "role": "customer"}, id="name-of-symbols"),
        pytest.param({"full_name": "Sara2", "role": "customer"}, id="name-with-digit"),
        pytest.param({"full_name": "sara@example.com", "role": "customer"}, id="name-is-an-email"),
        pytest.param({"full_name": "Sara\x00Test", "role": "customer"}, id="name-with-control-character"),
        pytest.param({"full_name": 12345, "role": "customer"}, id="name-not-a-string"),
        pytest.param({"full_name": "Test", "role": "boat_owner", "business_name": " "}, id="blank-business"),
        pytest.param({"full_name": "Test", "role": "boat_owner", "business_name": "2026"}, id="business-no-letters"),
        pytest.param({"full_name": "Test", "role": "boat_owner", "business_name": "Boats@Sea"}, id="business-symbols"),
        pytest.param({"role": "customer"}, id="missing-name"),
        pytest.param({"full_name": "Test"}, id="missing-role"),
    ],
)
def test_invalid_registration_is_rejected_and_nothing_is_stored(
    client: TestClient, db: psycopg.Connection, body: dict[str, Any]
) -> None:
    response = client.post("/me", headers=bearer(make_token()), json=body)

    assert response.status_code == 422
    assert db.execute("SELECT count(*) FROM users").fetchone()[0] == 0


def test_validation_error_names_the_field_without_echoing_identity(client: TestClient) -> None:
    response = client.post("/me", headers=bearer(make_token()), json={"full_name": "12345", "role": "customer"})

    assert response.status_code == 422
    assert response.json()["errors"] == [{"field": "body.full_name", "message": "Value error, must contain letters"}]
    assert CUSTOMER_UID not in response.text


@pytest.mark.parametrize(
    ("typed", "stored"),
    [
        pytest.param("  سارة   محمد ", "سارة محمد", id="arabic-with-extra-spaces"),
        pytest.param("مُحَمَّد بن عبدالله", "مُحَمَّد بن عبدالله", id="arabic-with-diacritics"),
        pytest.param("Mary-Jane O'Brien Jr.", "Mary-Jane O'Brien Jr.", id="english-with-punctuation"),
        pytest.param("José Müller", "José Müller", id="accented-letters"),
        pytest.param("Al", "Al", id="shortest-name"),
        pytest.param("a" * 150, "a" * 150, id="longest-name"),
    ],
)
def test_valid_names_are_stored_normalized(client: TestClient, db: psycopg.Connection, typed: str, stored: str) -> None:
    response = register(client, CUSTOMER_UID, "customer.test@example.com", full_name=typed, role="customer")

    assert response.status_code == 201
    assert response.json()["full_name"] == stored
    assert db.execute("SELECT full_name FROM users").fetchall() == [(stored,)]
    assert client.get("/me", headers=bearer(make_token())).json()["full_name"] == stored


def test_business_name_may_contain_digits_and_is_normalized(client: TestClient, db: psycopg.Connection) -> None:
    response = register(
        client, OWNER_UID, "owner.test@example.com",
        full_name="Test Owner", role="boat_owner", business_name="  7 Seas  &  Reef (Jeddah) ",
    )

    assert response.status_code == 201
    assert response.json()["business_name"] == "7 Seas & Reef (Jeddah)"
    assert db.execute("SELECT business_name FROM boat_owners").fetchall() == [("7 Seas & Reef (Jeddah)",)]


def test_retrying_after_a_saved_registration_returns_409_and_keeps_the_profile(
    client: TestClient, db: psycopg.Connection
) -> None:
    # The app retries when it did not receive the first answer; the stored profile must not change.
    register_customer(client)

    retry = register(client, CUSTOMER_UID, "customer.test@example.com", full_name="Test Customer", role="customer")

    assert retry.status_code == 409
    assert db.execute("SELECT full_name, role FROM users").fetchall() == [("Test Customer", "customer")]
    assert client.get("/me", headers=bearer(make_token())).json()["full_name"] == "Test Customer"


def test_second_registration_for_same_account_returns_409(client: TestClient, db: psycopg.Connection) -> None:
    register_customer(client)

    response = register(client, CUSTOMER_UID, "customer.test@example.com", full_name="Again", role="boat_owner",
                        business_name="Sneaky Boats")

    assert response.status_code == 409
    assert db.execute("SELECT role FROM users").fetchall() == [("customer",)]
    assert db.execute("SELECT count(*) FROM boat_owners").fetchone()[0] == 0


def test_email_linked_to_another_profile_returns_409(client: TestClient) -> None:
    register_customer(client, email="shared@example.com")

    response = register(client, "anotherUid0002", "SHARED@example.com", full_name="Other", role="customer")

    assert response.status_code == 409


def test_token_without_email_cannot_register(client: TestClient, db: psycopg.Connection) -> None:
    response = client.post("/me", headers=bearer(make_token(email=None)), json={"full_name": "Test", "role": "customer"})

    assert response.status_code == 400
    assert db.execute("SELECT count(*) FROM users").fetchone()[0] == 0


# --- Role-based authorization -----------------------------------------------------------------


def test_customer_cannot_use_owner_or_admin_endpoints(client: TestClient) -> None:
    register_customer(client)
    headers = bearer(make_token())

    assert client.get("/owner/summary", headers=headers).status_code == 403
    response = client.get("/admin/summary", headers=headers)
    assert response.status_code == 403
    assert response.json() == {"detail": "You do not have permission for this action"}


def test_admin_claims_inside_the_token_are_ignored(client: TestClient) -> None:
    register_customer(client)
    token = make_token(role="administrator", admin=True)

    assert client.get("/admin/summary", headers=bearer(token)).status_code == 403
    assert client.get("/me", headers=bearer(token)).json()["role"] == "customer"


def test_user_without_profile_cannot_use_role_endpoints(client: TestClient) -> None:
    headers = bearer(make_token())

    assert client.get("/owner/summary", headers=headers).status_code == 403
    assert client.get("/admin/summary", headers=headers).status_code == 403


def test_boat_owner_sees_only_own_listing_counts(client: TestClient, db: psycopg.Connection) -> None:
    load_seed(db, DEMO_SEED_FILE)
    register_owner(client)
    owner_id = db.execute(
        "SELECT o.owner_id FROM boat_owners o JOIN users u USING (user_id) WHERE u.firebase_uid = %s", (OWNER_UID,)
    ).fetchone()[0]
    db.execute(
        """
        INSERT INTO trip_listings (owner_id, title, trip_type, price, capacity, marina_location, status)
        VALUES (%s, 'Draft trip', 'fishing', 100, 4, 'Test marina', 'draft'),
               (%s, 'Published trip', 'diving', 200, 6, 'Test marina', 'published')
        """,
        (owner_id, owner_id),
    )
    headers = bearer(make_token(OWNER_UID, "owner.test@example.com"))

    summary = client.get("/owner/summary", headers=headers).json()

    assert summary == {
        "business_name": "Test Boats",
        "verified_operator": False,
        "verification_status": "unverified",
        "listing_counts": {"draft": 1, "published": 1, "archived": 0, "suspended": 0},
    }
    assert client.get("/admin/summary", headers=headers).status_code == 403


def test_granted_administrator_can_use_admin_endpoint_only(client: TestClient, db: psycopg.Connection) -> None:
    load_seed(db, DEMO_SEED_FILE)
    register_customer(client)
    headers = bearer(make_token())
    assert client.get("/admin/summary", headers=headers).status_code == 403

    grant_admin(db, "  Customer.Test@example.com ")

    summary = client.get("/admin/summary", headers=headers)
    assert summary.status_code == 200
    assert summary.json()["users_by_role"] == {"customer": 3, "boat_owner": 2, "administrator": 2}
    assert {key: value for key, value in summary.json().items() if key != "users_by_role"} == {
        "verification_requests": 1,
        "verified_owners": 0,
        "suspended_owners": 0,
        "registered_boats": 1,
        "boats_awaiting_approval": 1,
        "published_listings": 2,
        "suspended_listings": 0,
    }
    assert client.get("/me", headers=headers).json()["role"] == "administrator"
    assert client.get("/owner/summary", headers=headers).status_code == 403


@pytest.mark.parametrize(
    ("email", "message"),
    [
        ("nobody@example.com", "must sign up"),
        ("owner.test@example.com", "cannot become administrators"),
        ("admin.demo@example.com", "already an administrator"),
    ],
)
def test_grant_admin_refuses_unsafe_changes(
    client: TestClient, db: psycopg.Connection, email: str, message: str
) -> None:
    load_seed(db, DEMO_SEED_FILE)
    register_owner(client)
    before = db.execute("SELECT user_id, role FROM users ORDER BY user_id").fetchall()

    with pytest.raises(GrantAdminError, match=message):
        grant_admin(db, email)

    assert db.execute("SELECT user_id, role FROM users ORDER BY user_id").fetchall() == before
