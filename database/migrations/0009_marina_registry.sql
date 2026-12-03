-- Marina registry (Issue #10). Owners choose a registered marina instead of typing one, and the marina decides
-- the weather zone of the trip. Each zone is forecast from the verified coordinates of one of its marinas.
-- Listings created before this keep their typed marina text only when it matches no registered marina.

CREATE TABLE weather_zones (
    zone_key text PRIMARY KEY
        CONSTRAINT weather_zones_key_format CHECK (zone_key ~ '^[a-z0-9_]{1,60}$'),
    name text NOT NULL
        CONSTRAINT weather_zones_name_length CHECK (char_length(btrim(name)) BETWEEN 1 AND 100)
);

CREATE TABLE marinas (
    marina_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL
        CONSTRAINT marinas_name_length CHECK (char_length(btrim(name)) BETWEEN 3 AND 150),
    name_en text NOT NULL
        CONSTRAINT marinas_name_en_length CHECK (char_length(btrim(name_en)) BETWEEN 3 AND 150),
    maps_url text NOT NULL
        CONSTRAINT marinas_maps_url_format CHECK (maps_url ~ '^https://maps\.app\.goo\.gl/[A-Za-z0-9]+$'),
    latitude double precision CONSTRAINT marinas_latitude_range CHECK (latitude BETWEEN -90 AND 90),
    longitude double precision CONSTRAINT marinas_longitude_range CHECK (longitude BETWEEN -180 AND 180),
    zone_key text NOT NULL REFERENCES weather_zones (zone_key),
    is_zone_reference boolean NOT NULL DEFAULT false,
    is_active boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT marinas_coordinates_pair CHECK ((latitude IS NULL) = (longitude IS NULL)),
    CONSTRAINT marinas_reference_has_coordinates CHECK (NOT is_zone_reference OR latitude IS NOT NULL)
);

CREATE UNIQUE INDEX marinas_name_unique ON marinas (lower(btrim(name)));
CREATE UNIQUE INDEX marinas_name_en_unique ON marinas (lower(btrim(name_en)));
CREATE UNIQUE INDEX marinas_maps_url_unique ON marinas (maps_url);
CREATE UNIQUE INDEX marinas_one_reference_per_zone ON marinas (zone_key) WHERE is_zone_reference;

COMMENT ON TABLE marinas IS 'Departure marinas owners can choose. Coordinates are recorded only when verified.';
COMMENT ON COLUMN marinas.latitude IS 'Verified map pin (docs/marina-locations.md), or NULL when not verified.';
COMMENT ON COLUMN marinas.is_zone_reference IS 'The zone''s weather forecast is requested for this marina''s pin.';
COMMENT ON COLUMN marinas.is_active IS 'Only active marinas can be chosen for new or edited listings.';

INSERT INTO weather_zones (zone_key, name)
VALUES
    ('jeddah_obhur', 'Obhur, north Jeddah'),
    ('jeddah_south_corniche', 'South Corniche, south Jeddah');

INSERT INTO marinas (name, name_en, maps_url, latitude, longitude, zone_key, is_zone_reference)
VALUES
    ('مرسى البحر الأحمر، أبحر الشمالية، جدة', 'Red Sea Marina, North Obhur, Jeddah',
     'https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8', 21.72466, 39.10533, 'jeddah_obhur', true),
    ('مرسى اللؤلؤة، أبحر الجنوبية، جدة', 'Al Lulua Marina, South Obhur, Jeddah',
     'https://maps.app.goo.gl/j2wEkC1s78FQTEAR9', NULL, NULL, 'jeddah_obhur', false),
    ('مرسى الأحلام، أبحر الجنوبية، جدة', 'Al Ahlam Marina, South Obhur, Jeddah',
     'https://maps.app.goo.gl/DqnPCpgzVtGydgf47', NULL, NULL, 'jeddah_obhur', false),
    ('مرسى أمانة جدة، أبحر، جدة', 'Jeddah Municipality Marina, Obhur, Jeddah',
     'https://maps.app.goo.gl/RpzYXemDptRBxDXD9', 21.71714, 39.10480, 'jeddah_obhur', false),
    ('نادي جدة لليخوت، أبحر، جدة', 'Jeddah Yacht Club & Marina, Obhur, Jeddah',
     'https://maps.app.goo.gl/s1VHHcHcKKXpShqH8', 21.75602, 39.13055, 'jeddah_obhur', false),
    ('ساماكو مارينا، أبحر، جدة', 'Samaco Marina, Obhur, Jeddah',
     'https://maps.app.goo.gl/eVGhHm43v7ui621EA', 21.71727, 39.10188, 'jeddah_obhur', false),
    ('مرسى البضيع، الكورنيش الجنوبي، جدة', 'Al Budai Marina, South Corniche, Jeddah',
     'https://maps.app.goo.gl/yZduoYxR5MpdB4r48', 21.27109, 39.12139, 'jeddah_south_corniche', true);

ALTER TABLE trip_listings ADD COLUMN marina_id bigint REFERENCES marinas (marina_id);
CREATE INDEX trip_listings_marina_id_idx ON trip_listings (marina_id);

-- Existing listings whose Google Maps link is exactly a registered marina's link.
UPDATE trip_listings l
SET marina_id = m.marina_id
FROM marinas m
WHERE l.marina_id IS NULL AND split_part(l.marina_maps_url, '?', 1) = m.maps_url;

-- Development seed listings only (showcase and demo accounts). Their marinas are outside Jeddah or name no
-- specific marina, so they are moved to registered Obhur marinas. No other listing is affected.
UPDATE trip_listings l
SET marina_id = m.marina_id
FROM marinas m, boat_owners o, users u
WHERE o.owner_id = l.owner_id AND u.user_id = o.user_id AND l.marina_id IS NULL
    AND (u.firebase_uid, coalesce(l.marina_maps_url, l.marina_location), m.maps_url) IN (
        ('showcase-owner-001', 'https://maps.app.goo.gl/2ovV4nUGNLQHbhbM6?g_st=iw',
         'https://maps.app.goo.gl/RpzYXemDptRBxDXD9'),
        ('showcase-owner-002', 'https://maps.app.goo.gl/qGH3Kj2axdDpQBP6A?g_st=iw',
         'https://maps.app.goo.gl/s1VHHcHcKKXpShqH8'),
        ('demo-owner-001', 'Jeddah Corniche Marina', 'https://maps.app.goo.gl/eVGhHm43v7ui621EA'),
        ('demo-owner-001', 'Obhur Marina', 'https://maps.app.goo.gl/RpzYXemDptRBxDXD9'),
        ('demo-owner-002', 'Obhur Marina', 'https://maps.app.goo.gl/s1VHHcHcKKXpShqH8')
    );

-- A listing takes its marina from the registry, or (only when unmatched) keeps the text typed before it existed.
ALTER TABLE trip_listings ALTER COLUMN marina_location DROP NOT NULL;

UPDATE trip_listings
SET marina_location = NULL, marina_location_en = NULL, marina_maps_url = NULL
WHERE marina_id IS NOT NULL;

ALTER TABLE trip_listings
    ADD CONSTRAINT trip_listings_marina_source CHECK (
        (marina_id IS NOT NULL AND marina_location IS NULL AND marina_location_en IS NULL AND marina_maps_url IS NULL)
        OR (marina_id IS NULL AND marina_location IS NOT NULL)
    );

COMMENT ON COLUMN trip_listings.marina_id IS 'Registered departure marina. Required to submit a listing for review.';
COMMENT ON COLUMN trip_listings.marina_location IS
    'Marina typed before the registry existed; kept only for listings that match no registered marina.';

CREATE VIEW listing_marinas AS
SELECT
    l.listing_id,
    l.marina_id,
    coalesce(m.name, l.marina_location) AS marina_name,
    coalesce(m.name_en, l.marina_location_en) AS marina_name_en,
    coalesce(m.maps_url, l.marina_maps_url) AS marina_maps_url
FROM trip_listings l
LEFT JOIN marinas m ON m.marina_id = l.marina_id;

COMMENT ON VIEW listing_marinas IS 'The marina shown for each listing: the registered one, or the legacy typed text.';
