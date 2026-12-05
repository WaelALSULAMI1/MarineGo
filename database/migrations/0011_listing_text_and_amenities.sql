-- One title and one description per listing, and the amenities on board (Issue #11).
-- Owners now write each text once, in Arabic, English or both. The separate English title and description are
-- archived before their columns are dropped: they are kept as written, never merged into the main text.

CREATE TABLE listing_text_archive (
    listing_id bigint PRIMARY KEY REFERENCES trip_listings (listing_id) ON DELETE CASCADE,
    title_en text,
    description_en text,
    archived_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT listing_text_archive_not_empty CHECK (title_en IS NOT NULL OR description_en IS NOT NULL)
);

COMMENT ON TABLE listing_text_archive IS
    'English titles and descriptions entered before migration 0011, when listings had a second text per field.';

INSERT INTO listing_text_archive (listing_id, title_en, description_en)
SELECT listing_id, title_en, description_en
FROM trip_listings
WHERE title_en IS NOT NULL OR description_en IS NOT NULL;

ALTER TABLE trip_listings
    DROP COLUMN title_en,
    DROP COLUMN description_en,
    ADD COLUMN amenities text[] NOT NULL DEFAULT '{}'
        CONSTRAINT trip_listings_amenities_valid CHECK (
            amenities <@ ARRAY[
                'meals', 'drinks', 'snacks', 'fishing_equipment', 'snorkeling_equipment', 'shaded_seating',
                'toilet', 'audio_system'
            ]::text[]
        );

COMMENT ON COLUMN trip_listings.amenities IS
    'What the operator says is available on board. It describes the trip; it does not change the price.';
