-- Adds what boat owners need to create and manage their own listings (Issue #6).
-- New columns are nullable or have a default, so existing rows and the public trip contract are unchanged.

ALTER TABLE trip_listings
    ADD COLUMN booking_type text
        CONSTRAINT trip_listings_booking_type_valid CHECK (booking_type IN ('shared', 'full_charter')),
    ADD COLUMN boat_details text
        CONSTRAINT trip_listings_boat_details_length CHECK (char_length(btrim(boat_details)) BETWEEN 1 AND 500),
    ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();

UPDATE trip_listings SET updated_at = created_at;

ALTER TABLE trip_listings
    ADD CONSTRAINT trip_listings_updated_after_created CHECK (updated_at >= created_at);

COMMENT ON COLUMN trip_listings.booking_type IS
    'How the trip is sold, using the bookings.booking_type values: shared = price per seat, '
    'full_charter = price for the whole boat. NULL for listings created before Issue #6.';
COMMENT ON COLUMN trip_listings.boat_details IS 'Owner-provided description of the boat and what is on board.';
COMMENT ON COLUMN trip_listings.updated_at IS 'Last time the owner edited the listing or its status changed.';
