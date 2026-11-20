import os
import re
import threading
from collections.abc import Callable
from dataclasses import dataclass
from typing import Annotated, Any

import firebase_admin
import psycopg
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from firebase_admin import auth as firebase_auth
from google.auth.credentials import AnonymousCredentials

from app import users
from app.config import Settings, get_settings
from app.database import get_connection
from app.errors import ErrorResponse
from app.users import Role, UserAccount

FIREBASE_UID_PATTERN = re.compile(r"[A-Za-z0-9_-]{1,128}")

AUTH_ERROR_RESPONSES: dict[int | str, dict[str, Any]] = {
    status.HTTP_401_UNAUTHORIZED: {"model": ErrorResponse, "description": "Missing, invalid or expired token"},
    status.HTTP_503_SERVICE_UNAVAILABLE: {"model": ErrorResponse, "description": "Service unavailable"},
}
ROLE_ERROR_RESPONSES: dict[int | str, dict[str, Any]] = {
    **AUTH_ERROR_RESPONSES,
    status.HTTP_403_FORBIDDEN: {"model": ErrorResponse, "description": "Role not allowed"},
}

bearer_scheme = HTTPBearer(auto_error=False, description="Firebase ID token from the signed-in app user")
_firebase_lock = threading.Lock()


@dataclass(frozen=True)
class FirebaseIdentity:
    uid: str
    email: str | None
    email_verified: bool


def _unauthorized() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Invalid or missing authentication token",
        headers={"WWW-Authenticate": "Bearer"},
    )


def _firebase_app(settings: Settings) -> firebase_admin.App:
    project_id = settings.firebase_project_id
    if not project_id:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "Authentication is not configured")
    if settings.firebase_auth_emulator_host:
        # The Admin SDK reads the emulator address from the process environment.
        os.environ["FIREBASE_AUTH_EMULATOR_HOST"] = settings.firebase_auth_emulator_host
    with _firebase_lock:
        try:
            return firebase_admin.get_app(project_id)
        except ValueError:
            # ID tokens are checked against Google's public certificates, so no service account key is
            # needed. Calls to Firebase Admin APIs (e.g. disabling users) would need real credentials.
            return firebase_admin.initialize_app(
                AnonymousCredentials(), options={"projectId": project_id}, name=project_id
            )


def get_firebase_identity(
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer_scheme)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> FirebaseIdentity:
    if credentials is None:
        raise _unauthorized()
    app = _firebase_app(settings)
    try:
        claims = firebase_auth.verify_id_token(credentials.credentials, app=app)
    except firebase_auth.CertificateFetchError as error:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "Service temporarily unavailable") from error
    except (ValueError, firebase_auth.InvalidIdTokenError) as error:
        raise _unauthorized() from error

    uid = claims.get("uid")
    if not isinstance(uid, str) or not FIREBASE_UID_PATTERN.fullmatch(uid):
        raise _unauthorized()
    email = claims.get("email")
    return FirebaseIdentity(
        uid=uid,
        email=email if isinstance(email, str) else None,
        email_verified=claims.get("email_verified") is True,
    )


Identity = Annotated[FirebaseIdentity, Depends(get_firebase_identity)]
Connection = Annotated[psycopg.Connection, Depends(get_connection)]


def get_current_user(identity: Identity, connection: Connection) -> UserAccount:
    account = users.find_account(connection, identity.uid)
    if account is None:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Complete your MarineGo profile first")
    return account


def require_role(*allowed: Role) -> Callable[[UserAccount], UserAccount]:
    """Dependency that lets only users whose role is stored in PostgreSQL as one of `allowed` through."""

    def check_role(account: Annotated[UserAccount, Depends(get_current_user)]) -> UserAccount:
        if account.role not in allowed:
            raise HTTPException(status.HTTP_403_FORBIDDEN, "You do not have permission for this action")
        return account

    return check_role
