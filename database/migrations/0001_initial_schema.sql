CREATE TABLE users (
    user_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    firebase_uid text NOT NULL UNIQUE
        CONSTRAINT users_firebase_uid_format CHECK (firebase_uid ~ '^[A-Za-z0-9_-]{1,128}$'),
    full_name text NOT NULL
        CONSTRAINT users_full_name_length CHECK (char_length(btrim(full_name)) BETWEEN 1 AND 150),
    email text NOT NULL
        CONSTRAINT users_email_format CHECK (
            char_length(email) <= 254 AND email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'
        ),
    phone_number text
        CONSTRAINT users_phone_number_format CHECK (phone_number ~ '^\+[1-9][0-9]{7,14}$'),
    role text NOT NULL
        CONSTRAINT users_role_valid CHECK (role IN ('customer', 'boat_owner', 'administrator')),
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT users_user_id_role_key UNIQUE (user_id, role)
);

CREATE UNIQUE INDEX users_email_lower_key ON users (lower(email));

CREATE TABLE boat_owners (
    owner_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id bigint NOT NULL UNIQUE,
    role text NOT NULL DEFAULT 'boat_owner'
        CONSTRAINT boat_owners_role_valid CHECK (role = 'boat_owner'),
    business_name text NOT NULL
        CONSTRAINT boat_owners_business_name_length CHECK (char_length(btrim(business_name)) BETWEEN 1 AND 150),
    contact_number text
        CONSTRAINT boat_owners_contact_number_format CHECK (contact_number ~ '^\+[1-9][0-9]{7,14}$'),
    CONSTRAINT boat_owners_user_role_fkey FOREIGN KEY (user_id, role) REFERENCES users (user_id, role)
);

CREATE TABLE administrators (
    admin_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id bigint NOT NULL UNIQUE,
    role text NOT NULL DEFAULT 'administrator'
        CONSTRAINT administrators_role_valid CHECK (role = 'administrator'),
    CONSTRAINT administrators_user_role_fkey FOREIGN KEY (user_id, role) REFERENCES users (user_id, role)
);

CREATE TABLE trip_listings (
    listing_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    owner_id bigint NOT NULL REFERENCES boat_owners (owner_id),
    title text NOT NULL
        CONSTRAINT trip_listings_title_length CHECK (char_length(btrim(title)) BETWEEN 3 AND 120),
    trip_type text NOT NULL
        CONSTRAINT trip_listings_trip_type_valid CHECK (
            trip_type IN ('leisure_cruise', 'fishing', 'diving', 'water_sports', 'sea_transport')
        ),
    price numeric(10, 2) NOT NULL
        CONSTRAINT trip_listings_price_non_negative CHECK (price >= 0),
    capacity integer NOT NULL
        CONSTRAINT trip_listings_capacity_range CHECK (capacity BETWEEN 1 AND 500),
    marina_location text NOT NULL
        CONSTRAINT trip_listings_marina_location_length CHECK (char_length(btrim(marina_location)) BETWEEN 1 AND 150),
    status text NOT NULL DEFAULT 'draft'
        CONSTRAINT trip_listings_status_valid CHECK (
            status IN ('draft', 'pending_review', 'approved', 'rejected', 'archived')
        ),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX trip_listings_owner_id_idx ON trip_listings (owner_id);
CREATE INDEX trip_listings_approved_browse_idx ON trip_listings (trip_type, price) WHERE status = 'approved';

CREATE TABLE bookings (
    booking_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id bigint NOT NULL REFERENCES users (user_id),
    listing_id bigint NOT NULL REFERENCES trip_listings (listing_id),
    booking_type text NOT NULL
        CONSTRAINT bookings_booking_type_valid CHECK (booking_type IN ('shared', 'full_charter')),
    departure_at timestamptz NOT NULL,
    seat_count integer NOT NULL
        CONSTRAINT bookings_seat_count_positive CHECK (seat_count > 0),
    status text NOT NULL DEFAULT 'pending'
        CONSTRAINT bookings_status_valid CHECK (status IN ('pending', 'confirmed', 'cancelled', 'completed')),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX bookings_user_id_idx ON bookings (user_id);
CREATE INDEX bookings_active_departure_idx ON bookings (listing_id, departure_at) WHERE status <> 'cancelled';

CREATE TABLE passenger_info (
    passenger_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id bigint NOT NULL REFERENCES bookings (booking_id) ON DELETE CASCADE,
    submitted_by_user_id bigint NOT NULL REFERENCES users (user_id),
    full_name text NOT NULL
        CONSTRAINT passenger_info_full_name_length CHECK (char_length(btrim(full_name)) BETWEEN 1 AND 150),
    national_id text NOT NULL
        CONSTRAINT passenger_info_national_id_format CHECK (national_id ~ '^[A-Z0-9]{5,20}$'),
    date_of_birth date NOT NULL
        CONSTRAINT passenger_info_date_of_birth_range CHECK (date_of_birth > DATE '1900-01-01'),
    submitted_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT passenger_info_booking_national_id_key UNIQUE (booking_id, national_id)
);

CREATE INDEX passenger_info_submitted_by_user_id_idx ON passenger_info (submitted_by_user_id);

CREATE TABLE documents (
    document_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    listing_id bigint NOT NULL REFERENCES trip_listings (listing_id) ON DELETE CASCADE,
    reviewed_by_admin_id bigint REFERENCES administrators (admin_id),
    document_type text NOT NULL
        CONSTRAINT documents_document_type_valid CHECK (
            document_type IN ('owner_id', 'captain_license', 'boat_license', 'boat_registration')
        ),
    expiry_date date,
    validation_status text NOT NULL DEFAULT 'pending_review'
        CONSTRAINT documents_validation_status_valid CHECK (
            validation_status IN ('format_invalid', 'pending_review', 'approved', 'rejected')
        ),
    uploaded_at timestamptz NOT NULL DEFAULT now(),
    reviewed_at timestamptz,
    CONSTRAINT documents_review_recorded CHECK (
        (validation_status IN ('approved', 'rejected'))
        = (reviewed_by_admin_id IS NOT NULL AND reviewed_at IS NOT NULL)
    )
);

CREATE INDEX documents_listing_id_idx ON documents (listing_id);
CREATE INDEX documents_reviewed_by_admin_id_idx ON documents (reviewed_by_admin_id);
CREATE INDEX documents_review_queue_idx ON documents (uploaded_at) WHERE validation_status = 'pending_review';

CREATE TABLE weather_recommendations (
    recommendation_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id bigint NOT NULL REFERENCES bookings (booking_id) ON DELETE CASCADE,
    wind_speed_kmh numeric(5, 1) NOT NULL
        CONSTRAINT weather_recommendations_wind_speed_non_negative CHECK (wind_speed_kmh >= 0),
    wave_height_m numeric(4, 2) NOT NULL
        CONSTRAINT weather_recommendations_wave_height_non_negative CHECK (wave_height_m >= 0),
    visibility_m integer NOT NULL
        CONSTRAINT weather_recommendations_visibility_non_negative CHECK (visibility_m >= 0),
    safety_level text NOT NULL
        CONSTRAINT weather_recommendations_safety_level_valid CHECK (safety_level IN ('safe', 'caution', 'unsafe')),
    recommended_time text NOT NULL
        CONSTRAINT weather_recommendations_recommended_time_valid CHECK (
            recommended_time IN ('morning', 'afternoon', 'night')
        ),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX weather_recommendations_booking_id_idx ON weather_recommendations (booking_id);

CREATE TABLE payment_protections (
    payment_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id bigint NOT NULL UNIQUE REFERENCES bookings (booking_id),
    amount numeric(10, 2) NOT NULL
        CONSTRAINT payment_protections_amount_non_negative CHECK (amount >= 0),
    payment_status text NOT NULL DEFAULT 'pending'
        CONSTRAINT payment_protections_payment_status_valid CHECK (payment_status IN ('pending', 'held', 'refunded')),
    release_status text NOT NULL DEFAULT 'not_released'
        CONSTRAINT payment_protections_release_status_valid CHECK (release_status IN ('not_released', 'released')),
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT payment_protections_release_requires_held CHECK (
        release_status = 'not_released' OR payment_status = 'held'
    )
);

COMMENT ON TABLE payment_protections IS
    'Prototype only: simulated payment protection states. Stores no card, bank account or payment gateway data.';

CREATE TABLE rating_reviews (
    review_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id bigint NOT NULL REFERENCES bookings (booking_id),
    user_id bigint NOT NULL REFERENCES users (user_id),
    rating smallint NOT NULL
        CONSTRAINT rating_reviews_rating_range CHECK (rating BETWEEN 1 AND 5),
    comment text
        CONSTRAINT rating_reviews_comment_length CHECK (char_length(comment) <= 1000),
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT rating_reviews_booking_user_key UNIQUE (booking_id, user_id)
);

CREATE INDEX rating_reviews_user_id_idx ON rating_reviews (user_id);

CREATE TABLE notifications (
    notification_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id bigint NOT NULL REFERENCES users (user_id) ON DELETE CASCADE,
    notification_type text NOT NULL
        CONSTRAINT notifications_notification_type_valid CHECK (
            notification_type IN (
                'booking_confirmation', 'new_booking', 'weather_alert', 'capacity_update',
                'schedule_change', 'listing_status', 'rating_request'
            )
        ),
    message text NOT NULL
        CONSTRAINT notifications_message_length CHECK (char_length(btrim(message)) BETWEEN 1 AND 500),
    sent_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX notifications_user_id_sent_at_idx ON notifications (user_id, sent_at DESC);

-- Locking the listing row serialises concurrent bookings for the same listing,
-- so two transactions cannot both pass the capacity check and oversell a departure.
CREATE FUNCTION enforce_booking_capacity() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    listing_capacity integer;
    listing_status text;
    reserved_seats integer;
    has_full_charter boolean;
BEGIN
    IF NEW.status = 'cancelled' THEN
        RETURN NEW;
    END IF;

    SELECT capacity, status
    INTO listing_capacity, listing_status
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

CREATE TRIGGER bookings_enforce_capacity
BEFORE INSERT OR UPDATE OF listing_id, departure_at, seat_count, booking_type, status ON bookings
FOR EACH ROW EXECUTE FUNCTION enforce_booking_capacity();

CREATE FUNCTION enforce_passenger_limit() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    booked_seats integer;
    submitted_passengers integer;
BEGIN
    SELECT seat_count
    INTO booked_seats
    FROM bookings
    WHERE booking_id = NEW.booking_id
    FOR NO KEY UPDATE;

    IF NOT FOUND THEN
        RETURN NEW;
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

CREATE TRIGGER passenger_info_enforce_limit
BEFORE INSERT OR UPDATE OF booking_id ON passenger_info
FOR EACH ROW EXECUTE FUNCTION enforce_passenger_limit();

CREATE FUNCTION enforce_verified_review() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM bookings AS b
        WHERE b.booking_id = NEW.booking_id
          AND b.status = 'completed'
          AND (
              b.user_id = NEW.user_id
              OR EXISTS (
                  SELECT 1
                  FROM passenger_info AS p
                  WHERE p.booking_id = b.booking_id
                    AND p.submitted_by_user_id = NEW.user_id
              )
          )
    ) THEN
        RAISE EXCEPTION 'Only participants of a completed booking can review it'
            USING ERRCODE = 'check_violation';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER rating_reviews_enforce_verified
BEFORE INSERT OR UPDATE OF booking_id, user_id ON rating_reviews
FOR EACH ROW EXECUTE FUNCTION enforce_verified_review();
