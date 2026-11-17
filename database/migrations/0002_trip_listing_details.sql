-- Adds the listing details shown by the browse and trip details screens (Issue #4).
-- Existing rows keep NULL in every new column; no existing data is changed.

ALTER TABLE boat_owners
    ADD COLUMN business_name_en text
        CONSTRAINT boat_owners_business_name_en_length CHECK (char_length(btrim(business_name_en)) BETWEEN 2 AND 120);

ALTER TABLE trip_listings
    ADD COLUMN title_en text
        CONSTRAINT trip_listings_title_en_length CHECK (char_length(btrim(title_en)) BETWEEN 3 AND 120),
    ADD COLUMN description text
        CONSTRAINT trip_listings_description_length CHECK (char_length(btrim(description)) BETWEEN 1 AND 2000),
    ADD COLUMN description_en text
        CONSTRAINT trip_listings_description_en_length CHECK (char_length(btrim(description_en)) BETWEEN 1 AND 2000),
    ADD COLUMN marina_location_en text
        CONSTRAINT trip_listings_marina_location_en_length CHECK (char_length(btrim(marina_location_en)) BETWEEN 1 AND 150),
    ADD COLUMN marina_maps_url text
        CONSTRAINT trip_listings_marina_maps_url_format CHECK (
            marina_maps_url ~ '^https://maps\.app\.goo\.gl/[A-Za-z0-9]+(\?[A-Za-z0-9_=&-]+)?$'
        ),
    ADD COLUMN start_time time,
    ADD COLUMN end_time time,
    ADD COLUMN cover_image text
        CONSTRAINT trip_listings_cover_image_format CHECK (cover_image ~ '^[a-z0-9_]+\.(jpg|png)$'),
    ADD COLUMN is_showcase boolean NOT NULL DEFAULT false,
    ADD CONSTRAINT trip_listings_schedule_complete CHECK ((start_time IS NULL) = (end_time IS NULL)),
    ADD CONSTRAINT trip_listings_schedule_order CHECK (end_time > start_time);

COMMENT ON COLUMN trip_listings.start_time IS 'Usual departure time in Saudi Arabia local time (UTC+03:00, no daylight saving).';
COMMENT ON COLUMN trip_listings.end_time IS 'Usual return time on the same day, Saudi Arabia local time.';
COMMENT ON COLUMN trip_listings.is_showcase IS 'Development showcase content. Never bookable.';

CREATE INDEX trip_listings_visible_idx ON trip_listings (listing_id)
    WHERE status = 'approved' AND start_time IS NOT NULL;

CREATE FUNCTION reject_showcase_bookings() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM trip_listings WHERE listing_id = NEW.listing_id AND is_showcase) THEN
        RAISE EXCEPTION 'Listing % is showcase content and cannot be booked', NEW.listing_id
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER bookings_reject_showcase
BEFORE INSERT OR UPDATE OF listing_id ON bookings
FOR EACH ROW EXECUTE FUNCTION reject_showcase_bookings();
