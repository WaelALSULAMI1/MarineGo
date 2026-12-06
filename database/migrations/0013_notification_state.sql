-- Issue #13: in-app notifications. Whether a notification was read, and which booking it is about.

ALTER TABLE notifications
    ADD COLUMN read_at timestamptz,
    ADD COLUMN booking_id bigint REFERENCES bookings (booking_id);

COMMENT ON COLUMN notifications.read_at IS 'When the user read the notification; NULL while unread.';
COMMENT ON COLUMN notifications.booking_id IS 'The booking the notification is about; NULL for other notifications.';

-- Each booking event is stored once per person, so a repeated request never duplicates a notification. Its first
-- column also indexes the booking_id foreign key.
CREATE UNIQUE INDEX notifications_booking_event_key
    ON notifications (booking_id, user_id, notification_type)
    WHERE booking_id IS NOT NULL;
