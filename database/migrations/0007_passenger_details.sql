-- Passenger details (Issue #9).
-- The `passenger_info` table already exists (migration 0001, from the CPIT498 ERD). This migration only adjusts it
-- for the passenger API; existing rows keep every value.
--
-- 1. `date_of_birth` becomes optional. The app does not ask for it: the prototype collects only what the passenger
--    list needs (a name and a fictional ID), so no birth dates are stored for new passengers.
-- 2. `updated_at` records the last edit of each passenger.
-- 3. `bookings.passengers_version` lets the API refuse a save based on an outdated copy of the list (two devices
--    editing the same booking), instead of silently overwriting the other change.
-- 4. The duplicate-ID rule is checked at commit, so one save can swap the IDs of two passengers.
-- 5. Passenger rows can no longer be moved to another booking, and none can be added to a cancelled booking.
--
-- None of this touches seats, prices or the capacity trigger: passenger details never change a booking's inventory.

ALTER TABLE passenger_info
    ALTER COLUMN date_of_birth DROP NOT NULL,
    ADD COLUMN updated_at timestamptz;

UPDATE passenger_info SET updated_at = submitted_at;

ALTER TABLE passenger_info
    ALTER COLUMN updated_at SET NOT NULL,
    ALTER COLUMN updated_at SET DEFAULT now(),
    ADD CONSTRAINT passenger_info_updated_after_submitted CHECK (updated_at >= submitted_at),
    DROP CONSTRAINT passenger_info_booking_national_id_key,
    ADD CONSTRAINT passenger_info_booking_national_id_key UNIQUE (booking_id, national_id)
        DEFERRABLE INITIALLY DEFERRED;

COMMENT ON COLUMN passenger_info.national_id IS
    'Passenger ID number. The prototype API accepts only fictional IDs starting with DEMO; never store real IDs.';
COMMENT ON COLUMN passenger_info.date_of_birth IS 'Not collected by the app (NULL for new rows). Kept from the ERD.';

ALTER TABLE bookings
    ADD COLUMN passengers_version integer NOT NULL DEFAULT 0
        CONSTRAINT bookings_passengers_version_non_negative CHECK (passengers_version >= 0);

COMMENT ON COLUMN bookings.passengers_version IS
    'Increases on every save of the passenger list; a save sent with an older value is refused.';

-- Same limit as before (never more passengers than booked seats, checked under a lock on the booking row so two
-- concurrent saves cannot both add the last passenger), plus the two new rules.
CREATE OR REPLACE FUNCTION enforce_passenger_limit() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    booked_seats integer;
    booking_status text;
    submitted_passengers integer;
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.booking_id <> OLD.booking_id THEN
        RAISE EXCEPTION 'Passenger details cannot be moved to another booking'
            USING ERRCODE = 'check_violation';
    END IF;

    SELECT seat_count, status
    INTO booked_seats, booking_status
    FROM bookings
    WHERE booking_id = NEW.booking_id
    FOR NO KEY UPDATE;

    IF NOT FOUND THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'INSERT' AND booking_status = 'cancelled' THEN
        RAISE EXCEPTION 'Booking % is cancelled', NEW.booking_id
            USING ERRCODE = 'check_violation';
    END IF;

    SELECT count(*)
    INTO submitted_passengers
    FROM passenger_info
    WHERE booking_id = NEW.booking_id
      AND passenger_id <> NEW.passenger_id;

    IF submitted_passengers >= booked_seats THEN
        RAISE EXCEPTION 'Booking % already has passenger details for all % seats', NEW.booking_id, booked_seats
            USING ERRCODE = 'check_violation';
    END IF;

    RETURN NEW;
END;
$$;
