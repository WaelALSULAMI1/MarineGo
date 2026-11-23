# MarineGo Backend

Python FastAPI service for MarineGo. See [docs/decisions/backend-framework.md](../docs/decisions/backend-framework.md) for why FastAPI replaces the Node.js backend proposed in CPIT498.

## Requirements

- Python 3.12
- PostgreSQL 16 or later (see [database/README.md](../database/README.md))

## Setup

```powershell
cd backend
py -3.12 -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
Copy-Item .env.example .env
```

Edit `.env` and set `DATABASE_URL` to your local PostgreSQL credentials. `.env` is ignored by Git. `APP_ENV=development` allows loading development seed data; omit it (default `production`) on any shared or deployed server.

Create the schema and the development data (demo fixtures and the six showcase trips):

```powershell
python -m app.migrations upgrade
python -m app.migrations seed
```

See [database/README.md](../database/README.md) for details.

## Run

```powershell
uvicorn app.main:app --reload
```

| Endpoint | Purpose | Success |
|---|---|---|
| `GET /health` | Service is running | `200 {"status": "ok"}` |
| `GET /health/db` | PostgreSQL connection works | `200 {"status": "ok", "database": "connected"}`, otherwise `503` |
| `GET /trips` | Approved, scheduled trip listings (summary) | `200` list, `[]` when there are none |
| `GET /trips/{trip_id}` | One visible trip with description, operator name and Google Maps link | `200`; `404` if not visible; `422` for an invalid id |
| `GET /me` | Signed-in user's profile and role | `200`; `404` until the profile is created |
| `POST /me` | Create the profile once after sign-up: `full_name`, `role` (`customer` or `boat_owner`) and, for boat owners only, `business_name` | `201`; `409` if it already exists; `422` for invalid data |
| `GET /owner/summary` | Boat owners only: verification status and listing counts by status | `200` |
| `GET /owner/listings` | Boat owners only: the owner's own listings in every status, newest change first | `200` list |
| `POST /owner/listings` | Create a listing as a private `draft` | `201`; `422` for invalid data |
| `GET /owner/listings/{listing_id}` | One of the owner's listings | `200`; `404` if it does not exist or belongs to someone else |
| `PUT /owner/listings/{listing_id}` | Edit a `draft` or `rejected` listing (a rejected one returns to `draft`) | `200`; `404`; `409` in other statuses; `422` |
| `POST /owner/listings/{listing_id}/submit` | `draft` or `rejected` → `pending_review` | `200`; `404`; `409` |
| `POST /owner/listings/{listing_id}/withdraw` | `pending_review` → `draft` | `200`; `404`; `409` |
| `POST /owner/listings/{listing_id}/archive` | Any other status → `archived` (hides an approved listing) | `200`; `404`; `409` |
| `POST /owner/listings/{listing_id}/restore` | `archived` → `draft` | `200`; `404`; `409` |
| `DELETE /owner/listings/{listing_id}` | Permanently delete a `draft` without bookings, with its document files | `204`; `404`; `409` |
| `GET /owner/listings/{listing_id}/documents` | Metadata of the listing's documents (no file contents, no storage paths) | `200` list; `404` |
| `PUT /owner/listings/{listing_id}/documents/{document_type}` | Upload or replace the document of that type; the request body is the file | `201` new, `200` replaced; `404`; `409`; `413`; `415`; `422`; `503` |
| `GET /owner/listings/{listing_id}/documents/{document_type}/file` | Download the owner's own document as an attachment | `200`; `404` |
| `DELETE /owner/listings/{listing_id}/documents/{document_type}` | Delete the document and its file | `204`; `404`; `409` |
| `GET /admin/summary` | Administrators only: user counts by role and items awaiting review | `200` |

### Boat owner listings (Issue #6)

- Every owner endpoint loads the owner from the verified token and PostgreSQL, and every query is limited to that owner's `owner_id`. Another owner's listing is reported as `404`, the same as a listing that does not exist, so IDs cannot be probed.
- The request body for create and edit is the same: `title`, `description`, `trip_type`, `booking_type` (`shared`: price per seat, `full_charter`: price for the whole boat), `price_sar` (string or number, more than 0, at most 100000, two decimals), `capacity` (integer 1–500), `marina_name`, `start_time` and `end_time` (`"HH:MM"`, Saudi Arabia local time, same day, 30 minutes to 12 hours), plus optional `title_en`, `description_en`, `boat_details`, `marina_name_en`, `marina_maps_url` (`https://maps.app.goo.gl/…` only) and `cover_image` (one of the photos bundled with the app). Text is trimmed, repeated spaces are collapsed, letters are required and control or text-direction override characters are refused. Unknown fields, including `status`, `owner_id` and `is_showcase`, are rejected with `422`.
- Owners cannot approve or reject listings; no endpoint sets those statuses. Approval belongs to the administrator review of Issue #7. Only `approved` listings with a schedule appear in `GET /trips`.
- Each listing includes `allowed_actions` (`edit`, `submit`, `withdraw`, `archive`, `restore`, `delete`) so the app shows only what the server will accept, and `missing_documents`. Submitting needs the details customers see (older listings may lack a description, booking type or schedule) and every required document; otherwise it returns `409`.
- Showcase listings are read-only for everyone (`409 {"detail": "Showcase listings cannot be changed"}`). Deleting a listing that bookings refer to returns `409` and keeps it; archive it instead.

### Listing documents (Issue #6)

- **Types** are the ones in the schema: `owner_id` (national ID or Iqama), `captain_license`, `boat_license` and `boat_registration`. All four are required before a listing can be submitted (`REQUIRED_DOCUMENT_TYPES` in `app/documents.py`; change that tuple if the team decides otherwise). A document an administrator marked `rejected` or `format_invalid` counts as missing until it is replaced.
- **Upload** with `PUT` and the raw file as the body: `Content-Type` must be `application/pdf`, `image/jpeg` or `image/png`; the optional `X-Document-Name` header holds the original file name, percent-encoded, for display only; `?expiry_date=YYYY-MM-DD` is optional (today to 20 years ahead). Uploading again for the same type replaces the document and starts a new review (earlier review decision cleared).
- **Checks**: the declared type, the file name extension and the file's own bytes must agree. PDF needs `%PDF-` at the start and `%%EOF` near the end; JPEG needs the `FF D8 FF` start and `FF D9` end markers; PNG needs its signature, `IHDR` header and `IEND` end chunk. Empty, truncated, renamed and other files are refused with `415` or `422`. Files over `MAX_DOCUMENT_BYTES` (default 5 MB) are refused with `413`; the body is streamed to disk and stops at the limit, so it is never held in memory.
- **When**: documents can be added, replaced or deleted only while the listing is `draft` or `rejected` and not showcase content (`409` otherwise), the same as editing the listing. A listing under review or approved never changes without a new review: withdraw it, or archive and restore it, first. The status is checked again under a row lock when the upload is saved.
- **Downloads** require the owner's token and are sent with `Content-Disposition: attachment`, `X-Content-Type-Options: nosniff`, `Cache-Control: no-store` and `Content-Security-Policy: sandbox`. There are no public document URLs. Other owners get `404`.
- Owners cannot set a document's `validation_status`; only the administrator review of Issue #7 will. The checks above are format checks. Nothing here is an official government verification.

### Document storage

Files are written to `DOCUMENT_STORAGE_DIR` (default `backend/storage/documents`, ignored by Git), a directory no route serves. Each file is named with a random 32-character key generated by the server; the uploaded file name is never used in a path, and keys read back from the database are checked against that format before use. PostgreSQL stores only the key and metadata (`file_name`, `content_type`, `size_bytes`). On Linux and macOS the directory is created with mode `700` and files with `600`.

Failures are ordered so the database never refers to a missing file: the file is written first, and removed again if the database change fails; a replaced or deleted document's old file is removed after the database change commits. If that last removal fails (for example a locked file on Windows), an unreferenced file is left behind and nothing breaks.

This local-disk storage suits this single-server university prototype. It is not durable or shared: a deployment with several servers or short-lived containers needs shared or object storage, and real use would also need backups, encryption at rest, malware scanning and a retention policy, none of which are implemented.

The trips endpoints are read-only and return no personal data: no owner names, emails, Firebase IDs or passenger details, only the operator's business name. Prices are strings (`"150.00"`) to keep exact decimal values; times are Saudi Arabia local time (`"17:00:00"`) and `duration_minutes` is calculated from them. If PostgreSQL is unreachable they return `503 {"detail": "Service temporarily unavailable"}`.

Interactive API docs are served at `http://127.0.0.1:8000/docs` and the OpenAPI specification at `/openapi.json`.

Errors are always JSON with a `detail` message. Validation errors (`422`) also list each invalid `field` and `message`, without repeating the submitted values. Routers whose endpoints accept input pass `responses=VALIDATION_ERROR_RESPONSES` from `app/errors.py`, so OpenAPI documents this format instead of FastAPI's default. Unexpected errors return `500 {"detail": "Internal server error"}`; the traceback appears only in the server log.

CORS allows `GET`, `POST`, `PUT` and `DELETE` requests (with the `Authorization`, `Content-Type` and `X-Document-Name` headers) from `http://localhost` and `http://127.0.0.1` on any port, so the Flutter web app can call the API during local development. Other origins are rejected. Production origins must be configured explicitly when the app is deployed.

## Authentication and roles

Users sign up and sign in with Firebase Authentication (email and password) in the app. The app sends the Firebase ID token as `Authorization: Bearer <token>`; the API never receives passwords.

- `app/auth.py` verifies the token with the Firebase Admin SDK (signature, expiry, project and issuer). A missing, malformed, expired or forged token returns `401`. Only `FIREBASE_PROJECT_ID` is needed: tokens are checked against Google's public certificates, so no service account key is stored. Until it is set, protected endpoints return `503`.
- The user's identity comes only from the verified token (`uid`, `email`). Roles are stored in PostgreSQL (`users.role`, with `boat_owners` and `administrators`) and read on every request. Roles or other claims sent by the app, or placed inside the token, are ignored.
- `require_role(...)` protects role endpoints. A signed-in user without the right role, or without a profile, gets `403`.
- `POST /me` creates the profile once. Users can only choose `customer` or `boat_owner`; any other role or extra field is rejected with `422`. The full name (and a boat owner's business name) is validated again on the server, independently of the app: 2 to 150 characters, trimmed with repeated spaces collapsed, letters of any script with their accents or diacritics, spaces and the punctuation `' ’ - .`; business names may also contain digits and `, & ( ) /`. Values without letters such as `12345` are refused. Boat owners start as **unverified operators**: `verified_operator` becomes `true` only after an administrator approves one of their listings.
- Administrators are never self-assigned. A team member with database access promotes an existing customer account:

  ```powershell
  python -m app.grant_admin someone@example.com
  ```

  It refuses unknown emails, boat owner accounts and existing administrators.

For local development without a Firebase project, use the Firebase Auth Emulator (needs the Firebase CLI and Java). From the repository root:

```powershell
firebase emulators:start --only auth --project demo-marinego
```

and in `backend/.env`:

```text
FIREBASE_PROJECT_ID=demo-marinego
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
```

The emulator issues unsigned tokens, so the setting is refused unless `APP_ENV=development`. Never set it on a shared or deployed server.

## Test

```powershell
pytest
```

Health tests replace the database dependency with a stub, except one `/health/db` test that uses the real database. Trips and account API tests run against migrated temporary schemas. Authentication tests sign real tokens with a key generated during the test and let the Firebase Admin SDK verify them; only the download of Google's certificates is replaced. `tests/test_auth_emulator.py` runs only when `FIREBASE_AUTH_EMULATOR_HOST` is set and the emulator is running. Schema and migration tests run against the PostgreSQL server in `DATABASE_URL`. Each test creates its own temporary schema and drops it afterwards, so existing data is not touched. Every test also gets its own empty `DOCUMENT_STORAGE_DIR` in pytest's temporary directory, so uploaded test files never reach `backend/storage`. If PostgreSQL is unreachable, these tests are skipped.

## Structure

```text
backend/
├── app/
│   ├── main.py        # Application factory and router registration
│   ├── config.py      # Settings loaded and validated from environment / backend/.env
│   ├── database.py    # PostgreSQL connection and connectivity check
│   ├── errors.py      # JSON error handlers
│   ├── migrations.py  # Migration runner and seed loader (python -m app.migrations)
│   ├── trips.py       # Trip response models and read-only SQL queries
│   ├── auth.py        # Firebase token verification and role checks
│   ├── users.py       # Profile models and SQL for users, boat owners and administrators
│   ├── listings.py    # Owner listing validation, lifecycle rules and SQL
│   ├── documents.py   # Listing document metadata models and SQL
│   ├── document_storage.py # Private file storage and PDF/JPEG/PNG content checks
│   ├── grant_admin.py # Server-side command that grants the administrator role
│   └── routers/
│       ├── health.py  # Health endpoints
│       ├── trips.py   # Trip listing and details endpoints
│       ├── me.py      # Signed-in user's profile
│       ├── owner.py   # Boat owner summary and listing management endpoints
│       ├── documents.py # Listing document upload, download and delete endpoints
│       └── admin.py   # Administrator endpoints
└── tests/
```

## Dependencies

| Package | Purpose | License |
|---|---|---|
| fastapi | Web framework | MIT |
| uvicorn | ASGI server | BSD-3-Clause |
| pydantic-settings | Typed configuration from environment variables | MIT |
| psycopg (v3) | PostgreSQL driver | LGPL-3.0 |
| firebase-admin | Verifies Firebase Authentication ID tokens | Apache-2.0 |
| pytest (dev) | Test runner | MIT |
| httpx (dev) | HTTP client used by FastAPI's `TestClient` | BSD-3-Clause |

All are free and open source. psycopg is LGPL-licensed; it is used unmodified as a library, which LGPL permits, but confirm it is acceptable under university policy.
