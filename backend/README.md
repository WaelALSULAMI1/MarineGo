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
| `GET /trips` | Approved, scheduled trip listings (summary), bookable trips first. Optional filters: `q` (title or marina, up to 100 characters), `marina`, `trip_type`, `booking_type`, `min_price`, `max_price`, `min_capacity` | `200` list, `[]` when none match; `422` for invalid values or `min_price > max_price` |
| `GET /trips/filters` | Marinas, trip types, price range and largest capacity among visible trips, for the browse filters | `200` |
| `GET /trips/{trip_id}` | One visible trip with description, operator name and Google Maps link | `200`; `404` if not visible; `422` for an invalid id |
| `GET /trips/{trip_id}/availability` | Seats left on one departure; optional `?date=YYYY-MM-DD` (default: first bookable day) and `?seats=n` for a price quote | `200`; `404` if not visible; `409` for showcase trips; `422` outside the booking window or for a party larger than the boat |
| `GET /trips/{trip_id}/weather?date=YYYY-MM-DD` | Forecast weather risk from departure to return on that date, with every factor, hourly values, source and freshness | `200` (also when `overall_risk` is `UNKNOWN`, see `status`); `404` if not visible; `422` for a missing date, a past date or one after the booking window |
| `GET /trips/{trip_id}/weather/windows?date=YYYY-MM-DD` | Morning, afternoon and evening forecast risk on that date | as above |
| `GET /me` | Signed-in user's profile and role | `200`; `404` until the profile is created |
| `POST /me` | Create the profile once after sign-up: `full_name`, `role` (`customer` or `boat_owner`) and, for boat owners only, `business_name` | `201`; `409` if it already exists; `422` for invalid data |
| `GET /owner/summary` | Boat owners only: verification status and listing counts by status | `200` |
| `GET /owner/marinas` | Boat owners only: the active registered marinas a listing can use | `200` list |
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
| `GET /admin/summary` | Administrators only: user counts by role, listings pending, approved and rejected, documents awaiting review | `200` |
| `GET /admin/listings` | Administrators only: review queue of submitted listings, oldest waiting first; optional `?status=pending_review\|approved\|rejected` and `?documents=awaiting_review\|rejected\|incomplete\|all_approved` | `200` list; `422` for other values |
| `GET /admin/listings/{listing_id}` | Listing, operator, the four required documents with their checks, latest decision, review history and `approval_blockers` | `200`; `404` for drafts, archived, showcase or unknown listings |
| `GET /admin/listings/{listing_id}/documents/{document_type}` | One document with its checks | `200`; `404` |
| `GET /admin/listings/{listing_id}/documents/{document_type}/file` | The document file, as a private attachment | `200`; `404` (also when the stored file is missing); `409` if the stored file is damaged |
| `POST /admin/listings/{listing_id}/documents/{document_type}/review` | `{"decision": "approved"\|"rejected", "note": …, "expected_version": n}` | `200`; `404`; `409`; `422` |
| `POST /admin/listings/{listing_id}/approve` | `{"expected_version": n}`: `pending_review` → `approved` | `200`; `404`; `409`; `422` |
| `POST /admin/listings/{listing_id}/reject` | `{"reason": …, "expected_version": n}`: `pending_review` → `rejected` | `200`; `404`; `409`; `422` |
| `POST /bookings` | Customers only: `{"trip_id", "departure_date", "seat_count", "booking_type", "request_id"}` books a departure as `pending` | `201`; `200` when the same `request_id` was sent before; `404`; `409` unavailable, not bookable or wrong type; `422`; `503` if the departure stays locked |
| `GET /bookings` | Customers only: their own bookings, latest departure first | `200` list |
| `GET /bookings/{booking_id}` | One of the customer's bookings | `200`; `404` (also for other customers' bookings) |
| `POST /bookings/{booking_id}/cancel` | Cancels an upcoming `pending` or `confirmed` booking and releases its seats; repeating it changes nothing | `200`; `404`; `409` once departed or completed |

### Boat owner listings (Issue #6)

- Every owner endpoint loads the owner from the verified token and PostgreSQL, and every query is limited to that owner's `owner_id`. Another owner's listing is reported as `404`, the same as a listing that does not exist, so IDs cannot be probed.
- The request body for create and edit is the same: `title`, `description`, `trip_type`, `booking_type` (`shared`: price per seat, `full_charter`: price for the whole boat), `price_sar` (string or number, more than 0, at most 100000, two decimals), `capacity` (integer 1–500), `marina_id` (an active marina from `GET /owner/marinas`; any other ID is refused with `422` and `"Choose one of the registered marinas"`), `start_time` and `end_time` (`"HH:MM"`, Saudi Arabia local time, same day, 30 minutes to 12 hours), plus optional `title_en`, `description_en`, `boat_details` and `cover_image` (one of the photos bundled with the app). The marina's names and Google Maps link come from the marina registry; owners cannot type a marina. Text is trimmed, repeated spaces are collapsed, letters are required and control or text-direction override characters are refused. Unknown fields, including `status`, `owner_id` and `is_showcase`, are rejected with `422`.
- `GET /owner/marinas` lists the active registered marinas (`id`, `name`, `name_en`, `maps_url`) for the listing form. A listing created before the registry, whose marina matched no registered marina, keeps its typed marina with `marina_id: null` and cannot be submitted until a registered marina is chosen; saving one replaces the typed text.
- Owners cannot approve or reject listings; no endpoint sets those statuses. Approval belongs to the administrator review of Issue #7. Only `approved` listings with a schedule appear in `GET /trips`.
- Each listing includes `allowed_actions` (`edit`, `submit`, `withdraw`, `archive`, `restore`, `delete`) so the app shows only what the server will accept, and `missing_documents`. Submitting needs the details customers see (older listings may lack a description, booking type or schedule) and every required document; otherwise it returns `409`.
- Showcase listings are read-only for everyone (`409 {"detail": "Showcase listings cannot be changed"}`). Deleting a listing that bookings refer to returns `409` and keeps it; archive it instead.

### Listing documents (Issue #6)

- **Types** are the ones in the schema: `owner_id` (national ID or Iqama), `captain_license`, `boat_license` and `boat_registration`. All four are required before a listing can be submitted (`REQUIRED_DOCUMENT_TYPES` in `app/documents.py`; change that tuple if the team decides otherwise). A document an administrator marked `rejected` or `format_invalid` counts as missing until it is replaced.
- **Upload** with `PUT` and the raw file as the body: `Content-Type` must be `application/pdf`, `image/jpeg` or `image/png`; the optional `X-Document-Name` header holds the original file name, percent-encoded, for display only; `?expiry_date=YYYY-MM-DD` is optional (today to 20 years ahead). Uploading again for the same type replaces the document and starts a new review (earlier review decision cleared).
- **Checks**: the declared type, the file name extension and the file's own bytes must agree. PDF needs `%PDF-` at the start and `%%EOF` near the end; JPEG needs the `FF D8 FF` start and `FF D9` end markers; PNG needs its signature, `IHDR` header and `IEND` end chunk. Empty, truncated, renamed and other files are refused with `415` or `422`. Files over `MAX_DOCUMENT_BYTES` (default 5 MB) are refused with `413`; the body is streamed to disk and stops at the limit, so it is never held in memory.
- **When**: documents can be added, replaced or deleted only while the listing is `draft` or `rejected` and not showcase content (`409` otherwise), the same as editing the listing. A listing under review or approved never changes without a new review: withdraw it, or archive and restore it, first. The status is checked again under a row lock when the upload is saved.
- **Downloads** require the owner's token and are sent with `Content-Disposition: attachment`, `X-Content-Type-Options: nosniff`, `Cache-Control: no-store` and `Content-Security-Policy: sandbox`. There are no public document URLs. Other owners get `404`.
- Owners cannot set a document's `validation_status`; only the administrator review below can. The checks above are format checks. Nothing here is an official government verification.
- Owners see the administrator's `review_note` on each document, and the listing's `review_decision`, `review_note` (the rejection reason) and `reviewed_at`. The reviewer's identity is not shown to owners.

### Administrator review (Issue #7)

Administrators review submitted listings by hand in `app/admin_review.py`. Nothing is checked with a government authority and no OCR is used; an approval means **administratively approved**, never "verified" or "authentic".

- **Visible listings**: `pending_review`, `approved` and `rejected`, excluding showcase content. Drafts and archived listings, and their documents, stay private to the owner (`404`).
- **Rule-based checks** (recomputed on every request, shown per document as `checks` and summarised in `format_checks`):
  - `file_present`: the stored file exists; `file_type`: its signature still matches the stored content type (catches damaged files); `file_size`: it has the uploaded size and is within `MAX_DOCUMENT_BYTES`.
  - `expiry_date`: `expired` fails; `expiring_soon` (within `DOCUMENT_EXPIRY_WARNING_DAYS`, default 30, a project choice) and `not_provided` are warnings for the reviewer. No document type requires an expiry date because no project document defines one; add types to `EXPIRY_REQUIRED_TYPES` once the team decides.
  - ID and licence numbers are not entered or stored anywhere, and their formats are not specified, so no number format is checked.
- **Document decisions**: only while the listing is `pending_review`. A rejection needs a `note` (5–1000 characters with letters), which the owner sees. An approval is refused (`409`) while any check fails. Sending the same decision again changes nothing.
- **Listing approval** needs every required document uploaded, administratively approved and without a failing check; `approval_blockers` lists what is still missing. The listing then appears in `GET /trips`. **Rejection** needs a `reason` the owner sees; the owner edits the listing or replaces the rejected documents and submits it again. Replacing a document clears its decision and note (Issue #6 behaviour); approved documents that were not replaced keep their approval.
- **Concurrency**: every decision locks the listing row in a transaction, as the owner's document changes do, and is checked again under the lock. `documents.version` and `trip_listings.version` increase on every change (database trigger); a decision with an older `expected_version` returns `409`, so a decision taken on an outdated screen, or on a document that was replaced since, never applies.
- **Audit**: the reviewer (`reviewed_by_admin_id`) and time (`reviewed_at`, database clock) are stored on the document or listing, and every decision is added to `review_events`, which keeps earlier decisions after a document is replaced or a listing is reviewed again. Clients cannot send a reviewer or a time (`422`).
- **Downloads** use the same private headers as the owner download. Owners, other owners and customers get `403` on every `/admin` route.

### Trip search and booking (Issue #8)

- **Search** happens in PostgreSQL. Each filter adds a fixed SQL condition and only its value is sent as a parameter; the text search uses `strpos` instead of `LIKE`, so `%` and `_` match literally. Only approved listings with a schedule are returned; showcase trips stay visible for development but come last and have `is_bookable: false`.
- **Availability policy** (`app/bookings.py`): a listing's `start_time`/`end_time` is a daily schedule in Saudi time (UTC+03:00, no daylight saving). Every day from tomorrow (Saudi date) to 60 days ahead has one departure at `start_time`; a booking is for one of those departures. Bookable means approved, scheduled, not showcase and with a `booking_type`.
- **Strategy pattern** (`app/booking_strategies.py`): `SharedSeatBookingStrategy` and `FullCharterBookingStrategy` own the rules that differ: party size, price (seats × price, or the boat price) and whether a departure can take the booking given what is already reserved. The booking service picks the strategy from the listing's booking type and never branches on the type itself.
- **Price and status** are set by the server. The request model forbids extra fields, so a client cannot send a price, status, user or payment state (`422`). The unit and total price are stored on the booking.
- **Lifecycle and payment**: a new booking is `pending`. It holds its seats at once but is neither paid nor confirmed; no payment is taken or recorded. Simulated payment protection (Issue #11) will move it to `confirmed` once its passenger details (Issue #9) are complete; saving passenger details never changes the status. Customers can cancel `pending` and `confirmed` bookings until departure. Every status except `cancelled` holds seats.
- **Repeated requests**: the app sends a `request_id` (UUID) per booking attempt and reuses it on retries. A request with a known `request_id` returns the first booking (`200`) instead of booking again; reusing it for a different booking returns `409`. The unique constraint `(user_id, request_id)` backs this up when copies arrive at the same moment.
- **Concurrency**: booking and cancelling run in one READ COMMITTED transaction that first locks the listing row (`SELECT … FOR NO KEY UPDATE`, `lock_timeout` 5 s), then reads what is reserved and inserts. Bookings for one listing are therefore checked one at a time, and each sees every booking committed before it. Each transaction locks only the listing and then its own booking row, always in that order, so they cannot deadlock. The `bookings_enforce_capacity` trigger repeats the capacity, charter and booking-type checks inside the insert, so the database refuses an oversold departure even without this code. `tests/test_bookings.py` races 8 independent PostgreSQL connections, and 8 HTTP clients, against the same departure.
- Owners and administrators get `403` on `/bookings`; another customer's booking is reported as `404`.

### Passenger details (Issue #9)

| Route | Who | What |
|---|---|---|
| `GET /bookings/{id}/passengers` | The booking's customer | Saved passengers, `seat_count`, `submitted`, `remaining`, `complete`, `can_edit` and the list `version` |
| `PUT /bookings/{id}/passengers` | The booking's customer | Replaces the whole list: `{"expected_version": n, "passengers": [{"id"?, "full_name", "id_number"}]}` |
| `GET /owner/listings/{id}/manifest` | The listing's boat owner | Read-only passenger list of upcoming departures, booking by booking |

- **Who enters the details**: only the customer who made the booking (no passenger accounts or shareable edit links). For a shared trip that is the details for the seats they reserved, their own included; for a full charter the whole group. `submitted_by_user_id` records the booking holder. Booking responses also carry `passengers_submitted` and `can_edit_passengers`.
- **What is collected**: a full name (the profile name rules) and an ID number. The prototype accepts only fictional IDs, `DEMO` followed by 1–16 letters or digits (stored upper case without spaces), so a real national ID, iqama or passport number is refused. No documents, birth dates or addresses are collected. Error messages never repeat the submitted values, and nothing is logged.
- **Rules**: the list may be partial and completed later, but never longer than the booking's `seat_count` (`422`); the seat count, type and status are read from the database. An `id` that is not a passenger of this booking, duplicate IDs and any extra field are `422`. The list can change only while the booking is `pending` or `confirmed` and has not departed (`409`); the customer can still read it afterwards. Saving never changes seats, price or status.
- **Concurrency**: a save locks the booking row (`FOR NO KEY UPDATE`, the lock the passenger-limit trigger and a cancellation also take) and compares `expected_version` with `bookings.passengers_version`, then increases it. A save from an outdated copy returns `409` instead of overwriting another device's change, and a list cannot change while its booking is being cancelled. Every save is one transaction: a refused entry undoes the whole save.
- **Owner manifest**: only for the owner's own listings (`404` otherwise). Departures from today (Saudi date) onward, cancelled bookings left out. Each booking shows its number, type, status, seats, how many passengers were added and their names with only the last 4 characters of the ID; never the customer's account, email or payment. Missing passengers are counted, not filled in.
- **Administrators** have no passenger endpoints (`403`). Public `/trips` responses never include passengers.

### Trip weather (Issue #10, Phase A)

Decision support only: a forecast-based risk category, never a safety guarantee, sailing permission or check of official warnings. It does not change, cancel or block bookings or listings.

- **Flow**: route → `WeatherAssessmentService` (`app/weather.py`) → `WeatherProvider` interface (`app/weather_provider.py`) → `OpenMeteoWeatherAdapter` (`app/open_meteo.py`). The adapter (Adapter pattern) is the only code that knows Open-Meteo's request parameters and JSON; it returns provider-independent hourly values in km/h, m, s, mm and degrees with UTC times. Null, negative, non-numeric and misaligned values, or values in an unexpected unit, become `null`, never `0`. The future trip concierge must call the same service.
- **Open-Meteo**: Marine API `wave_height`, `wave_direction`, `wave_period`; Forecast API `wind_speed_10m`, `wind_gusts_10m` (preceding-hour maximum), `wind_direction_10m`, `precipitation` (preceding-hour total), `visibility`. Both use `cell_selection=sea` and `WEATHER_FORECAST_DAYS` days (default 7; the Marine API allows at most 8). Each API's grid cell and its distance from the marina are returned. Timeouts `WEATHER_HTTP_TIMEOUT_SECONDS` (default 8 s), two attempts per API, and only network errors and `5xx` are retried. HTTPS uses the operating system's certificate store. Data are CC BY 4.0: show `source_attribution` ("Weather data by Open-Meteo.com", linking to https://open-meteo.com/) wherever the data appear. The free API is non-commercial only (under 10,000 calls a day); a commercial deployment needs an Open-Meteo subscription.
- **Locations** (migration 0009): the listing's `marina_id` selects a registered marina, and the marina's `zone_key` its weather zone (Obhur or South Corniche). Each zone is forecast from the verified pin of its reference marina ([docs/marina-locations.md](../docs/marina-locations.md)), so every marina in a zone shares one cached forecast. `forecast_location.basis` is `exact_marina` when the departure marina is the reference point and `nearby_marina` otherwise (`approximate: true`, with `distance_from_reference_km` when the marina's own pin is verified). Listings without a registered marina, and zones without a reference point, get `status: LOCATION_UNAVAILABLE`; typed marina text is never matched. The forecast describes the area near the reference point, not the whole route.
- **Interval**: the departure is the listing's `start_time` on the requested date and the return its `end_time` (Saudi time). Every forecast hour from the departure hour through the return hour is assessed, and the most adverse value of each variable decides. Dates from today to the end of the booking window are accepted; a date beyond the forecast returns `FORECAST_UNAVAILABLE`, and partial coverage gives `UNKNOWN` unless a factor is already high risk.
- **Risk engine** (`app/marine_risk.py`): `LOWER_RISK`, `CAUTION`, `HIGH_RISK`, `UNKNOWN`. Thresholds are in `RiskThresholds`, documented in the module: wind 20/39 km/h, gusts 29/50 km/h, waves 1.0/2.0 m, rain 2.5/7.6 mm per hour, visibility below 5,000/1,000 m (caution/high). They are project choices based on the Beaufort, WMO sea-state and AMS rain scales, not Saudi regulations. Missing wind, gust or wave data gives `UNKNOWN`; missing rain or visibility allows at best `CAUTION`; a known high-risk value is kept whatever else is missing.
- **Time windows**: morning 05:00–12:00, afternoon 12:00–17:00, evening 17:00–24:00 Saudi time on the requested date, each assessed on its own hours. `relatively_lower_risk` marks the least risky windows only when they differ. They are weather insights, not other departure times or availability.
- **Cache-aside** (migration 0008, `weather_forecasts`): one row per weather zone, shared by every trip from a marina in that zone. A request uses the cached copy while it is younger than `WEATHER_CACHE_TTL_MINUTES` (default 180) and covers the trip's hours (or a new download could not cover them either); otherwise it downloads, stores and uses a new forecast. There is no scheduler or background refresh, and a re-download does not mean the provider issued a newer forecast (Open-Meteo does not report model run times). Concurrent requests for the same location wait for one download (a per-process lock, not held in a database transaction; each worker process downloads at most once per TTL). Rows whose forecast ended more than a day ago are deleted on the next save.
- **Failures**: if Open-Meteo fails, a cached forecast up to 24 hours old is used with `stale: true`, its original `retrieved_at` and a `STALE_FORECAST` limitation; otherwise `status: WEATHER_UNAVAILABLE`, `overall_risk: UNKNOWN`, `retryable: true`.
- Responses give UTC times, stable `code`s with English `message`s (for the app to translate) and no owner, customer or passenger data.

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

- **Local administrator test account.** Never commit its password, and only promote an account the team agreed on:
  1. In the app, sign up with a new email as a **customer** (with the emulator, any test address works; with the real Firebase project, use a team-controlled address and a strong password kept outside Git).
  2. With `backend/.env` pointing at your local database, run `python -m app.grant_admin that-email@example.com` from `backend/` (with the virtual environment active).
  3. Sign out and in again, or reload the account screen; the app then opens the review dashboard.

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

Health tests replace the database dependency with a stub, except one `/health/db` test that uses the real database. Weather tests never call Open-Meteo: the adapter is tested with `httpx.MockTransport` and the service with a fake provider and clock. Trips and account API tests run against migrated temporary schemas. Authentication tests sign real tokens with a key generated during the test and let the Firebase Admin SDK verify them; only the download of Google's certificates is replaced. `tests/test_auth_emulator.py` runs only when `FIREBASE_AUTH_EMULATOR_HOST` is set and the emulator is running. Schema and migration tests run against the PostgreSQL server in `DATABASE_URL`. Each test creates its own temporary schema and drops it afterwards, so existing data is not touched. Every test also gets its own empty `DOCUMENT_STORAGE_DIR` in pytest's temporary directory, so uploaded test files never reach `backend/storage`. If PostgreSQL is unreachable, these tests are skipped.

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
│   ├── admin_review.py # Administrator review: document checks, queue, decisions and history
│   ├── booking_strategies.py # Shared-seat and full-charter booking rules (Strategy pattern)
│   ├── bookings.py    # Availability policy, booking transactions, history and cancellation
│   ├── passengers.py  # Passenger details of a booking and the owner's passenger manifest
│   ├── document_storage.py # Private file storage and PDF/JPEG/PNG content checks
│   ├── weather_provider.py # Provider-independent forecast models and the WeatherProvider interface
│   ├── open_meteo.py  # Open-Meteo adapter (Adapter pattern)
│   ├── marine_risk.py # Deterministic weather risk engine, thresholds and time-of-day windows
│   ├── marinas.py     # Marina registry: the departure marinas owners can choose
│   ├── weather.py     # Weather assessment service, forecast cache and marina weather zones
│   ├── grant_admin.py # Server-side command that grants the administrator role
│   └── routers/
│       ├── health.py  # Health endpoints
│       ├── trips.py   # Trip search, details, filter options, availability and weather endpoints
│       ├── me.py      # Signed-in user's profile
│       ├── owner.py   # Boat owner summary and listing management endpoints
│       ├── documents.py # Listing document upload, download and delete endpoints
│       ├── admin.py   # Administrator dashboard, review queue and decision endpoints
│       └── bookings.py # Customer booking and passenger detail endpoints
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
| httpx | HTTP client for the Open-Meteo weather APIs; also used by FastAPI's `TestClient` | BSD-3-Clause |
| pytest (dev) | Test runner | MIT |

All are free and open source. psycopg is LGPL-licensed; it is used unmodified as a library, which LGPL permits, but confirm it is acceptable under university policy.
