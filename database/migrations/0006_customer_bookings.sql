-- Customer bookings (Issue #8).
-- Adds what the booking API needs on top of the Issue #2 bookings table: the price agreed when the booking was
-- made, a client-generated request ID so a retried request never books twice, and when a booking was cancelled.
-- Existing rows (the demo bookings) keep NULL in every new column; no existing data is changed.

ALTER TABLE bookings
    ADD COLUMN unit_price numeric(10, 2)
        CONSTRAINT bookings_unit_price_non_negative CHECK (unit_price >= 0),
    ADD COLUMN total_price numeric(10, 2)
        CONSTRAINT bookings_total_price_non_negative CHECK (total_price >= 0),
    ADD COLUMN request_id uuid,
    ADD COLUMN cancelled_at timestamptz,
    ADD CONSTRAINT bookings_price_complete CHECK ((unit_price IS NULL) = (total_price IS NULL)),
    ADD CONSTRAINT bookings_cancelled_at_only_when_cancelled CHECK (cancelled_at IS NULL OR status = 'cancelled'),
    -- One booking per request ID and customer; NULL IDs (older rows) never collide.
    ADD CONSTRAINT bookings_user_request_key UNIQUE (user_id, request_id);

COMMENT ON COLUMN bookings.unit_price IS
    'Listing price when the booking was made: per seat for shared bookings, for the whole boat for full charters.';
COMMENT ON COLUMN bookings.total_price IS
    'Amount calculated by the server when the booking was made. Not a payment: no money is taken (see Issue #11).';
COMMENT ON COLUMN bookings.request_id IS
    'Client-generated ID of the booking request. Sending the same request again returns the existing booking.';
COMMENT ON COLUMN bookings.cancelled_at IS 'When the customer cancelled the booking. NULL for older cancelled rows.';

CREATE INDEX bookings_user_departure_idx ON bookings (user_id, departure_at DESC);

-- Same rules as before, plus: a new booking must use the listing's booking type when the listing has one.
-- Listings without a booking type (created before Issue #6) are not offered by the booking API.
CREATE OR REPLACE FUNCTION enforce_booking_capacity() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    listing_capacity integer;
    listing_status text;
    listing_booking_type text;
    reserved_seats integer;
    has_full_charter boolean;
BEGIN
    IF NEW.status = 'cancelled' THEN
        RETURN NEW;
    END IF;

    -- Locking the listing row serialises concurrent bookings for the same listing, so two transactions
    -- cannot both pass the capacity check and oversell a departure.
    SELECT capacity, status, booking_type
    INTO listing_capacity, listing_status, listing_booking_type
    FROM trip_listings
    WHERE listing_id = NEW.listing_id
    FOR NO KEY UPDATE;

    IF NOT FOUND THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'INSERT' AND listing_status <> 'approved' THEN
        RAISE EXCEPTION 'Listing % is not approved for booking', NEW.listing_id
            USING ERRCODE = 'check_violation';
    END IF;

    IF TG_OP = 'INSERT' AND listing_booking_type IS NOT NULL AND NEW.booking_type <> listing_booking_type THEN
        RAISE EXCEPTION 'Listing % is booked as %, not %', NEW.listing_id, listing_booking_type, NEW.booking_type
            USING ERRCODE = 'check_violation';
    END IF;

    SELECT coalesce(sum(seat_count), 0), coalesce(bool_or(booking_type = 'full_charter'), false)
    INTO reserved_seats, has_full_charter
    FROM bookings
    WHERE listing_id = NEW.listing_id
      AND departure_at = NEW.departure_at
      AND status <> 'cancelled'
      AND booking_id <> NEW.booking_id;

    IF has_full_charter OR (NEW.booking_type = 'full_charter' AND reserved_seats > 0) THEN
        RAISE EXCEPTION 'Departure % of listing % is not available for this booking type',
            NEW.departure_at, NEW.listing_id
            USING ERRCODE = 'check_violation';
    END IF;

    IF reserved_seats + NEW.seat_count > listing_capacity THEN
        RAISE EXCEPTION 'Booking exceeds capacity: % of % seats remaining',
            listing_capacity - reserved_seats, listing_capacity
            USING ERRCODE = 'check_violation';
    END IF;

    RETURN NEW;
END;
$$;
