from typing import Annotated

import psycopg
from fastapi import APIRouter, Depends, HTTPException, Path, status

from app import notifications, users
from app.auth import AUTH_ERROR_RESPONSES, Connection, Identity, get_current_user
from app.bookings import BIGINT_MAX
from app.errors import VALIDATION_ERROR_RESPONSES, ErrorResponse
from app.notifications import NotificationList
from app.users import Profile, ProfileCreate, UserAccount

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


# --- In-app notifications (Issue #13) ---------------------------------------------------------------------------
# Every signed-in user reads and marks only their own notifications; another user's is reported as not found.

Account = Annotated[UserAccount, Depends(get_current_user)]
NotificationId = Annotated[int, Path(gt=0, le=BIGINT_MAX)]


@router.get("/notifications")
def read_notifications(account: Account, connection: Connection) -> NotificationList:
    """The latest notifications, newest first, and the number of unread ones."""
    return notifications.list_notifications(connection, account.user_id)


@router.post("/notifications/read-all")
def mark_all_notifications_read(account: Account, connection: Connection) -> NotificationList:
    return notifications.mark_all_read(connection, account.user_id)


@router.post(
    "/notifications/{notification_id}/read",
    responses={status.HTTP_404_NOT_FOUND: {"model": ErrorResponse, "description": "Notification not found"}},
)
def mark_notification_read(
    notification_id: NotificationId, account: Account, connection: Connection
) -> NotificationList:
    try:
        return notifications.mark_read(connection, account.user_id, notification_id)
    except notifications.NotificationNotFound as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Notification not found") from error
