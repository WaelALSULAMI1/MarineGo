-- Owner, boat and captain verification and direct trip publishing (Issue #11).
-- Documents move from individual listings to the owner account, a registered boat or a captain, so each is
-- uploaded and reviewed once. Trips are published by eligible owners instead of being approved one by one.
-- Earlier listing documents and decisions are kept; only records that can be mapped with certainty are moved.

-- Suspension is an administrator decision. An owner's verification itself is not stored: it is the state of
-- the owner's identity document (app/eligibility.py).
ALTER TABLE boat_owners
    ADD COLUMN suspended_at timestamptz,
    ADD COLUMN suspension_note text
        CONSTRAINT boat_owners_suspension_note_length CHECK (char_length(btrim(suspension_note)) BETWEEN 1 AND 1000),
    ADD CONSTRAINT boat_owners_suspension_explained CHECK ((suspended_at IS NULL) = (suspension_note IS NULL));

CREATE TABLE boats (
    boat_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    owner_id bigint NOT NULL REFERENCES boat_owners (owner_id),
    name text NOT NULL
        CONSTRAINT boats_name_length CHECK (char_length(btrim(name)) BETWEEN 2 AND 100),
    registration_number text NOT NULL
        CONSTRAINT boats_registration_number_format CHECK (registration_number ~ '^[A-Z0-9][A-Z0-9 /-]{1,48}[A-Z0-9]$'),
    capacity integer NOT NULL
        CONSTRAINT boats_capacity_range CHECK (capacity BETWEEN 1 AND 500),
    details text
        CONSTRAINT boats_details_length CHECK (char_length(btrim(details)) BETWEEN 1 AND 500),
    review_status text NOT NULL DEFAULT 'pending_review'
        CONSTRAINT boats_review_status_valid CHECK (review_status IN ('pending_review', 'approved', 'rejected')),
    review_note text
        CONSTRAINT boats_review_note_length CHECK (char_length(btrim(review_note)) BETWEEN 1 AND 1000),
    reviewed_by_admin_id bigint REFERENCES administrators (admin_id),
    reviewed_at timestamptz,
    suspended_at timestamptz,
    suspension_note text
        CONSTRAINT boats_suspension_note_length CHECK (char_length(btrim(suspension_note)) BETWEEN 1 AND 1000),
    is_archived boolean NOT NULL DEFAULT false,
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT boats_owner_key UNIQUE (boat_id, owner_id),
    CONSTRAINT boats_review_recorded CHECK (
        (review_status = 'pending_review') = (reviewed_by_admin_id IS NULL AND reviewed_at IS NULL)
    ),
    CONSTRAINT boats_rejection_explained CHECK (review_status <> 'rejected' OR review_note IS NOT NULL),
    CONSTRAINT boats_suspension_explained CHECK ((suspended_at IS NULL) = (suspension_note IS NULL))
);

CREATE INDEX boats_owner_id_idx ON boats (owner_id);
CREATE INDEX boats_reviewed_by_admin_id_idx ON boats (reviewed_by_admin_id);
CREATE UNIQUE INDEX boats_registration_number_key ON boats (owner_id, registration_number) WHERE NOT is_archived;
CREATE INDEX boats_review_queue_idx ON boats (updated_at) WHERE review_status = 'pending_review';

CREATE TRIGGER boats_bump_version
BEFORE UPDATE ON boats
FOR EACH ROW EXECUTE FUNCTION bump_version();

COMMENT ON TABLE boats IS 'Boats an owner registers once and reuses for many trips.';
COMMENT ON COLUMN boats.review_status IS
    'Administrator review of the name, registration number and capacity. Changing any of them starts a new review.';

CREATE TABLE captains (
    captain_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    owner_id bigint NOT NULL REFERENCES boat_owners (owner_id),
    full_name text NOT NULL
        CONSTRAINT captains_full_name_length CHECK (char_length(btrim(full_name)) BETWEEN 2 AND 150),
    is_owner boolean NOT NULL DEFAULT false,
    is_archived boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT captains_owner_key UNIQUE (captain_id, owner_id)
);

CREATE INDEX captains_owner_id_idx ON captains (owner_id);
CREATE UNIQUE INDEX captains_owner_is_captain_key ON captains (owner_id) WHERE is_owner AND NOT is_archived;

COMMENT ON TABLE captains IS 'Captains an owner employs, or the owner as captain. Verified by their license document.';

-- Documents: every row belongs to an owner. Rows created before this migration keep their listing as history.
ALTER TABLE documents
    ADD COLUMN owner_id bigint REFERENCES boat_owners (owner_id),
    ADD COLUMN boat_id bigint,
    ADD COLUMN captain_id bigint,
    ALTER COLUMN listing_id DROP NOT NULL,
    ADD CONSTRAINT documents_boat_owner_fkey FOREIGN KEY (boat_id, owner_id) REFERENCES boats (boat_id, owner_id),
    ADD CONSTRAINT documents_captain_owner_fkey
        FOREIGN KEY (captain_id, owner_id) REFERENCES captains (captain_id, owner_id);

UPDATE documents d SET owner_id = l.owner_id FROM trip_listings l WHERE l.listing_id = d.listing_id;
ALTER TABLE documents ALTER COLUMN owner_id SET NOT NULL;

ALTER TABLE documents
    DROP CONSTRAINT documents_validation_status_valid,
    DROP CONSTRAINT documents_review_recorded,
    DROP CONSTRAINT documents_rejection_explained;
ALTER TABLE documents
    ADD CONSTRAINT documents_validation_status_valid CHECK (
        validation_status IN ('format_invalid', 'pending_review', 'approved', 'rejected', 'revoked', 'superseded')
    ),
    ADD CONSTRAINT documents_review_recorded CHECK (
        (validation_status IN ('approved', 'rejected', 'revoked', 'superseded'))
        = (reviewed_by_admin_id IS NOT NULL AND reviewed_at IS NOT NULL)
    );
-- NOT VALID as in migration 0005: rows a developer edited by hand before are not re-checked.
ALTER TABLE documents
    ADD CONSTRAINT documents_reason_given
        CHECK (validation_status NOT IN ('rejected', 'revoked') OR review_note IS NOT NULL) NOT VALID;

-- An identity document belongs to the owner, a captain license to a captain, a boat document to a boat.
-- New documents always have a file; listing documents are the history from before this migration.
ALTER TABLE documents
    ADD CONSTRAINT documents_subject_valid CHECK (
        (listing_id IS NOT NULL AND boat_id IS NULL AND captain_id IS NULL)
        OR (
            listing_id IS NULL AND storage_key IS NOT NULL AND CASE document_type
                WHEN 'owner_id' THEN boat_id IS NULL AND captain_id IS NULL
                WHEN 'captain_license' THEN captain_id IS NOT NULL AND boat_id IS NULL
                ELSE boat_id IS NOT NULL AND captain_id IS NULL
            END
        )
    );

CREATE INDEX documents_owner_id_idx ON documents (owner_id);
CREATE INDEX documents_boat_id_idx ON documents (boat_id, owner_id);
CREATE INDEX documents_captain_id_idx ON documents (captain_id, owner_id);
-- At most one version waiting for review and one approved version of each document.
CREATE UNIQUE INDEX documents_one_pending_key
    ON documents (owner_id, document_type, coalesce(boat_id, 0), coalesce(captain_id, 0))
    WHERE listing_id IS NULL AND validation_status = 'pending_review';
CREATE UNIQUE INDEX documents_one_approved_key
    ON documents (owner_id, document_type, coalesce(boat_id, 0), coalesce(captain_id, 0))
    WHERE listing_id IS NULL AND validation_status = 'approved';

COMMENT ON COLUMN documents.listing_id IS
    'Set only for documents uploaded per listing before migration 0010; kept as history and never used for eligibility.';
COMMENT ON COLUMN documents.validation_status IS
    'superseded: replaced by a newer approved version. revoked: approval withdrawn by an administrator.';

-- Each owner's latest identity document with a file becomes their account document, keeping its review
-- state: it shows the same person whichever listing it was uploaded for. Boat and captain documents stay
-- with their listing, because nothing recorded says which boat or which captain they describe.
UPDATE documents d
SET listing_id = NULL
WHERE d.document_id IN (
    SELECT DISTINCT ON (owner_id) document_id
    FROM documents
    WHERE document_type = 'owner_id' AND storage_key IS NOT NULL
    ORDER BY owner_id, uploaded_at DESC, document_id DESC
);

-- Decisions: one history for listings, documents, boats and owners.
ALTER TABLE review_events
    ALTER COLUMN listing_id DROP NOT NULL,
    ADD COLUMN owner_id bigint REFERENCES boat_owners (owner_id),
    ADD COLUMN document_id bigint REFERENCES documents (document_id) ON DELETE SET NULL,
    ADD COLUMN boat_id bigint REFERENCES boats (boat_id);

UPDATE review_events e SET owner_id = l.owner_id FROM trip_listings l WHERE l.listing_id = e.listing_id;
UPDATE review_events e
SET document_id = d.document_id
FROM documents d
WHERE d.owner_id = e.owner_id AND d.document_type = e.document_type AND d.uploaded_at = e.document_uploaded_at
    AND (d.listing_id = e.listing_id OR d.listing_id IS NULL);

-- Listing decisions made before this migration that have no history row yet keep their reviewer and note.
INSERT INTO review_events (listing_id, owner_id, admin_id, decision, note, created_at)
SELECT l.listing_id, l.owner_id, l.reviewed_by_admin_id, l.review_decision, l.review_note, l.reviewed_at
FROM trip_listings l
WHERE l.review_decision IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM review_events e
    WHERE e.listing_id = l.listing_id AND e.document_type IS NULL AND e.created_at = l.reviewed_at
);

ALTER TABLE review_events ALTER COLUMN owner_id SET NOT NULL;
ALTER TABLE review_events DROP CONSTRAINT review_events_decision_valid;
ALTER TABLE review_events DROP CONSTRAINT review_events_rejection_explained;
ALTER TABLE review_events
    ADD CONSTRAINT review_events_decision_valid
        CHECK (decision IN ('approved', 'rejected', 'revoked', 'suspended', 'restored')),
    ADD CONSTRAINT review_events_reason_given
        CHECK (decision IN ('approved', 'restored') OR note IS NOT NULL);

CREATE INDEX review_events_owner_id_idx ON review_events (owner_id, created_at);
CREATE INDEX review_events_document_id_idx ON review_events (document_id);
CREATE INDEX review_events_boat_id_idx ON review_events (boat_id);

COMMENT ON TABLE review_events IS
    'Administrator decisions on owners, boats, documents and listings, never changed. Not a government verification.';

-- Listings: published by the owner when eligible, suspended by an administrator.
ALTER TABLE trip_listings
    ADD COLUMN boat_id bigint,
    ADD COLUMN captain_id bigint,
    ADD COLUMN published_at timestamptz,
    ADD COLUMN moderation_note text
        CONSTRAINT trip_listings_moderation_note_length CHECK (char_length(btrim(moderation_note)) BETWEEN 1 AND 1000),
    ADD CONSTRAINT trip_listings_boat_owner_fkey FOREIGN KEY (boat_id, owner_id) REFERENCES boats (boat_id, owner_id),
    ADD CONSTRAINT trip_listings_captain_owner_fkey
        FOREIGN KEY (captain_id, owner_id) REFERENCES captains (captain_id, owner_id);

CREATE INDEX trip_listings_boat_id_idx ON trip_listings (boat_id, owner_id);
CREATE INDEX trip_listings_captain_id_idx ON trip_listings (captain_id, owner_id);

-- Approved listings stay public as published listings. Listings waiting for review or rejected become drafts:
-- under the new workflow nothing is published without the owner publishing it.
ALTER TABLE trip_listings DROP CONSTRAINT trip_listings_status_valid;
DROP INDEX trip_listings_approved_browse_idx;
DROP INDEX trip_listings_review_queue_idx;
UPDATE trip_listings
SET status = CASE status WHEN 'approved' THEN 'published' WHEN 'archived' THEN 'archived' ELSE 'draft' END,
    published_at = CASE WHEN status = 'approved' THEN coalesce(reviewed_at, updated_at) END;
ALTER TABLE trip_listings
    ADD CONSTRAINT trip_listings_status_valid CHECK (status IN ('draft', 'published', 'archived', 'suspended')),
    ADD CONSTRAINT trip_listings_suspension_explained CHECK ((status = 'suspended') = (moderation_note IS NOT NULL)),
    DROP COLUMN review_decision,
    DROP COLUMN review_note,
    DROP COLUMN reviewed_by_admin_id,
    DROP COLUMN reviewed_at;

CREATE INDEX trip_listings_published_browse_idx ON trip_listings (trip_type, price) WHERE status = 'published';

-- As in migration 0006, with 'published' in place of 'approved'. The verification requirements are checked by
-- the booking API in the same transaction (app/eligibility.py).
CREATE OR REPLACE FUNCTION enforce_booking_capacity() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    listing_capacity integer;
    listing_status text;
    listing_booking_type text;
    reserved_seats integer;
    has_full_charter boolean;
BEGIN
    IF NEW.status = 'cancelled' THEN
        RETURN NEW;
    END IF;

    -- Locking the listing row serialises concurrent bookings for the same listing, so two transactions
    -- cannot both pass the capacity check and oversell a departure.
    SELECT capacity, status, booking_type
    INTO listing_capacity, listing_status, listing_booking_type
    FROM trip_listings
    WHERE listing_id = NEW.listing_id
    FOR NO KEY UPDATE;

    IF NOT FOUND THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'INSERT' AND listing_status <> 'published' THEN
        RAISE EXCEPTION 'Listing % is not published for booking', NEW.listing_id
            USING ERRCODE = 'check_violation';
    END IF;

    IF TG_OP = 'INSERT' AND listing_booking_type IS NOT NULL AND NEW.booking_type <> listing_booking_type THEN
        RAISE EXCEPTION 'Listing % is booked as %, not %', NEW.listing_id, listing_booking_type, NEW.booking_type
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

COMMENT ON COLUMN trip_listings.boat_id IS 'Registered boat. Required to publish.';
COMMENT ON COLUMN trip_listings.captain_id IS 'Captain whose approved license covers the trip. Required to publish.';
COMMENT ON COLUMN trip_listings.submitted_at IS
    'Last submission under the per-listing review used before migration 0010. Kept as history.';
COMMENT ON COLUMN trip_listings.moderation_note IS 'Why an administrator suspended the listing.';
