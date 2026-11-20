"""End-to-end check against the Firebase Auth Emulator (no real Firebase project).

Runs only when FIREBASE_AUTH_EMULATOR_HOST is set, for example:

    firebase emulators:start --only auth --project demo-marinego     (from the repository root)
    $env:FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:9099"; pytest tests/test_auth_emulator.py

The emulator issues unsigned tokens, and the Admin SDK skips signature and expiry checks for them.
Those checks are covered by test_auth.py.
"""

import os
from collections.abc import Iterator

import httpx
import psycopg
import pytest
from fastapi.testclient import TestClient

from app.config import Settings, get_settings
from app.database import get_connection
from app.main import create_app

EMULATOR_HOST = os.environ.get("FIREBASE_AUTH_EMULATOR_HOST", "")
PROJECT_ID = "demo-marinego"
ACCOUNTS_URL = f"http://{EMULATOR_HOST}/identitytoolkit.googleapis.com/v1/accounts"

pytestmark = pytest.mark.skipif(not EMULATOR_HOST, reason="FIREBASE_AUTH_EMULATOR_HOST is not set")


@pytest.fixture
def client(db: psycopg.Connection, monkeypatch: pytest.MonkeyPatch) -> Iterator[TestClient]:
    monkeypatch.setenv("FIREBASE_AUTH_EMULATOR_HOST", EMULATOR_HOST)
    settings = Settings(
        _env_file=None,
        database_url="postgresql://test-only@localhost/unused",
        app_env="development",
        firebase_project_id=PROJECT_ID,
        firebase_auth_emulator_host=EMULATOR_HOST,
    )
    application = create_app()
    application.dependency_overrides[get_settings] = lambda: settings
    application.dependency_overrides[get_connection] = lambda: db
    with TestClient(application) as test_client:
        yield test_client
    httpx.delete(f"http://{EMULATOR_HOST}/emulator/v1/projects/{PROJECT_ID}/accounts")


def emulator_call(action: str, **body: object) -> httpx.Response:
    # The emulator accepts any API key; it is not a credential.
    return httpx.post(f"{ACCOUNTS_URL}:{action}", params={"key": "emulator"}, json=body)


def test_emulator_account_can_register_and_is_limited_to_its_role(client: TestClient) -> None:
    signup = emulator_call("signUp", email="emulator.user@example.com", password="Harbour2026", returnSecureToken=True)
    assert signup.status_code == 200
    headers = {"Authorization": f"Bearer {signup.json()['idToken']}"}

    assert client.get("/me", headers=headers).status_code == 404
    created = client.post("/me", headers=headers, json={"full_name": "Emulator User", "role": "customer"})
    assert created.status_code == 201
    assert created.json()["email"] == "emulator.user@example.com"

    signin = emulator_call("signInWithPassword", email="emulator.user@example.com", password="Harbour2026",
                           returnSecureToken=True)
    headers = {"Authorization": f"Bearer {signin.json()['idToken']}"}
    assert client.get("/me", headers=headers).json()["role"] == "customer"
    assert client.get("/admin/summary", headers=headers).status_code == 403
    assert client.get("/owner/summary", headers=headers).status_code == 403


def test_email_is_reported_verified_only_after_firebase_confirms_it(client: TestClient) -> None:
    signup = emulator_call("signUp", email="verify.me@example.com", password="Harbour2026", returnSecureToken=True)
    tokens = signup.json()
    old_headers = {"Authorization": f"Bearer {tokens['idToken']}"}
    client.post("/me", headers=old_headers, json={"full_name": "Verify Me", "role": "customer"})
    assert client.get("/me", headers=old_headers).json()["email_verified"] is False

    # The user opens the link from the verification email (the emulator keeps the code instead of mailing it).
    assert emulator_call("sendOobCode", requestType="VERIFY_EMAIL", idToken=tokens["idToken"]).status_code == 200
    codes = httpx.get(f"http://{EMULATOR_HOST}/emulator/v1/projects/{PROJECT_ID}/oobCodes").json()["oobCodes"]
    assert emulator_call("update", oobCode=codes[-1]["oobCode"]).status_code == 200

    # The token issued before verification still says unverified; the app must fetch a fresh one.
    assert client.get("/me", headers=old_headers).json()["email_verified"] is False
    refreshed = httpx.post(
        f"http://{EMULATOR_HOST}/securetoken.googleapis.com/v1/token",
        params={"key": "emulator"},
        data={"grant_type": "refresh_token", "refresh_token": tokens["refreshToken"]},
    )
    new_headers = {"Authorization": f"Bearer {refreshed.json()['id_token']}"}
    assert client.get("/me", headers=new_headers).json()["email_verified"] is True
