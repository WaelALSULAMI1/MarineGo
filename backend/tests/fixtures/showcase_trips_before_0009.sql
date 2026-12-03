-- Frozen copy of database/seeds/showcase_trips.sql before migration 0009, for tests of older migrations.
-- Development-only showcase trips for the browse and trip details screens.
-- Operators, trips, prices and schedules are invented. Marina names and Google Maps links were
-- supplied by the project team and verified (see database/schema.md).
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
        marina_location, marina_location_en, marina_maps_url, start_time, end_time,
        cover_image, status, is_showcase
    )
    VALUES
        (
            sail_owner_id,
            'رحلة غروب بالقارب الشراعي', 'Sunset Sailboat Cruise',
            'إبحار هادئ على طول الساحل وقت غروب الشمس فوق البحر الأحمر. مناسبة للعائلات ولمن يبحر لأول مرة.',
            'A relaxed evening sail along the coast as the sun sets over the Red Sea. Suitable for families and first-time sailors.',
            'leisure_cruise', 150.00, 12,
            'مرسى البحر الأحمر، أبحر الشمالية، جدة', 'Red Sea Marina, North Obhur, Jeddah',
            'https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8?g_st=iw',
            TIME '17:00', TIME '20:00', 'leisure_sunset_sailboat.jpg', 'approved', true
        ),
        (
            sail_owner_id,
            'رحلة يوم على اليخت', 'Yacht Day Trip',
            'يوم هادئ على متن يخت مريح مع وقت للسباحة ومشاهدة المعالم بالقرب من المرسى.',
            'Spend a calm day on a comfortable yacht with time for swimming and sightseeing near the marina.',
            'leisure_cruise', 850.00, 7,
            'مرسى اللؤلؤة، أبحر الجنوبية، جدة', 'Al Lulua Marina, South Obhur, Jeddah',
            'https://maps.app.goo.gl/j2wEkC1s78FQTEAR9?g_st=iw',
            TIME '10:00', TIME '14:00', 'leisure_yacht_marina.jpg', 'approved', true
        ),
        (
            sail_owner_id,
            'رحلة صيد صباحية في أعماق البحر', 'Deep Sea Fishing Morning',
            'انطلاق مبكر إلى البحر المفتوح مع طاقم ذي خبرة. معدات الصيد متوفرة على متن القارب.',
            'An early start to the open sea with an experienced crew. Fishing equipment is provided on board.',
            'fishing', 900.00, 6,
            'مرسى البضيع، الكورنيش الجنوبي، جدة', 'Al Budai Marina, South Corniche, Jeddah',
            'https://maps.app.goo.gl/yZduoYxR5MpdB4r48?g_st=iw',
            TIME '05:00', TIME '10:00', 'fishing_trawler_open_sea.jpg', 'approved', true
        ),
        (
            sail_owner_id,
            'رحلة صيد ساحلية', 'Coastal Fishing Trip',
            'رحلة صيد أقصر بالقرب من الشاطئ، مناسبة للمبتدئين والمجموعات الصغيرة.',
            'A shorter fishing trip close to the shore, suitable for beginners and small groups.',
            'fishing', 450.00, 5,
            'مرسى القوارب بالشعيبة المفتوحة', 'Al Shuaibah Open Boat Harbour',
            'https://maps.app.goo.gl/2ovV4nUGNLQHbhbM6?g_st=iw',
            TIME '15:00', TIME '19:00', 'fishing_boat_offshore.jpg', 'approved', true
        ),
        (
            dive_owner_id,
            'رحلة غوص في الشعاب المرجانية', 'Coral Reef Diving Trip',
            'استكشف الشعاب المرجانية الملوّنة برفقة مرشد. يحتاج الغواصون إلى شهادة غوص سارية.',
            'Explore colourful coral reefs with a guide. Divers need a valid diving certificate.',
            'diving', 350.00, 8,
            'مرسى مستورة، مستورة', 'Mastoorah Marina, Mastoorah',
            'https://maps.app.goo.gl/qGH3Kj2axdDpQBP6A?g_st=iw',
            TIME '08:00', TIME '12:00', 'diving_boats_island.jpg', 'approved', true
        ),
        (
            dive_owner_id,
            'رحلة غطس سطحي فوق الشعاب', 'Reef Snorkelling Trip',
            'غطس سطحي في مياه صافية وضحلة فوق الشعاب المرجانية. لا تُشترط شهادة غوص.',
            'Snorkel in clear, shallow water above the reef. No diving certificate is required.',
            'diving', 280.00, 10,
            'مرسى الأحلام، أبحر الجنوبية، جدة', 'Al Ahlam Marina, South Obhur, Jeddah',
            'https://maps.app.goo.gl/DqnPCpgzVtGydgf47?g_st=iw',
            TIME '09:00', TIME '12:00', 'diving_reef_yacht.jpg', 'approved', true
        );
END;
$$;
