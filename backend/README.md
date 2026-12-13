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

The weather risk comes from the local AI service. Start it in a separate terminal with the machine-learning environment (CUDA PyTorch, transformers, peft, bitsandbytes and the cached Qwen3-8B weights; none of them are in this repository). It loads the model once (about 25 s, about 7 GB of GPU memory):

```powershell
<ml-venv>\Scripts\python ..\ml\marine_ai_service.py --adapter <path-to>\adapters\qlora-v2
```

**Antivirus that scans HTTPS.** If every signed-in request returns `503` while `GET /trips` works, the backend probably cannot download Google's token-signing keys. Antivirus software such as Avast can replace the certificates of HTTPS sites with its own; Windows trusts that certificate, but Python's `requests`, which Firebase uses, trusts only its own list. The weather client is not affected, because it uses the Windows list. Certificate checking must stay on. Instead, give this process Python's list plus the one antivirus root that Windows already trusts (from `backend`; `*.pem` is ignored by Git):

```powershell
# Check first: the fingerprint must be the one of the antivirus program's own root certificate.
Get-ChildItem Cert:\LocalMachine\Root | Where-Object Subject -like '*Avast Web/Mail Shield Root*' | Format-List Subject, Thumbprint
.\.venv\Scripts\python.exe -c "import certifi,ssl,pathlib; a=[d for d,e,t in ssl.enum_certificates('ROOT') if b'Avast Web/Mail Shield Root' in d]; pathlib.Path('local-ca.pem').write_text(pathlib.Path(certifi.where()).read_text(encoding='utf-8')+ssl.DER_cert_to_PEM_cert(a[0]),encoding='utf-8')"
$env:REQUESTS_CA_BUNDLE = "$PWD\local-ca.pem"   # in every new window, before starting the backend
```

Create the file again if the antivirus program is reinstalled. Without such a program, none of this is needed.

| Endpoint | Purpose | Success |
|---|---|---|
| `GET /health` | Service is running | `200 {"status": "ok"}` |
| `GET /health/db` | PostgreSQL connection works | `200 {"status": "ok", "database": "connected"}`, otherwise `503` |
| `GET /trips` | Published, scheduled trip listings whose verification requirements still hold (summary), bookable trips first. Optional filters: `q` (title or marina, up to 100 characters), `marina`, `trip_type`, `booking_type`, `min_price`, `max_price`, `min_capacity` | `200` list, `[]` when none match; `422` for invalid values or `min_price > max_price` |
| `GET /trips/filters` | Marinas, trip types, price range and largest capacity among visible trips, for the browse filters | `200` |
| `GET /trips/{trip_id}` | One visible trip with description, amenities on board, operator name and Google Maps link | `200`; `404` if not visible; `422` for an invalid id |
| `GET /trips/{trip_id}/availability` | Seats left on one departure; optional `?date=YYYY-MM-DD` (default: first bookable day) and `?seats=n` for a price quote | `200`; `404` if not visible; `409` for showcase trips; `422` outside the booking window or for a party larger than the boat |
| `GET /trips/{trip_id}/weather?date=YYYY-MM-DD&language=en\|ar&recommendation=true\|false` | Hourly forecast from departure to return on that date (default: the first bookable day), the experimental AI risk level and, unless `recommendation=false` (an answer in well under a second), the AI recommendation; source and freshness | `200` (also when `overall_risk` is `UNKNOWN`, see `status`); `404` if not visible; `422` for a past date, one after the booking window or another language |
| `GET /me` | Signed-in user's profile and role | `200`; `404` until the profile is created |
| `POST /me` | Create the profile once after sign-up: `full_name`, `role` (`customer` or `boat_owner`) and, for boat owners only, `business_name` | `201`; `409` if it already exists; `422` for invalid data |
| `GET /me/notifications` | Any signed-in user: their latest 50 notifications, newest first, and `unread_count` | `200`; `403` without a profile |
| `POST /me/notifications/{notification_id}/read` / `POST /me/notifications/read-all` | Mark one, or all, of the user's own notifications as read; returns the updated list | `200`; `404` for another user's notification |
| `GET /owner/summary` | Boat owners only: `verification_status` (`unverified`, `pending`, `verified`, `expired`, `rejected` or `suspended`) and listing counts by status | `200` |
| `GET /owner/marinas` | Boat owners only: the active registered marinas a listing can use | `200` list |
| `GET /owner/documents` | Every version of the owner's identity, boat and captain documents, newest first, with review results | `200` list |
| `PUT /owner/documents/owner_id` | Upload the identity document; the request body is the file. It waits for an administrator | `201` new version, `200` replaced a waiting one; `413`; `415`; `422`; `503` |
| `GET /owner/documents/{document_id}/file` | Download one of the owner's documents as an attachment | `200`; `404` |
| `DELETE /owner/documents/{document_id}` | Withdraw a version still waiting for review | `204`; `404` |
| `GET /owner/boats` / `POST /owner/boats` | The owner's boats with their verification status / register a boat (`name`, `registration_number`, `capacity`, optional `details`) | `200` list / `201`; `409` duplicate registration number; `422` |
| `PUT /owner/boats/{boat_id}` | Edit a boat; a new name, registration number or capacity sends it back to review | `200`; `404`; `409` for a duplicate registration number or a capacity below the seats booked on an upcoming trip with this boat; `422` |
| `POST /owner/boats/{boat_id}/archive` | Hide a boat from new trips | `204`; `404`; `409` while a published trip or an upcoming booking uses it |
| `PUT /owner/boats/{boat_id}/documents/{boat_license\|boat_registration}` | Upload a boat document | as the identity upload; `404` for other owners' boats |
| `GET /owner/captains` / `POST /owner/captains` | The owner's captains / register one: `{"is_owner": true}` or `{"full_name": …}` | `200` list / `201`; `409`; `422` |
| `PUT /owner/captains/{captain_id}/license` | Upload a captain license | as the identity upload |
| `POST /owner/captains/{captain_id}/archive` | Hide a captain from new trips | `204`; `404`; `409` while a published trip or an upcoming booking uses them |
| `GET /owner/listings` | Boat owners only: the owner's own listings in every status, newest change first | `200` list |
| `POST /owner/listings` | Create a listing as a private `draft` | `201`; `422` for invalid data or another owner's boat or captain |
| `GET /owner/listings/{listing_id}` | One of the owner's listings, with `publish_blockers` | `200`; `404` if it does not exist or belongs to someone else |
| `PUT /owner/listings/{listing_id}` | Edit a `draft` | `200`; `404`; `409` in other statuses, or for a change that upcoming bookings do not allow (see below); `422` |
| `POST /owner/listings/{listing_id}/publish` | `draft` → `published` at once when the eligibility rule holds | `200`; `404`; `409` with `blockers` |
| `POST /owner/listings/{listing_id}/unpublish` | `published` → `draft` | `200`; `404`; `409` |
| `POST /owner/listings/{listing_id}/archive` | `draft` or `published` → `archived` | `200`; `404`; `409` |
| `POST /owner/listings/{listing_id}/restore` | `archived` → `draft` | `200`; `404`; `409` |
| `DELETE /owner/listings/{listing_id}` | Permanently delete a `draft` without bookings | `204`; `404`; `409` |
| `GET /admin/summary` | Administrators only: users by role, verification requests, verified and suspended owners, boats, boats awaiting approval, published and suspended listings | `200` |
| `GET /admin/verification-requests` | New identity documents, boats, boat documents, captain licenses and renewals waiting for a decision, oldest first | `200` list |
| `GET /admin/documents/{document_id}` / `.../file` | One document with its checks / its file as a private attachment | `200`; `404`; `409` if the stored file is damaged |
| `POST /admin/documents/{document_id}/review` | `{"decision": "approved"\|"rejected"\|"revoked", "note": …, "expected_version": n}` | `200`; `404`; `409`; `422` |
| `GET /admin/owners` / `GET /admin/owners/{owner_id}` | Owners with their verification status (optional `?status=`) / one owner's boats, captains, documents and decision history | `200`; `404` |
| `POST /admin/owners/{owner_id}/suspend` / `.../restore` | `{"reason": …}` / no body | `200`; `404`; `409`; `422` |
| `GET /admin/boats` | Registered boats with their status (optional `?status=`) | `200` list |
| `POST /admin/boats/{boat_id}/review` | `{"decision": "approved"\|"rejected", "note": …, "expected_version": n}` on the name, registration number and capacity | `200`; `404`; `409`; `422` |
| `POST /admin/boats/{boat_id}/suspend` / `.../restore` | `{"reason": …}` / no body | `200`; `404`; `409`; `422` |
| `GET /admin/listings` / `GET /admin/listings/{listing_id}` | Owners' listings for moderation (optional `?status=`), with what blocks each / one listing with its owner, boat, captain, history and pre-0010 documents | `200`; `404` |
| `POST /admin/listings/{listing_id}/suspend` / `.../restore` | `published` → `suspended` with `{"reason": …}` / back to `published` once eligible | `200`; `404`; `409`; `422` |
| `POST /bookings` | Customers only: `{"trip_id", "departure_date", "seat_count", "booking_type", "request_id"}` books a departure as `pending` | `201`; `200` when the same `request_id` was sent before; `404`; `409` unavailable, not bookable or wrong type; `422`; `503` if the departure stays locked |
| `GET /bookings` | Customers only: their own bookings, latest departure first | `200` list |
| `GET /bookings/{booking_id}` | One of the customer's bookings | `200`; `404` (also for other customers' bookings) |
| `POST /bookings/{booking_id}/cancel` | Cancels an upcoming `pending` or `confirmed` booking and releases its seats; repeating it changes nothing | `200`; `404`; `409` once departed or completed |
| `POST /bookings/{booking_id}/rating` | Customers only: `{"rating": 1-5}` for their own `completed` booking, once | `201`; `404`; `409` if not completed or already rated; `422` |

Passenger details, simulated payment and the owner's booking actions are listed in their sections below.

### Boat owner listings (Issues #6 and #11)

- Every owner endpoint loads the owner from the verified token and PostgreSQL, and every query is limited to that owner's `owner_id`. Another owner's listing, boat, captain or document is reported as `404`, the same as one that does not exist, so IDs cannot be probed.
- The request body for create and edit is the same: `title`, `description`, `trip_type`, `booking_type` (`shared`: price per seat, `full_charter`: price for the whole boat), `price_sar` (string or number, more than 0, at most 100000, two decimals), `capacity` (integer 1–500), `marina_id` (an active marina from `GET /owner/marinas`; any other ID is refused with `422` and `"Choose one of the registered marinas"`), `start_time` and `end_time` (`"HH:MM"`, Saudi Arabia local time, same day, 30 minutes to 12 hours), plus optional `boat_id` and `captain_id` (the owner's own, not archived), `amenities` (a list of `meals`, `drinks`, `snacks`, `fishing_equipment`, `snorkeling_equipment`, `shaded_seating`, `toilet`, `audio_system`; repeats are dropped; it never changes the price), `boat_details` and `cover_image` (one of the photos bundled with the app). Each listing has one `title` and one `description`, written in Arabic, English or both; the separate English fields were removed in migration 0011. Text is trimmed, repeated spaces are collapsed, letters are required and control or text-direction override characters are refused. Unknown fields, including `status`, `owner_id` and `is_showcase`, are rejected with `422`.
- A listing created before the marina registry whose marina matched no registered marina keeps its typed marina with `marina_id: null`; saving it with a registered marina replaces the typed text.
- **Publishing** (`app/eligibility.py`, one rule for publishing, public search, availability and booking): the owner is verified and not suspended, the boat is verified (its details approved and its license and registration approved and not expired) and not suspended or archived, the listing's capacity fits the boat, the captain's license is approved and not expired, a registered marina is chosen and the description, booking type and schedule are set. `publish_blockers` lists the codes of what is missing; `POST .../publish` checks the rule under a lock and either publishes at once or returns `409` with `blockers`. There is no per-listing administrator approval.
- Customers see and can book only published listings whose rule still holds: if a document expires or is revoked, or an owner, boat or listing is suspended, the listing disappears from `GET /trips` and new bookings return `404`; existing bookings are kept. Showcase listings stay visible as display content and are never bookable.
- **Edits while bookings exist** (`app/listings.py`, Issue #14): while upcoming bookings still hold seats (not cancelled, not an expired unpaid hold, not departed), an edit cannot change the `start_time`, `end_time`, `booking_type`, `trip_type`, `marina_id`, `boat_id` or `captain_id`, remove an amenity, or lower the `capacity` below the seats booked on any departure: `409` *"This trip has upcoming bookings: …"*. Price, text, photo and added amenities are allowed; a booking keeps the price, departure and trip end it was made with. The check runs on every edit, so unpublishing, editing and publishing again cannot get round it, and it takes the listing row lock that bookings take, so no booking can be made between the check and the change. The same rule covers the boat and the captain themselves: while upcoming bookings use them they cannot be archived, and the boat's capacity cannot drop below the seats booked on one of its trips (`409`). These checks lock the boat or captain row and then its listings, the order administrator decisions use, so they are safe against a booking made at the same moment. To replace a boat or captain for booked trips, the owner cancels those bookings (full refund, the customer is told why).
- Each listing includes `allowed_actions` (`edit`, `publish`, `unpublish`, `archive`, `restore`, `delete`). Only drafts can be edited; unpublish a listing first. A listing suspended by an administrator shows `moderation_note` and offers no actions until restored.
- Showcase listings are read-only for everyone (`409 {"detail": "Showcase listings cannot be changed"}`). Deleting a listing that bookings refer to returns `409` and keeps it; archive it instead.

### Verification documents (Issue #11)

- **Who owns them**: the identity document (`owner_id`, national ID or Iqama) belongs to the owner account, `boat_license` and `boat_registration` to a registered boat, `captain_license` to a captain (the owner can register themselves with `{"is_owner": true}`). Each is uploaded once and reused by every trip.
- **Versions**: every upload is a new version waiting for an administrator; uploading again while one is waiting replaces that waiting version. An approved version is never overwritten: it stays in force until a newer version is approved (it then becomes `superseded`), so a renewal that is still waiting or is rejected does not remove it. An expired or `revoked` version no longer counts. Every version and decision is kept.
- **Boats**: a new boat waits for an administrator to approve its name, registration number and capacity. Changing any of these starts a new review of that boat only; other details do not.
- **Upload** with `PUT` and the raw file as the body: `Content-Type` must be `application/pdf`, `image/jpeg` or `image/png`; the optional `X-Document-Name` header holds the original file name, percent-encoded, for display only; `?expiry_date=YYYY-MM-DD` is optional (today to 20 years ahead).
- **Checks**: the declared type, the file name extension and the file's own bytes must agree. PDF needs `%PDF-` at the start and `%%EOF` near the end; JPEG needs the `FF D8 FF` start and `FF D9` end markers; PNG needs its signature, `IHDR` header and `IEND` end chunk. Empty, truncated, renamed and other files are refused with `415` or `422`. Files over `MAX_DOCUMENT_BYTES` (default 5 MB) are refused with `413`; the body is streamed to disk and stops at the limit, so it is never held in memory.
- **Downloads** require the owner's token and are sent with `Content-Disposition: attachment`, `X-Content-Type-Options: nosniff`, `Cache-Control: no-store` and `Content-Security-Policy: sandbox`. There are no public document URLs.
- Documents uploaded per listing before migration 0010 stay attached to that listing as history (administrators see them in the listing detail); they never count towards verification. Verification is MarineGo's own check, not an official government verification.

### Administrator verification and moderation (Issue #11)

Administrators verify owners, boats, captains and documents by hand in `app/admin_review.py`, and moderate published listings. Nothing is checked with a government authority and no OCR is used.

- **Verification requests**: one entry per document version or boat waiting for a decision, oldest first, with `is_renewal` when an earlier version was approved.
- **Rule-based checks** (recomputed on every request, shown per document as `checks` and summarised in `format_checks`):
  - `file_present`: the stored file exists; `file_type`: its signature still matches the stored content type (catches damaged files); `file_size`: it has the uploaded size and is within `MAX_DOCUMENT_BYTES`.
  - `expiry_date`: `expired` fails; `expiring_soon` (within `DOCUMENT_EXPIRY_WARNING_DAYS`, default 30, a project choice) and `not_provided` are warnings for the reviewer. No document type requires an expiry date because no project document defines one; add types to `EXPIRY_REQUIRED_TYPES` once the team decides.
- **Decisions**: approve or reject a waiting version, or revoke an approved one; approve or reject a boat's details. Anything but an approval needs a `note` (5–1000 characters with letters), which the owner sees. An approval is refused (`409`) while a check fails. Sending the same decision again changes nothing.
- **Suspensions**: an owner or a boat can be suspended with a `reason`, and a published listing suspended for moderation. Their listings disappear from customers and cannot be booked; nothing is deleted and existing bookings are kept. Restoring a listing is refused (`409`) while its requirements are not met.
- **Concurrency**: every decision locks the rows it changes, and decisions that affect bookability also lock the affected listings, as bookings do, so a booking in progress either completes first or sees the decision. `version` columns increase on every change (database trigger); a decision with an older `expected_version` returns `409`.
- **Audit**: every decision is added to `review_events` (owner, boat, document or listing, reviewer and database time), which is never changed. Clients cannot send a reviewer or a time (`422`). Owners, other owners and customers get `403` on every `/admin` route.

### Trip search and booking (Issue #8)

- **Search** happens in PostgreSQL. Each filter adds a fixed SQL condition and only its value is sent as a parameter; the text search uses `strpos` instead of `LIKE`, so `%` and `_` match literally. Only published listings with a schedule whose verification requirements still hold are returned; showcase trips stay visible for development but come last and have `is_bookable: false`.
- **Availability policy** (`app/bookings.py`): a listing's `start_time`/`end_time` is a daily schedule in Saudi time (UTC+03:00, no daylight saving). Every day from tomorrow (Saudi date) to 60 days ahead has one departure at `start_time`; a booking is for one of those departures. Bookable means visible as above, not showcase and with a `booking_type`; the booking checks it again after taking the listing lock.
- **Strategy pattern** (`app/booking_strategies.py`): `SharedSeatBookingStrategy` and `FullCharterBookingStrategy` own the rules that differ: party size, price (seats × price, or the boat price) and whether a departure can take the booking given what is already reserved. The booking service picks the strategy from the listing's booking type and never branches on the type itself.
- **Price and status** are set by the server. The request model forbids extra fields, so a client cannot send a price, status, user or payment state (`422`). The unit and total price are stored on the booking.
- **Lifecycle and payment**: a new booking is `pending`: it holds its seats at once and gets a `pending` simulated payment. Paying (Issue #11, below) confirms it once its passenger details (Issue #9) are complete; saving passenger details never changes the status. Customers can cancel `pending` and `confirmed` bookings until departure. Every status except `cancelled` holds seats, but an unpaid booking only for its hold time (next point).
- **Unpaid hold** (Issue #14): a `pending` booking must be paid within `BOOKING_HOLD_MINUTES` (default **10**) of being made. Booking responses give `hold_expires_at` (made time + hold) and `hold_seconds_left` (computed with the server's clock); the app counts down from the seconds left with its own stopwatch, so a wrong device clock does not change the countdown. From that moment the booking counts as cancelled: availability no longer counts its seats, paying and saving passengers return `409` *"The time to pay for this booking has run out and its seats were released"*, it disappears from the owner's passenger list, and responses show it `cancelled` with `hold_expired: true`. The change is stored **lazily**, with no background worker or scheduled job: the next booking, payment or cancellation that locks the listing marks it `cancelled` (payment `cancelled`, `cancelled_at` = the end of the hold) before counting seats, so the `bookings_enforce_capacity` trigger counts the same seats, and the boat owner gets a `booking_cancelled` notification. A refused payment keeps the stored expiry. At exactly `hold_expires_at` the hold has run out. Paid bookings are `confirmed` and never expire.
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
- **Owner manifest**: only for the owner's own listings (`404` otherwise). Departures from today (Saudi date) onward, plus earlier confirmed bookings still waiting for completion; cancelled bookings left out. Each booking shows its number, type, status, seats, how many passengers were added and their names with only the last 4 characters of the ID, and the state of its simulated payment (Issue #11) with the owner actions allowed now; never the customer's account, email or the amount paid. Missing passengers are counted, not filled in.
- **A paid booking stays complete**: once a booking is confirmed (paid), a save that would leave fewer passengers than seats is refused (`409`).
- **Administrators** have no passenger endpoints (`403`). Public `/trips` responses never include passengers.

### Simulated payment protection (Issue #11)

**Prototype only.** No money is charged, held or paid out, and no card, bank account or payment-provider data exists anywhere. The escrow states demonstrate the payment-protection flow of the CPIT498 design.

| Route | Who | What |
|---|---|---|
| `POST /bookings/{id}/pay` | The booking's customer | `pending` → payment `held` and booking `confirmed`, together. Needs every passenger's details, an unexpired hold and an upcoming departure of a trip that can still be booked. Paying again returns the same booking |
| `POST /owner/bookings/{id}/confirm-completion` | The listing's boat owner | After the trip's scheduled end, records that it took place, unless the listing, owner or boat is suspended (`409`). Never releases the payment. Returns the updated manifest |
| `POST /bookings/{id}/confirm-completion` | The booking's customer | After the owner's confirmation: payment `released` and booking `completed`, together; `409` while the listing, owner or boat is suspended |
| `POST /bookings/{id}/dispute` | The booking's customer | After the trip's scheduled end, `{"reason"}` (3–500 characters): the payment stays `held` for review and can no longer be released |
| `POST /owner/bookings/{id}/cancel` | The listing's boat owner | Before departure, `{"reason"}` (3–200 characters): cancels the booking, refunds a held payment in full and notifies the customer (`notifications`, type `booking_cancelled`). Returns the updated manifest |
| `POST /bookings/{id}/cancel` | The booking's customer | Before departure (Issue #8); now also refunds a held payment in full, or cancels an unpaid one with nothing to refund |

- **States** (`app/escrow.py`, the single place for the rules): `pending → held → released`, `pending → cancelled`, `held → refunded`. Every booking response has `payment` (`simulated: true`, `status`, `amount_sar`, `trip_ends_at`, both confirmations, any dispute) and the flags `can_pay`, `can_confirm_completion` and `can_dispute`, computed by the same rules the actions apply. The owner's manifest shows the status, `trip_ends_at`, the owner's confirmation and `disputed`, but no amount and nothing about the customer.
- **Release** needs the owner's confirmation, then the customer's, both after `trip_ends_at`, with no dispute, and while none of the listing, its owner and its boat is suspended by an administrator: during a suspension both confirmations return `409` *"This trip is on hold under MarineGo review…"*, the payment stays `held` (a dispute and, before departure, a full-refund cancellation stay possible), and restoring it allows completion again (a listing can be restored only while it meets the verification requirements). Both confirmations lock the listing first, as suspensions do, so a suspension and a release cannot interleave. Expired or revoked documents do not hold back completion, because they may lapse after the trip took place; nor does a listing its owner archived or unpublished. Booking responses carry `completion_on_hold` and `trip_verified` (whether the trip still meets the verification requirements and is not suspended by an administrator); the app warns about an upcoming booking whose trip is no longer verified. Neither field reveals the administrator's reason. `trip_ends_at` is fixed when the booking is made, so editing the listing's schedule later cannot bring completion forward. There is no release endpoint, no automatic release and no expiry: if nobody confirms, or the trip is disputed, the payment stays held. Resolving a dispute (an administrator review) is not part of the prototype.
- **Refunds**: only a cancellation before departure refunds, and always in full. After departure no ordinary cancellation exists (`409`), and a released payment can never be refunded.
- **Errors**: a refused transition is `409` with the reason (for example "Add every passenger's details before paying"); another party's booking is `404`; the wrong role is `403`; request bodies accept only `reason` (`422` for anything else, such as a status).
- **Concurrency**: every action locks the listing (paying and cancelling), then the booking row, then its payment row, in that order, and checks the state only after holding the locks. Paying and cancelling therefore run one after the other, as do a confirmation and a dispute, and repeated requests change nothing. The database enforces the same rules on its own (migration 0012): release needs both confirmations and no dispute, confirmations only on a held payment, a trigger compares every new confirmation and every release with the database's own clock (the trip's end must have passed and no confirmation may be dated in the future), and another trigger refuses every other transition, such as `released → refunded` or `refunded → released`. Confirmation and dispute times are recorded with the database's clock; if this server's clock runs a few seconds ahead at the trip's end, the database's refusal is returned as the same `409`. `tests/test_escrow.py` covers the rules, every endpoint, the database guards and races between independent connections.

- **Limitations of the prototype**: nothing resolves a dispute (the payment stays `held`); release depends on the customer's confirmation, so a customer who never confirms leaves the payment `held`; and the app's countdown can be late by the time the response took to arrive (normally under a second), so the server's refusal is what counts.

### Ratings (Issue #12)

- `POST /bookings/{id}/rating` accepts whole stars only (`{"rating": 1-5}`; any other field, such as a comment, is `422`). Only the booking's customer can rate it, only once it is `completed` (both completion confirmations given) and only once (`409`).
- The database repeats the rules: `rating_reviews_rating_range`, the unique `(booking_id, user_id)` and the `rating_reviews_enforce_verified` trigger, which accepts only participants of a completed booking.
- `GET /trips/{id}` returns `operator_rating_average` (one decimal) and `operator_rating_count` over all of the operator's listings. Booking responses carry `rating` and `can_rate`.

### In-app notifications (Issue #13)

- `app/notifications.py` stores a notification after the booking change has committed: `new_booking` (to the boat owner), `booking_confirmation` (to the customer, after paying), `booking_cancelled` (to the other party; an owner's cancellation carries the reason) and `rating_request` (to the customer, after completion).
- Each booking event is stored once per person (unique index of migration 0013), so a repeated request never duplicates it. If storing fails, the failure is logged and the booking change stands.
- Notifications are stored in PostgreSQL and read by the app when the home screen or the notification list is opened. There are no push notifications (no Firebase Cloud Messaging) and no e-mail.
- The stored message is English; the app shows its own Arabic or English text for each type. Users read and mark only their own notifications.

### Trip weather (Issue #10)

Decision support only: an experimental AI risk category, never a safety guarantee, sailing permission or check of official warnings. It does not change, cancel or block bookings or listings.

- **Flow**: route → `WeatherAssessmentService` (`app/weather.py`) → `WeatherProvider` interface (`app/weather_provider.py`) → `OpenMeteoWeatherAdapter` (`app/open_meteo.py`). The adapter (Adapter pattern) is the only code that knows Open-Meteo's request parameters and JSON; it returns provider-independent hourly values in km/h, m, s, mm and degrees with UTC times. Null, negative, non-numeric and misaligned values, or values in an unexpected unit, become `null`, never `0`. The future trip concierge must call the same service.
- **Open-Meteo**: Marine API (`models=meteofrance_wave`) `wave_height`, `wave_direction`, `wave_period`; Forecast API (`models=ecmwf_ifs`) `wind_speed_10m`, `wind_gusts_10m` (preceding-hour maximum), `wind_direction_10m`, `precipitation` (preceding-hour total), `visibility`, `temperature_2m`. These are the models the AI classifier was trained on. Both use `cell_selection=sea` and `WEATHER_FORECAST_DAYS` days (default 7; the Marine API allows at most 8). Each API's grid cell and its distance from the marina are returned. Timeouts `WEATHER_HTTP_TIMEOUT_SECONDS` (default 8 s), two attempts per API, and only network errors and `5xx` are retried. HTTPS uses the operating system's certificate store. Data are CC BY 4.0: show `source_attribution` ("Weather data by Open-Meteo.com", linking to https://open-meteo.com/) wherever the data appear. The free API is non-commercial only (under 10,000 calls a day); a commercial deployment needs an Open-Meteo subscription.
- **Locations** (migration 0009): the listing's `marina_id` selects a registered marina, and the marina's `zone_key` its weather zone (Obhur or South Corniche). Each zone is forecast from the verified pin of its reference marina ([docs/marina-locations.md](../docs/marina-locations.md)), so every marina in a zone shares one cached forecast. `forecast_location.basis` is `exact_marina` when the departure marina is the reference point and `nearby_marina` otherwise (`approximate: true`, with `distance_from_reference_km` when the marina's own pin is verified). Listings without a registered marina, and zones without a reference point, get `status: LOCATION_UNAVAILABLE`; typed marina text is never matched. The forecast describes the area near the reference point, not the whole route.
- **Interval**: the departure is the listing's `start_time` on the requested date and the return its `end_time` (Saudi time). Every forecast hour from the departure hour through the return hour is sent to the AI. Dates from today to the end of the booking window are accepted; a date beyond the forecast returns `FORECAST_UNAVAILABLE`.
- **AI risk assessment** (`app/marine_ai.py` → `ml/marine_ai_service.py`): the only risk classifier, with no rule-based fallback or override. A local service keeps Qwen3-8B (4-bit) with the MarineGo QLoRA v2 adapter loaded and classifies each 4-hour window of the trip as `LOWER_RISK`, `CAUTION`, `HIGH_RISK` or `UNKNOWN`, with the policy frozen on validation data (`HIGH_RISK` when P(HIGH_RISK) ≥ 0.20); the trip gets its most severe window. The same model with the adapter switched off writes a one- or two-sentence recommendation in `language` from the risk level and the trip's forecast (a few seconds; the app first asks with `recommendation=false` and loads the text afterwards). Several drafts are generated and the first valid one is used; a draft is rejected if it cites a number not in the forecast, uses the other language, describes conditions the forecast does not measure, promises safety, or (for `HIGH_RISK` and `UNKNOWN`) leaves out the advice to postpone or the lack of information. With no valid draft, `recommendation` is `null` and the app shows its own localized text. The backend client also sets it to `null` when the text explicitly states that the boat will be stable or the trip safe, in either language; it matches only such statements, not words alone, so cautions pass, and it does not make the remaining texts verified. The backend asks the AI only when every trip hour has wind, gusts and waves (otherwise `INSUFFICIENT_DATA`); if the service fails, `AI_UNAVAILABLE` with `retryable: true`. In both cases `overall_risk` is `UNKNOWN` and the forecast is still returned. Settings: `MARINE_AI_URL` (default `http://127.0.0.1:8765`), `MARINE_AI_TIMEOUT_SECONDS` (default 25; the app waits 35 s). At most two assessments wait for the service at once; further requests get `AI_UNAVAILABLE` with `retryable: true` at once, so slow AI answers cannot hold every worker thread of the API. The classifier was trained and evaluated on provisional, rule-derived labels: the result is not verified maritime safety. See [docs/ai-evaluation.md](../docs/ai-evaluation.md).
- **Cache-aside** (migration 0008, `weather_forecasts`): one row per weather zone, shared by every trip from a marina in that zone. A request uses the cached copy while it is younger than `WEATHER_CACHE_TTL_MINUTES` (default 180) and covers the trip's hours (or a new download could not cover them either); otherwise it downloads, stores and uses a new forecast. There is no scheduler or background refresh, and a re-download does not mean the provider issued a newer forecast (Open-Meteo does not report model run times). Concurrent requests for the same location wait for one download (a per-process lock, not held in a database transaction; each worker process downloads at most once per TTL). Rows whose forecast ended more than a day ago are deleted on the next save.
- **Failures**: if Open-Meteo fails, a cached forecast up to 24 hours old is used with `stale: true`, its original `retrieved_at` and a `STALE_FORECAST` limitation; otherwise `status: WEATHER_UNAVAILABLE`, `overall_risk: UNKNOWN`, `retryable: true`.
- Responses give UTC times, stable `code`s with English `message`s (for the app to translate) and no owner, customer or passenger data.

### Document storage

Files are written to `DOCUMENT_STORAGE_DIR` (default `backend/storage/documents`, ignored by Git), a directory no route serves. Each file is named with a random 32-character key generated by the server; the uploaded file name is never used in a path, and keys read back from the database are checked against that format before use. PostgreSQL stores only the key and metadata (`file_name`, `content_type`, `size_bytes`). On Linux and macOS the directory is created with mode `700` and files with `600`.

Failures are ordered so the database never refers to a missing file: the file is written first, and removed again if the database change fails; a replaced or deleted document's old file is removed after the database change commits. If that last removal fails (for example a locked file on Windows), an unreferenced file is left behind and nothing breaks.

This local-disk storage suits this single-server university prototype. It is not durable or shared: a deployment with several servers or short-lived containers needs shared or object storage, and real use would also need backups, encryption at rest, malware scanning and a retention policy, none of which are implemented.

The trips endpoints are read-only and return no personal data: no owner names, emails, Firebase IDs or passenger details, only the operator's business name. Prices are strings (`"150.00"`) to keep exact decimal values; times are Saudi Arabia local time (`"17:00:00"`) and `duration_minutes` is calculated from them. If PostgreSQL is unreachable they return `503 {"detail": "Service temporarily unavailable"}`.

Interactive API docs are served at `http://127.0.0.1:8000/docs` and the OpenAPI specification at `/openapi.json`.

Errors are always JSON with a `detail` message and never contain a stack trace, SQL or configuration values: an unhandled error is `500 "Internal server error"`, and an unreachable database `503 "Service temporarily unavailable"`. CORS headers are added outside the error handling, so a browser can read these answers too. Validation errors (`422`) also list each invalid `field` and `message`, without repeating the submitted values. Routers whose endpoints accept input pass `responses=VALIDATION_ERROR_RESPONSES` from `app/errors.py`, so OpenAPI documents this format instead of FastAPI's default. Unexpected errors return `500 {"detail": "Internal server error"}`; the traceback appears only in the server log.

CORS allows `GET`, `POST`, `PUT` and `DELETE` requests (with the `Authorization`, `Content-Type` and `X-Document-Name` headers) from `http://localhost` and `http://127.0.0.1` on any port, so the Flutter web app can call the API during local development. Other origins are rejected. Production origins must be configured explicitly when the app is deployed.

## Authentication and roles

Users sign up and sign in with Firebase Authentication (email and password) in the app. The app sends the Firebase ID token as `Authorization: Bearer <token>`; the API never receives passwords.

- `app/auth.py` verifies the token with the Firebase Admin SDK (signature, expiry, project and issuer). A missing, malformed, expired or forged token returns `401`. Only `FIREBASE_PROJECT_ID` is needed: tokens are checked against Google's public certificates, so no service account key is stored. Until it is set, protected endpoints return `503`.
- The user's identity comes only from the verified token (`uid`, `email`). Roles are stored in PostgreSQL (`users.role`, with `boat_owners` and `administrators`) and read on every request. Roles or other claims sent by the app, or placed inside the token, are ignored.
- `require_role(...)` protects role endpoints. A signed-in user without the right role, or without a profile, gets `403`.
- `POST /me` creates the profile once. Users can only choose `customer` or `boat_owner`; any other role or extra field is rejected with `422`. The full name (and a boat owner's business name) is validated again on the server, independently of the app: 2 to 150 characters, trimmed with repeated spaces collapsed, letters of any script with their accents or diacritics, spaces and the punctuation `' ’ - .`; business names may also contain digits and `, & ( ) /`. Values without letters such as `12345` are refused. Boat owners start as **unverified operators**: `verified_operator` is `true` while an administrator-approved identity document is valid and the owner is not suspended (see *Verification documents* above). Listings themselves are not approved by an administrator.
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

`tests/test_lifecycle.py` is an API integration test of the whole workflow (owner profile, boat, captain and documents, administrator approval, publishing, search, booking, passengers, simulated payment, both completion confirmations, release, rating, the operator's average and the notifications) through the real endpoints and PostgreSQL. It is not a frontend end-to-end test. `tests/test_booking_holds.py` covers unpaid holds and listing edits, including races between independent connections.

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
│   ├── documents.py   # Verification document versions of owners, boats and captains
│   ├── fleet.py       # Owners' registered boats and captains
│   ├── eligibility.py # Verification states and the shared publishing and booking rule
│   ├── admin_review.py # Verification requests, decisions, suspensions, moderation and history
│   ├── booking_strategies.py # Shared-seat and full-charter booking rules (Strategy pattern)
│   ├── bookings.py    # Availability policy, booking transactions, history, cancellation and escrow actions
│   ├── escrow.py      # Simulated payment protection: states and transition rules (Issue #11)
│   ├── passengers.py  # Passenger details of a booking and the owner's passenger manifest
│   ├── notifications.py # In-app notifications of booking events (Issue #13)
│   ├── document_storage.py # Private file storage and PDF/JPEG/PNG content checks
│   ├── weather_provider.py # Provider-independent forecast models and the WeatherProvider interface
│   ├── open_meteo.py  # Open-Meteo adapter (Adapter pattern)
│   ├── marine_ai.py   # Client of the local AI risk classifier service
│   ├── marinas.py     # Marina registry: the departure marinas owners can choose
│   ├── weather.py     # Weather assessment service, forecast cache, marina weather zones and AI risk
│   ├── grant_admin.py # Server-side command that grants the administrator role
│   └── routers/
│       ├── health.py  # Health endpoints
│       ├── trips.py   # Trip search, details, filter options, availability and weather endpoints
│       ├── me.py      # Signed-in user's profile and notifications
│       ├── owner.py   # Boat owner summary, boats, captains, listings, and booking completion/cancellation
│       ├── documents.py # Verification document upload, download and withdraw endpoints
│       ├── admin.py   # Administrator summary, verification, suspension and moderation endpoints
│       └── bookings.py # Customer booking, passenger detail, simulated payment and rating endpoints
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
| httpx | HTTP client for the Open-Meteo weather APIs and the local AI service; also used by FastAPI's `TestClient` | BSD-3-Clause |
| pytest (dev) | Test runner | MIT |

All are free and open source. psycopg is LGPL-licensed; it is used unmodified as a library, which LGPL permits, but confirm it is acceptable under university policy.
