"""In-app notifications (Issue #13): what the signed-in user is told about their bookings.

`notify_booking` is the only way a notification is created. app.bookings calls it after a booking change has
committed, and it never raises: if the notification cannot be stored, the failure is logged and the booking change
stands. Each booking event is stored once per person (unique index of migration 0013), so a repeated request
never duplicates a notification. Users read and mark only their own notifications.
"""

import logging
from datetime import datetime
from typing import Literal

import psycopg
from psycopg.rows import class_row
from pydantic import BaseModel

logger = logging.getLogger(__name__)

BookingEvent = Literal["new_booking", "booking_confirmation", "booking_cancelled", "rating_request"]
MESSAGES: dict[BookingEvent, str] = {
    "new_booking": "New booking #{id} for {title} on {day}.",
    "booking_confirmation": "Your booking #{id} for {title} on {day} is confirmed.",
    "booking_cancelled": "Booking #{id} for {title} on {day} was cancelled.",
    "rating_request": "How was your trip {title} on {day}? Rate booking #{id}.",
}
LIST_LIMIT = 50


class NotificationNotFound(Exception):
    """404: no notification with this ID belongs to the user."""


class Notification(BaseModel):
    id: int
    type: str
    message: str
    booking_id: int | None
    sent_at: datetime
    read: bool


class NotificationList(BaseModel):
    unread_count: int
    notifications: list[Notification]


def notify_booking(
    connection: psycopg.Connection, booking_id: int, event: BookingEvent, *, to_owner: bool = False, detail: str = ""
) -> None:
    """Tells the booking's customer, or with `to_owner` its boat owner, about `event`. Never raises."""
    try:
        row = connection.execute(
            """
            SELECT CASE WHEN %s THEN o.user_id ELSE b.user_id END, l.title,
                   to_char(b.departure_at AT TIME ZONE 'Asia/Riyadh', 'YYYY-MM-DD')
            FROM bookings b
            JOIN trip_listings l ON l.listing_id = b.listing_id
            JOIN boat_owners o ON o.owner_id = l.owner_id
            WHERE b.booking_id = %s
            """,
            (to_owner, booking_id),
        ).fetchone()
        if row is None:
            return
        user_id, title, day = row
        message = MESSAGES[event].format(id=booking_id, title=title, day=day) + detail
        connection.execute(
            """
            INSERT INTO notifications (user_id, notification_type, booking_id, message) VALUES (%s, %s, %s, %s)
            ON CONFLICT (booking_id, user_id, notification_type) WHERE booking_id IS NOT NULL DO NOTHING
            """,
            (user_id, event, booking_id, message),
        )
    except psycopg.Error:
        logger.exception("Could not store the %s notification of booking %s", event, booking_id)


def list_notifications(connection: psycopg.Connection, user_id: int) -> NotificationList:
    """The user's latest notifications, newest first, and how many of all of them are unread."""
    unread = connection.execute(
        "SELECT count(*) FROM notifications WHERE user_id = %s AND read_at IS NULL", (user_id,)
    ).fetchone()[0]  # type: ignore[index]
    with connection.cursor(row_factory=class_row(Notification)) as cursor:
        latest = cursor.execute(
            """
            SELECT notification_id AS id, notification_type AS type, message, booking_id, sent_at,
                   read_at IS NOT NULL AS read
            FROM notifications WHERE user_id = %s
            ORDER BY sent_at DESC, notification_id DESC LIMIT %s
            """,
            (user_id, LIST_LIMIT),
        ).fetchall()
    return NotificationList(unread_count=unread, notifications=latest)


def mark_read(connection: psycopg.Connection, user_id: int, notification_id: int) -> NotificationList:
    """Marking an already read notification again keeps its first read time."""
    updated = connection.execute(
        "UPDATE notifications SET read_at = coalesce(read_at, now()) WHERE notification_id = %s AND user_id = %s",
        (notification_id, user_id),
    )
    if updated.rowcount == 0:
        raise NotificationNotFound
    return list_notifications(connection, user_id)


def mark_all_read(connection: psycopg.Connection, user_id: int) -> NotificationList:
    connection.execute("UPDATE notifications SET read_at = now() WHERE user_id = %s AND read_at IS NULL", (user_id,))
    return list_notifications(connection, user_id)
