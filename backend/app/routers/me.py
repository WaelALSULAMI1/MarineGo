import psycopg
from fastapi import APIRouter, HTTPException, status

from app import users
from app.auth import AUTH_ERROR_RESPONSES, Connection, Identity
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.users import Profile, ProfileCreate

router = APIRouter(
    prefix="/me",
    tags=["account"],
    responses={**AUTH_ERROR_RESPONSES, **VALIDATION_ERROR_RESPONSES},
)


@router.get(
    "",
    responses={status.HTTP_404_NOT_FOUND: {"model": ErrorResponse, "description": "Profile not created yet"}},
)
def read_profile(identity: Identity, connection: Connection) -> Profile:
    account = users.find_account(connection, identity.uid)
    if account is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Profile not found")
    return users.to_profile(account, identity.email_verified)


@router.post(
    "",
    status_code=status.HTTP_201_CREATED,
    responses={
        status.HTTP_400_BAD_REQUEST: {"model": ErrorResponse, "description": "Firebase account has no usable email"},
        status.HTTP_409_CONFLICT: {"model": ErrorResponse, "description": "Profile already exists"},
    },
)
def create_profile(body: ProfileCreate, identity: Identity, connection: Connection) -> Profile:
    if identity.email is None:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "The account has no usable email address")
    if users.find_account(connection, identity.uid) is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, "A profile already exists for this account or email")
    try:
        account = users.create_account(connection, identity.uid, identity.email, body)
    except psycopg.errors.UniqueViolation as error:
        # Same account submitted twice at once, or the email is linked to another profile.
        raise HTTPException(status.HTTP_409_CONFLICT, "A profile already exists for this account or email") from error
    except psycopg.errors.CheckViolation as error:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "The account has no usable email address") from error
    return users.to_profile(account, identity.email_verified)
