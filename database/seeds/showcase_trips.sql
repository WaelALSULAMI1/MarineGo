-- Development-only showcase trips for the browse and trip details screens.
-- Operators, trips, prices and schedules are invented. Departure marinas come from the marina registry
-- (migration 0009, docs/marina-locations.md).
-- Insert-only and repeatable: does nothing if the showcase operators already exist.
-- Showcase listings are approved for display but can never be booked (bookings_reject_showcase).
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
        owner_id, title, title_en, description, description_en, trip_type, price, capacity,
        marina_id, start_time, end_time,
        cover_image, status, is_showcase
    )
    VALUES
        (
            sail_owner_id,
            'رحلة غروب بالقارب الشراعي', 'Sunset Sailboat Cruise',
            'إبحار هادئ على طول الساحل وقت غروب الشمس فوق البحر الأحمر. مناسبة للعائلات ولمن يبحر لأول مرة.',
            'A relaxed evening sail along the coast as the sun sets over the Red Sea. Suitable for families and first-time sailors.',
            'leisure_cruise', 150.00, 12,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8'),
            TIME '17:00', TIME '20:00', 'leisure_sunset_sailboat.jpg', 'approved', true
        ),
        (
            sail_owner_id,
            'رحلة يوم على اليخت', 'Yacht Day Trip',
            'يوم هادئ على متن يخت مريح مع وقت للسباحة ومشاهدة المعالم بالقرب من المرسى.',
            'Spend a calm day on a comfortable yacht with time for swimming and sightseeing near the marina.',
            'leisure_cruise', 850.00, 7,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/j2wEkC1s78FQTEAR9'),
            TIME '10:00', TIME '14:00', 'leisure_yacht_marina.jpg', 'approved', true
        ),
        (
            sail_owner_id,
            'رحلة صيد صباحية في أعماق البحر', 'Deep Sea Fishing Morning',
            'انطلاق مبكر إلى البحر المفتوح مع طاقم ذي خبرة. معدات الصيد متوفرة على متن القارب.',
            'An early start to the open sea with an experienced crew. Fishing equipment is provided on board.',
            'fishing', 900.00, 6,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/yZduoYxR5MpdB4r48'),
            TIME '05:00', TIME '10:00', 'fishing_trawler_open_sea.jpg', 'approved', true
        ),
        (
            sail_owner_id,
            'رحلة صيد ساحلية', 'Coastal Fishing Trip',
            'رحلة صيد أقصر بالقرب من الشاطئ، مناسبة للمبتدئين والمجموعات الصغيرة.',
            'A shorter fishing trip close to the shore, suitable for beginners and small groups.',
            'fishing', 450.00, 5,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/RpzYXemDptRBxDXD9'),
            TIME '15:00', TIME '19:00', 'fishing_boat_offshore.jpg', 'approved', true
        ),
        (
            dive_owner_id,
            'رحلة غوص في الشعاب المرجانية', 'Coral Reef Diving Trip',
            'استكشف الشعاب المرجانية الملوّنة برفقة مرشد. يحتاج الغواصون إلى شهادة غوص سارية.',
            'Explore colourful coral reefs with a guide. Divers need a valid diving certificate.',
            'diving', 350.00, 8,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/s1VHHcHcKKXpShqH8'),
            TIME '08:00', TIME '12:00', 'diving_boats_island.jpg', 'approved', true
        ),
        (
            dive_owner_id,
            'رحلة غطس سطحي فوق الشعاب', 'Reef Snorkelling Trip',
            'غطس سطحي في مياه صافية وضحلة فوق الشعاب المرجانية. لا تُشترط شهادة غوص.',
            'Snorkel in clear, shallow water above the reef. No diving certificate is required.',
            'diving', 280.00, 10,
            (SELECT marina_id FROM marinas WHERE maps_url = 'https://maps.app.goo.gl/DqnPCpgzVtGydgf47'),
            TIME '09:00', TIME '12:00', 'diving_reef_yacht.jpg', 'approved', true
        );
END;
$$;
