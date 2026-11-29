-- Administrator review of submitted listings and their documents (Issue #7).
-- Additive only: new nullable columns, version counters with a default, and a review history table.
-- The review is manual; nothing here records a government verification.

ALTER TABLE documents
    ADD COLUMN review_note text
        CONSTRAINT documents_review_note_length CHECK (char_length(btrim(review_note)) BETWEEN 1 AND 1000),
    ADD COLUMN version integer NOT NULL DEFAULT 1;

-- NOT VALID: enforced for every new or changed row without failing on rows a developer edited by hand before.
ALTER TABLE documents
    ADD CONSTRAINT documents_rejection_explained
        CHECK (validation_status <> 'rejected' OR review_note IS NOT NULL) NOT VALID;

ALTER TABLE trip_listings
    ADD COLUMN version integer NOT NULL DEFAULT 1,
    ADD COLUMN submitted_at timestamptz,
    ADD COLUMN review_decision text
        CONSTRAINT trip_listings_review_decision_valid CHECK (review_decision IN ('approved', 'rejected')),
    ADD COLUMN review_note text
        CONSTRAINT trip_listings_review_note_length CHECK (char_length(btrim(review_note)) BETWEEN 1 AND 1000),
    ADD COLUMN reviewed_by_admin_id bigint REFERENCES administrators (admin_id),
    ADD COLUMN reviewed_at timestamptz,
    ADD CONSTRAINT trip_listings_review_recorded CHECK (
        (review_decision IS NULL) = (reviewed_by_admin_id IS NULL)
        AND (review_decision IS NULL) = (reviewed_at IS NULL)
    ),
    ADD CONSTRAINT trip_listings_rejection_explained CHECK (
        review_decision IS DISTINCT FROM 'rejected' OR review_note IS NOT NULL
    );

UPDATE trip_listings SET submitted_at = updated_at WHERE status = 'pending_review';

CREATE INDEX trip_listings_reviewed_by_admin_id_idx ON trip_listings (reviewed_by_admin_id);
CREATE INDEX trip_listings_review_queue_idx ON trip_listings (submitted_at) WHERE status = 'pending_review';

COMMENT ON COLUMN documents.review_note IS 'Administrator note for the current file. Required when it is rejected.';
COMMENT ON COLUMN documents.version IS 'Increases on every change, so a review of an older state can be refused.';
COMMENT ON COLUMN trip_listings.version IS 'Increases on every change, so a decision on an older state can be refused.';
COMMENT ON COLUMN trip_listings.submitted_at IS 'Last time the owner submitted the listing for review.';
COMMENT ON COLUMN trip_listings.review_decision IS 'Latest administrator decision. Kept after the owner edits or resubmits.';
COMMENT ON COLUMN trip_listings.review_note IS 'Reason given with the latest decision. Required for a rejection.';

-- Every administrator decision, so earlier decisions stay visible after a document is replaced or a
-- listing is reviewed again. Rows are only inserted, never changed.
CREATE TABLE review_events (
    event_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    listing_id bigint NOT NULL REFERENCES trip_listings (listing_id) ON DELETE CASCADE,
    admin_id bigint NOT NULL REFERENCES administrators (admin_id),
    document_type text
        CONSTRAINT review_events_document_type_valid CHECK (
            document_type IN ('owner_id', 'captain_license', 'boat_license', 'boat_registration')
        ),
    document_uploaded_at timestamptz,
    decision text NOT NULL
        CONSTRAINT review_events_decision_valid CHECK (decision IN ('approved', 'rejected')),
    note text
        CONSTRAINT review_events_note_length CHECK (char_length(btrim(note)) BETWEEN 1 AND 1000),
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT review_events_document_complete CHECK ((document_type IS NULL) = (document_uploaded_at IS NULL)),
    CONSTRAINT review_events_rejection_explained CHECK (decision <> 'rejected' OR note IS NOT NULL)
);

CREATE INDEX review_events_listing_id_idx ON review_events (listing_id, created_at);
CREATE INDEX review_events_admin_id_idx ON review_events (admin_id);

COMMENT ON TABLE review_events IS
    'Administrator decisions on listings (document_type NULL) and on documents. A manual review, not a government verification.';

CREATE FUNCTION bump_version() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    NEW.version := OLD.version + 1;
    RETURN NEW;
END;
$$;

CREATE TRIGGER documents_bump_version
BEFORE UPDATE ON documents
FOR EACH ROW EXECUTE FUNCTION bump_version();

CREATE TRIGGER trip_listings_bump_version
BEFORE UPDATE ON trip_listings
FOR EACH ROW EXECUTE FUNCTION bump_version();
