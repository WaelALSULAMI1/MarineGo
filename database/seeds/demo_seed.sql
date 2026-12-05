-- Fictional demonstration data. All names, emails (example.com) and passenger IDs (DEMO prefix) are invented.
-- Idempotent: does nothing if the demo administrator already exists.
DO $$
DECLARE
    admin_user_id bigint;
    admin_id_value bigint;
    owner_one_id bigint;
    owner_two_id bigint;
    customer_one_id bigint;
    customer_two_id bigint;
    customer_three_id bigint;
    owner_one_user_id bigint;
    owner_two_user_id bigint;
    sunset_cruise_id bigint;
    fishing_trip_id bigint;
    diving_trip_id bigint;
    demo_boat_id bigint;
    shared_confirmed_id bigint;
    shared_pending_id bigint;
    charter_completed_id bigint;
    shared_cancelled_id bigint;
BEGIN
    IF EXISTS (SELECT 1 FROM users WHERE firebase_uid = 'demo-admin-001') THEN
        RETURN;
    END IF;

    INSERT INTO users (firebase_uid, full_name, email, role)
    VALUES ('demo-admin-001', 'Demo Administrator', 'admin.demo@example.com', 'administrator')
    RETURNING user_id INTO admin_user_id;

    INSERT INTO administrators (user_id)
    VALUES (admin_user_id)
    RETURNING admin_id INTO admin_id_value;

    INSERT INTO users (firebase_uid, full_name, email, role)
    VALUES ('demo-owner-001', 'Saeed Demo', 'owner.one.demo@example.com', 'boat_owner')
    RETURNING user_id INTO owner_one_user_id;

    INSERT INTO users (firebase_uid, full_name, email, role)
    VALUES ('demo-owner-002', 'Huda Demo', 'owner.two.demo@example.com', 'boat_owner')
    RETURNING user_id INTO owner_two_user_id;

    INSERT INTO boat_owners (user_id, business_name)
    VALUES (owner_one_user_id, 'Red Sea Demo Cruises')
    RETURNING owner_id INTO owner_one_id;

    INSERT INTO boat_owners (user_id, business_name)
    VALUES (owner_two_user_id, 'Coral Demo Diving')
    RETURNING owner_id INTO owner_two_id;

    INSERT INTO users (firebase_uid, full_name, email, role)
    VALUES ('demo-customer-001', 'Ali Demo', 'customer.one.demo@example.com', 'customer')
    RETURNING user_id INTO customer_one_id;

    INSERT INTO users (firebase_uid, full_name, email, role)
    VALUES ('demo-customer-002', 'Noura Demo', 'customer.two.demo@example.com', 'customer')
    RETURNING user_id INTO customer_two_id;

    INSERT INTO users (firebase_uid, full_name, email, role)
    VALUES ('demo-customer-003', 'Fahad Demo', 'customer.three.demo@example.com', 'customer')
    RETURNING user_id INTO customer_three_id;

    INSERT INTO trip_listings (owner_id, title, trip_type, price, capacity, marina_id, status)
    SELECT owner_one_id, 'Sunset Leisure Cruise', 'leisure_cruise', 150.00, 12, marina_id, 'published'
    FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/eVGhHm43v7ui621EA'
    RETURNING listing_id INTO sunset_cruise_id;

    INSERT INTO trip_listings (owner_id, title, trip_type, price, capacity, marina_id, status)
    SELECT owner_one_id, 'Deep Sea Fishing Morning', 'fishing', 900.00, 6, marina_id, 'published'
    FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/RpzYXemDptRBxDXD9'
    RETURNING listing_id INTO fishing_trip_id;

    INSERT INTO trip_listings (owner_id, title, trip_type, price, capacity, marina_id, status)
    SELECT owner_two_id, 'Coral Reef Diving Trip', 'diving', 350.00, 8, marina_id, 'draft'
    FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/s1VHHcHcKKXpShqH8'
    RETURNING listing_id INTO diving_trip_id;

    -- A registered boat and the owner as captain, both waiting for documents and verification.
    INSERT INTO boats (owner_id, name, registration_number, capacity, details)
    VALUES (owner_one_id, 'Demo Breeze', 'JED-DEMO-001', 12, 'Demo motor yacht with shade and life jackets.')
    RETURNING boat_id INTO demo_boat_id;

    INSERT INTO captains (owner_id, full_name, is_owner)
    VALUES (owner_one_id, 'Saeed Demo', true);

    UPDATE trip_listings SET boat_id = demo_boat_id WHERE listing_id IN (sunset_cruise_id, fishing_trip_id);

    INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count, status)
    VALUES (customer_one_id, sunset_cruise_id, 'shared', TIMESTAMPTZ '2027-01-15 16:00+03', 1, 'confirmed')
    RETURNING booking_id INTO shared_confirmed_id;

    INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count, status)
    VALUES (customer_two_id, sunset_cruise_id, 'shared', TIMESTAMPTZ '2027-01-15 16:00+03', 3, 'pending')
    RETURNING booking_id INTO shared_pending_id;

    INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count, status)
    VALUES (customer_three_id, fishing_trip_id, 'full_charter', TIMESTAMPTZ '2026-10-10 06:00+03', 4, 'completed')
    RETURNING booking_id INTO charter_completed_id;

    INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count, status)
    VALUES (customer_two_id, sunset_cruise_id, 'shared', TIMESTAMPTZ '2027-02-01 16:00+03', 1, 'cancelled')
    RETURNING booking_id INTO shared_cancelled_id;

    INSERT INTO passenger_info (booking_id, submitted_by_user_id, full_name, national_id, date_of_birth)
    VALUES
        (shared_confirmed_id, customer_one_id, 'Ali Demo', 'DEMO000001', DATE '1995-04-12'),
        (shared_pending_id, customer_two_id, 'Noura Demo', 'DEMO000002', DATE '1998-08-23'),
        (charter_completed_id, customer_three_id, 'Fahad Demo', 'DEMO000003', DATE '1990-01-05'),
        (charter_completed_id, customer_three_id, 'Demo Passenger One', 'DEMO000004', DATE '1992-11-17'),
        (charter_completed_id, customer_three_id, 'Demo Passenger Two', 'DEMO000005', DATE '2001-02-28'),
        (charter_completed_id, customer_three_id, 'Demo Passenger Three', 'DEMO000006', DATE '2005-07-09');

    INSERT INTO weather_recommendations
        (booking_id, wind_speed_kmh, wave_height_m, visibility_m, safety_level, recommended_time)
    VALUES
        (shared_confirmed_id, 12.5, 0.60, 10000, 'safe', 'afternoon'),
        (charter_completed_id, 18.0, 0.90, 8000, 'caution', 'morning');

    -- A payment is released only after its trip ended and both the owner and the customer confirmed it
    -- (migration 0012). The completed charter left on 2026-10-10 at 06:00 and returned at 10:00.
    INSERT INTO payment_protections
        (booking_id, amount, payment_status, release_status, trip_ends_at, owner_confirmed_at, customer_confirmed_at)
    VALUES
        (shared_confirmed_id, 150.00, 'held', 'not_released', NULL, NULL, NULL),
        (shared_pending_id, 450.00, 'pending', 'not_released', NULL, NULL, NULL),
        (charter_completed_id, 900.00, 'held', 'released', TIMESTAMPTZ '2026-10-10 10:00+03',
         TIMESTAMPTZ '2026-10-10 11:00+03', TIMESTAMPTZ '2026-10-10 12:00+03'),
        (shared_cancelled_id, 150.00, 'refunded', 'not_released', NULL, NULL, NULL);

    INSERT INTO rating_reviews (booking_id, user_id, rating, comment)
    VALUES (charter_completed_id, customer_three_id, 5, 'Well organised trip with a clear safety briefing.');

    INSERT INTO notifications (user_id, notification_type, message)
    VALUES
        (customer_one_id, 'booking_confirmation', 'Your Sunset Leisure Cruise booking is confirmed.'),
        (owner_one_user_id, 'new_booking', 'New booking request for Sunset Leisure Cruise.'),
        (customer_three_id, 'rating_request', 'How was your Deep Sea Fishing Morning trip? Leave a review.'),
        (owner_two_user_id, 'listing_status', 'Upload your identity document so you can publish Coral Reef Diving Trip.');
END;
$$;
