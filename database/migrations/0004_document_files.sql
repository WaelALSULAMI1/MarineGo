-- Stores where an uploaded listing document is kept and what it is (Issue #6).
-- The file itself is kept by the backend in private storage; only its metadata is stored here.
-- Rows created before this migration (demo seed) have no file and keep NULL in every new column.

ALTER TABLE documents
    ADD COLUMN storage_key text
        CONSTRAINT documents_storage_key_format CHECK (storage_key ~ '^[0-9a-f]{32}$'),
    ADD COLUMN file_name text
        CONSTRAINT documents_file_name_length CHECK (char_length(btrim(file_name)) BETWEEN 1 AND 150),
    ADD COLUMN content_type text
        CONSTRAINT documents_content_type_valid CHECK (content_type IN ('application/pdf', 'image/jpeg', 'image/png')),
    ADD COLUMN size_bytes integer
        CONSTRAINT documents_size_bytes_positive CHECK (size_bytes > 0),
    ADD CONSTRAINT documents_file_complete CHECK (
        (storage_key IS NULL AND file_name IS NULL AND content_type IS NULL AND size_bytes IS NULL)
        OR (storage_key IS NOT NULL AND file_name IS NOT NULL AND content_type IS NOT NULL AND size_bytes IS NOT NULL)
    );

CREATE UNIQUE INDEX documents_storage_key_key ON documents (storage_key);

-- One current document of each type per listing; uploading again replaces it.
CREATE UNIQUE INDEX documents_listing_type_key ON documents (listing_id, document_type);

COMMENT ON COLUMN documents.storage_key IS 'Server-generated name of the file in private backend storage. Never sent to clients.';
COMMENT ON COLUMN documents.file_name IS 'Name of the file on the owner''s device, for display only.';
