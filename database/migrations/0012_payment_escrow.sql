-- Issue #11: simulated payment protection (escrow). Prototype only: no money, card, bank or gateway data.
--
-- The payment of a booking moves  pending → held → released,  pending → cancelled  or  held → refunded.
-- A held payment is released only after the boat owner AND the customer both confirm that the trip took place,
-- after its scheduled end, and never while the customer disputes it. Nothing is released automatically.

ALTER TABLE payment_protections
    ADD COLUMN trip_ends_at timestamptz,
    ADD COLUMN owner_confirmed_at timestamptz,
    ADD COLUMN customer_confirmed_at timestamptz,
    ADD COLUMN disputed_at timestamptz,
    ADD COLUMN dispute_reason text
        CONSTRAINT payment_protections_dispute_reason_length CHECK (char_length(btrim(dispute_reason)) BETWEEN 3 AND 500),
    DROP CONSTRAINT payment_protections_payment_status_valid,
    ADD CONSTRAINT payment_protections_payment_status_valid
        CHECK (payment_status IN ('pending', 'held', 'refunded', 'cancelled'));

COMMENT ON COLUMN payment_protections.trip_ends_at IS
    'Scheduled end of the booked trip, fixed when the booking is made, so a later schedule edit cannot bring '
    'completion forward. NULL only for bookings of listings without a schedule (demo seed rows).';

-- Existing rows: a demo payment that was already released counts as confirmed by both sides when it was created.
UPDATE payment_protections
SET owner_confirmed_at = created_at, customer_confirmed_at = created_at
WHERE release_status = 'released';

UPDATE payment_protections p
SET trip_ends_at = ((b.departure_at AT TIME ZONE 'Asia/Riyadh')::date + l.end_time) AT TIME ZONE 'Asia/Riyadh'
FROM bookings b JOIN trip_listings l ON l.listing_id = b.listing_id
WHERE b.booking_id = p.booking_id AND l.end_time IS NOT NULL;

-- Bookings made through the API before this migration have no payment yet: a pending one gets a pending payment,
-- a cancelled one a cancelled payment (nothing was ever held). No other status can exist without a payment.
INSERT INTO payment_protections (booking_id, amount, payment_status, trip_ends_at)
SELECT b.booking_id, b.total_price,
       CASE b.status WHEN 'cancelled' THEN 'cancelled' ELSE 'pending' END,
       CASE WHEN l.end_time IS NOT NULL
            THEN ((b.departure_at AT TIME ZONE 'Asia/Riyadh')::date + l.end_time) AT TIME ZONE 'Asia/Riyadh' END
FROM bookings b JOIN trip_listings l ON l.listing_id = b.listing_id
WHERE b.status IN ('pending', 'cancelled') AND b.total_price IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM payment_protections p WHERE p.booking_id = b.booking_id);

ALTER TABLE payment_protections
    ADD CONSTRAINT payment_protections_release_requires_both_confirmations CHECK (
        release_status = 'not_released'
        OR (owner_confirmed_at IS NOT NULL AND customer_confirmed_at IS NOT NULL AND disputed_at IS NULL)
    ),
    ADD CONSTRAINT payment_protections_confirmations_only_while_held CHECK (
        payment_status = 'held'
        OR (owner_confirmed_at IS NULL AND customer_confirmed_at IS NULL AND disputed_at IS NULL)
    ),
    ADD CONSTRAINT payment_protections_customer_confirms_after_owner CHECK (
        customer_confirmed_at IS NULL OR owner_confirmed_at IS NOT NULL
    ),
    ADD CONSTRAINT payment_protections_confirm_or_dispute CHECK (
        customer_confirmed_at IS NULL OR disputed_at IS NULL
    ),
    ADD CONSTRAINT payment_protections_dispute_has_reason CHECK ((disputed_at IS NULL) = (dispute_reason IS NULL));

-- Transitions the checks above cannot see, because they need the previous row.
CREATE FUNCTION payment_protections_enforce_transitions() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.booking_id <> OLD.booking_id OR NEW.amount <> OLD.amount
        OR NEW.trip_ends_at IS DISTINCT FROM OLD.trip_ends_at THEN
        RAISE EXCEPTION 'The booking, amount and trip end of a payment protection cannot change'
            USING ERRCODE = 'check_violation';
    END IF;
    IF OLD.release_status = 'released' AND (NEW.release_status <> 'released' OR NEW.payment_status <> 'held') THEN
        RAISE EXCEPTION 'A released payment is final' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.payment_status <> OLD.payment_status AND NOT (
        (OLD.payment_status = 'pending' AND NEW.payment_status IN ('held', 'cancelled'))
        OR (OLD.payment_status = 'held' AND NEW.payment_status = 'refunded')
    ) THEN
        RAISE EXCEPTION 'Payment status cannot change from % to %', OLD.payment_status, NEW.payment_status
            USING ERRCODE = 'check_violation';
    END IF;
    IF (OLD.owner_confirmed_at IS NOT NULL AND NEW.owner_confirmed_at IS DISTINCT FROM OLD.owner_confirmed_at)
        OR (OLD.customer_confirmed_at IS NOT NULL
            AND NEW.customer_confirmed_at IS DISTINCT FROM OLD.customer_confirmed_at)
        OR (OLD.disputed_at IS NOT NULL AND (NEW.disputed_at IS DISTINCT FROM OLD.disputed_at
                                             OR NEW.dispute_reason IS DISTINCT FROM OLD.dispute_reason)) THEN
        RAISE EXCEPTION 'A recorded completion confirmation or dispute cannot change'
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER payment_protections_enforce_transitions
    BEFORE UPDATE ON payment_protections
    FOR EACH ROW EXECUTE FUNCTION payment_protections_enforce_transitions();

-- The customer is told when the boat owner cancels their booking.
ALTER TABLE notifications
    DROP CONSTRAINT notifications_notification_type_valid,
    ADD CONSTRAINT notifications_notification_type_valid CHECK (
        notification_type IN (
            'booking_confirmation', 'new_booking', 'weather_alert', 'capacity_update',
            'schedule_change', 'listing_status', 'rating_request', 'booking_cancelled'
        )
    );
