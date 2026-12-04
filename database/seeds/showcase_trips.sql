-- Development-only showcase trips for the browse and trip details screens.
-- Operators, trips, prices and schedules are invented. Departure marinas come from the marina registry
-- (migration 0009, docs/marina-locations.md).
-- Insert-only and repeatable: does nothing if the showcase operators already exist.
-- Showcase listings are published for display but can never be booked (bookings_reject_showcase).
DO $$
DECLARE
    sail_owner_id bigint;
    dive_owner_id bigint;
    owner_user_id bigint;
BEGIN
    IF EXISTS (SELECT 1 FROM users WHERE firebase_uid IN ('showcase-owner-001', 'showcase-owner-002')) THEN
        RETURN;
    END IF;

    INSERT INTO users (firebase_uid, full_name, email, role)
    VALUES ('showcase-owner-001', 'Showcase Operator One', 'showcase.owner.one@example.com', 'boat_owner')
    RETURNING user_id INTO owner_user_id;

    INSERT INTO boat_owners (user_id, business_name, business_name_en)
    VALUES (owner_user_id, 'شراع الأفق', 'Horizon Sail')
    RETURNING owner_id INTO sail_owner_id;

    INSERT INTO users (firebase_uid, full_name, email, role)
    VALUES ('showcase-owner-002', 'Showcase Operator Two', 'showcase.owner.two@example.com', 'boat_owner')
    RETURNING user_id INTO owner_user_id;

    INSERT INTO boat_owners (user_id, business_name, business_name_en)
    VALUES (owner_user_id, 'أعماق المرجان', 'Coral Depths')
    RETURNING owner_id INTO dive_owner_id;

    INSERT INTO trip_listings (
        owner_id, title, description, trip_type, price, capacity,
        marina_id, start_time, end_time,
        cover_image, status, is_showcase
    )
    VALUES
        (
            sail_owner_id,
            'رحلة غروب بالقارب الشراعي',
            'إبحار هادئ على طول الساحل وقت غروب الشمس فوق البحر الأحمر. مناسبة للعائلات ولمن يبحر لأول مرة.',
            'leisure_cruise', 150.00, 12,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8'),
            TIME '17:00', TIME '20:00', 'leisure_sunset_sailboat.jpg', 'published', true
        ),
        (
            sail_owner_id,
            'رحلة يوم على اليخت',
            'يوم هادئ على متن يخت مريح مع وقت للسباحة ومشاهدة المعالم بالقرب من المرسى.',
            'leisure_cruise', 850.00, 7,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/j2wEkC1s78FQTEAR9'),
            TIME '10:00', TIME '14:00', 'leisure_yacht_marina.jpg', 'published', true
        ),
        (
            sail_owner_id,
            'رحلة صيد صباحية في أعماق البحر',
            'انطلاق مبكر إلى البحر المفتوح مع طاقم ذي خبرة. معدات الصيد متوفرة على متن القارب.',
            'fishing', 900.00, 6,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/yZduoYxR5MpdB4r48'),
            TIME '05:00', TIME '10:00', 'fishing_trawler_open_sea.jpg', 'published', true
        ),
        (
            sail_owner_id,
            'رحلة صيد ساحلية',
            'رحلة صيد أقصر بالقرب من الشاطئ، مناسبة للمبتدئين والمجموعات الصغيرة.',
            'fishing', 450.00, 5,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/RpzYXemDptRBxDXD9'),
            TIME '15:00', TIME '19:00', 'fishing_boat_offshore.jpg', 'published', true
        ),
        (
            dive_owner_id,
            'رحلة غوص في الشعاب المرجانية',
            'استكشف الشعاب المرجانية الملوّنة برفقة مرشد. يحتاج الغواصون إلى شهادة غوص سارية.',
            'diving', 350.00, 8,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/s1VHHcHcKKXpShqH8'),
            TIME '08:00', TIME '12:00', 'diving_boats_island.jpg', 'published', true
        ),
        (
            dive_owner_id,
            'رحلة غطس سطحي فوق الشعاب',
            'غطس سطحي في مياه صافية وضحلة فوق الشعاب المرجانية. لا تُشترط شهادة غوص.',
            'diving', 280.00, 10,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/DqnPCpgzVtGydgf47'),
            TIME '09:00', TIME '12:00', 'diving_reef_yacht.jpg', 'published', true
        );

    UPDATE trip_listings SET amenities = CASE cover_image
        WHEN 'leisure_sunset_sailboat.jpg' THEN ARRAY['drinks', 'snacks', 'shaded_seating']
        WHEN 'leisure_yacht_marina.jpg' THEN ARRAY['meals', 'drinks', 'shaded_seating', 'toilet', 'audio_system']
        WHEN 'fishing_trawler_open_sea.jpg' THEN ARRAY['fishing_equipment', 'drinks', 'toilet']
        WHEN 'fishing_boat_offshore.jpg' THEN ARRAY['fishing_equipment', 'snacks']
        WHEN 'diving_boats_island.jpg' THEN ARRAY['snorkeling_equipment', 'drinks', 'toilet']
        ELSE ARRAY['snorkeling_equipment', 'snacks', 'shaded_seating']
    END
    WHERE owner_id IN (sail_owner_id, dive_owner_id);
END;
$$;
