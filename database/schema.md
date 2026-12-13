# MarineGo Database Schema

The schema implements the CPIT498 Entity Relationship Diagram (report Chapter IV, Figure 4.3) in PostgreSQL 16+. It is defined in [migrations/0001_initial_schema.sql](migrations/0001_initial_schema.sql), with listing details added by [migrations/0002_trip_listing_details.sql](migrations/0002_trip_listing_details.sql), owner listing management by [migrations/0003_owner_listing_management.sql](migrations/0003_owner_listing_management.sql), listing document files by [migrations/0004_document_files.sql](migrations/0004_document_files.sql) the administrator review by [migrations/0005_admin_review.sql](migrations/0005_admin_review.sql), customer bookings by [migrations/0006_customer_bookings.sql](migrations/0006_customer_bookings.sql), passenger details by [migrations/0007_passenger_details.sql](migrations/0007_passenger_details.sql), the weather forecast cache by [migrations/0008_weather_forecast_cache.sql](migrations/0008_weather_forecast_cache.sql), the marina registry by [migrations/0009_marina_registry.sql](migrations/0009_marina_registry.sql) owner verification with direct publishing by [migrations/0010_owner_verification.sql](migrations/0010_owner_verification.sql) the single listing text with amenities by [migrations/0011_listing_text_and_amenities.sql](migrations/0011_listing_text_and_amenities.sql), the simulated payment protection by [migrations/0012_payment_escrow.sql](migrations/0012_payment_escrow.sql) and in-app notification state by [migrations/0013_notification_state.sql](migrations/0013_notification_state.sql).

The migration sections below are a change log: a later migration can replace what an earlier one describes. In particular, the per-listing documents and administrator listing review of migrations 0004 and 0005 were replaced by owner verification and direct publishing in migration 0010; their old columns were dropped or kept only as history.

## Listing details (migration 0002)

The browse and trip details screens (Issue #4) need data the ERD did not include. Migration 0002 adds nullable columns, so existing rows are unchanged:

| Column | Purpose |
|---|---|
| `trip_listings.description` | Trip text. Until migration 0011 `title_en` and `description_en` held an optional English translation; since then a listing has one title and one description (see migration 0011 below). |
| `trip_listings.marina_location_en`, `marina_maps_url` | English marina label and the Google Maps short link opened by the app (`maps.app.goo.gl` links only). Since migration 0009 they, like `marina_location`, are kept only for listings without a registered marina. |
| `trip_listings.start_time`, `end_time` | Usual departure and return time, Saudi Arabia local time (UTC+03:00, no daylight saving). Both or neither must be set, and the return must be later the same day. Duration is calculated from them and never stored. |
| `trip_listings.cover_image` | File name of the listing photo. |
| `trip_listings.is_showcase` | Marks development showcase content. The `bookings_reject_showcase` trigger rejects any booking for these listings. |
| `boat_owners.business_name_en` | Optional English operator name. |

**Visible to customers:** since migration 0010, a listing is returned by `GET /trips` only when it is `published`, has a schedule and still meets the verification requirements (see migration 0010 below); showcase listings are shown without them. Other listings are never shown. The Issue #2 demo listings have no schedule and stay hidden; they exist only as booking fixtures.

Marina links and the places they resolve to are recorded in [docs/marina-locations.md](../docs/marina-locations.md).

## Owner listing management (migration 0003, Issue #6)

Boat owners create and manage their own listings through `/owner/listings` (see [backend/README.md](../backend/README.md#boat-owner-listings-issues-6-and-11)). Migration 0003 adds:

| Column | Purpose |
|---|---|
| `trip_listings.booking_type` | How the trip is sold, with the same values as `bookings.booking_type`: `shared` (price per seat) or `full_charter` (price for the whole boat). Nullable: listings created before Issue #6, including the showcase trips, keep `NULL`. |
| `trip_listings.boat_details` | Optional owner description of the boat and equipment (1–500 characters after trimming). |
| `trip_listings.updated_at` | Last edit or status change; set to `created_at` for existing rows. Must not be earlier than `created_at`. |

**Listing lifecycle (until migration 0010, which replaced it).** The existing `status` values are reused unchanged:

```text
draft ──submit──▶ pending_review ──(administrator, Issue #7)──▶ approved | rejected
  ▲                    │                                              │
  └─────withdraw───────┘                         rejected ──edit──▶ draft, or ──submit──▶ pending_review
any status except archived ──archive──▶ archived ──restore──▶ draft
```

Owners may edit only `draft` and `rejected` listings, delete only `draft` listings, and can never set `approved` or `rejected`. The schedule stays a usual daily departure and return time; the departure date is chosen per booking (`bookings.departure_at`). These rules are enforced by the API in `backend/app/listings.py`, because the database cannot tell an owner from an administrator. The database still enforces value ranges, the schedule order, that only `approved` listings accept bookings, that showcase listings are never booked, and that listings with bookings cannot be deleted.

## Listing document files (migration 0004, Issue #6)

Owners upload their listing documents through the API; the files are kept in private backend storage, not in PostgreSQL (see [backend/README.md](../backend/README.md#document-storage)). Migration 0004 adds the file metadata to the existing `documents` table:

| Column | Purpose |
|---|---|
| `storage_key` | Random 32-character hex name of the file in private storage. Unique. Never returned to clients. |
| `file_name` | The owner's original file name, for display only (1–150 characters). |
| `content_type` | `application/pdf`, `image/jpeg` or `image/png`, checked against the file content by the API. |
| `size_bytes` | File size, more than 0. |

The four columns are either all set or all `NULL` (demo seed rows have no file). A unique index on `(listing_id, document_type)` keeps one current document of each type per listing; uploading again replaces it, clears `reviewed_by_admin_id` and `reviewed_at`, and sets `validation_status` back to `pending_review`. Deleting a listing still deletes its document rows (`ON DELETE CASCADE`); the API removes the files.

Until migration 0010, a listing could be submitted for review only when every type in `REQUIRED_DOCUMENT_TYPES` (all four) had a file whose status is `pending_review` or `approved`. Documents could change only while the listing was `draft` or `rejected`. The administrator decision itself belongs to Issue #7, and it is a manual review, not a government verification.

## Administrator review (migration 0005, Issue #7)

Until migration 0010, administrators approved or rejected documents and listings through `/admin/listings` (now see [backend/README.md](../backend/README.md#administrator-verification-and-moderation-issue-11)). Migration 0005 only adds columns, a table, triggers and indexes; no existing value is changed except `submitted_at`, which is filled from `updated_at` for listings already waiting for review.

| Column or table | Purpose |
|---|---|
| `documents.review_note` | The administrator's note on the current file (1–1000 characters). A replacement upload clears it. |
| `documents.version`, `trip_listings.version` | Start at 1 and increase on every `UPDATE` (`bump_version` trigger). The API refuses a decision sent with an older version, so stale screens and replaced documents are detected. |
| `trip_listings.submitted_at` | Last time the owner submitted the listing; orders the review queue. |
| `trip_listings.review_decision`, `review_note`, `reviewed_by_admin_id`, `reviewed_at` | Latest decision on the listing. All set together; kept after the owner edits or resubmits, so the owner still sees the last rejection reason. |
| `review_events` | One row per administrator decision on a listing (`document_type` `NULL`) or a document (with the `document_uploaded_at` of the reviewed file). Rows are only inserted. Deleted with their listing, which the API allows only for drafts. |

The database requires a note for every rejection: `documents_rejection_explained` (added `NOT VALID`, so it is enforced for new and changed rows without failing on hand-edited old rows), `trip_listings_rejection_explained` and `review_events_rejection_explained`. Only an administrator, through the API, sets `approved` or `rejected`; the database cannot tell roles apart, so this rule stays in `backend/app/admin_review.py`.

## Passenger details (migration 0007, Issue #9)

`passenger_info` already existed (migration 0001). The customer who made a booking enters its passengers through `/bookings/{id}/passengers` (see [backend/README.md](../backend/README.md#passenger-details-issue-9)); the boat owner reads them through `/owner/listings/{id}/manifest`. Migration 0007 keeps every existing value and changes only:

| Change | Purpose |
|---|---|
| `passenger_info.date_of_birth` becomes nullable | The app collects only a name and a fictional ID; new rows have no birth date. The column stays for the ERD. |
| `passenger_info.updated_at` | Last edit of the passenger; filled from `submitted_at` for existing rows and never earlier than it. |
| `bookings.passengers_version` | Starts at 0 and increases on every save of the list. A save sent with an older value is refused, so two devices cannot silently overwrite each other. |
| `passenger_info_booking_national_id_key` is `DEFERRABLE INITIALLY DEFERRED` | Duplicate IDs within a booking are still refused, but at commit, so one save can swap two passengers' IDs. |
| `enforce_passenger_limit()` | As before, never more passengers than `seat_count`, checked under a lock on the booking row; now also refuses moving a passenger to another booking and adding passengers to a cancelled booking. |

Saving passengers never changes a booking's seats, price or status, so the capacity trigger and the Issue #8 locking are unchanged. A cancelled booking keeps its passengers, read-only, and they are left out of the owner's manifest.

**Fictional IDs only.** The API accepts only IDs starting with `DEMO`; the database keeps the 0001 format check (`^[A-Z0-9]{5,20}$`). Real identity numbers must not be stored in this prototype.

## Weather forecast cache (migration 0008, Issue #10)

`weather_forecasts` is a cache-aside copy of provider forecasts for the trip weather assessment (see [backend/README.md](../backend/README.md#trip-weather-issue-10)). It has no foreign keys and holds no user, booking or passenger data.

| Column | Purpose |
|---|---|
| `location_key` | Primary key: the weather zone (`weather_zones.zone_key`), shared by every trip departing from a marina in it. |
| `retrieved_at` | When the backend downloaded the forecast. It is replaced after the three-hour TTL when a request needs it; it is not the model run time. |
| `last_hour` | Last forecast hour. Rows more than a day past it are deleted when another forecast is saved, so the table stays small without a scheduled job. |
| `forecast` | The normalised hourly forecast (JSON object), already in MarineGo units. |

The ERD's `weather_recommendations` table (one row per booking) is unchanged and not yet written to: Phase A assesses trips before booking, and links no assessment to a booking.

## Marina registry (migration 0009, Issue #10)

Owners choose a departure marina from `marinas` instead of typing one, and the marina decides the weather zone.

| Table / column | Purpose |
|---|---|
| `weather_zones` | `zone_key` and name of each forecast area: `jeddah_obhur`, `jeddah_south_corniche`. |
| `marinas` | Arabic and English name, Google Maps short link (no query string), verified `latitude`/`longitude` or NULL, `zone_key`, `is_active`. Names (ignoring case and surrounding spaces) and links are unique. |
| `marinas.is_zone_reference` | The zone's forecast is requested for this marina's pin; at most one per zone, and it must have coordinates. |
| `trip_listings.marina_id` | The registered marina. Required to submit a listing for review. |
| `listing_marinas` (view) | The marina shown for each listing: the registered one, or the legacy typed text. All read queries use it. |

The migration links existing listings whose Google Maps link is exactly a registered marina's link, and moves the development showcase and demo seed listings (identified by their seed accounts) from marinas outside Jeddah or unnamed marinas to registered Obhur marinas. A linked listing's typed marina columns are cleared (`trip_listings_marina_source`: a listing has either `marina_id` or typed text, never both). Listings that match nothing keep their typed text and `marina_id` NULL; they display as before, get no weather assessment, and must choose a registered marina before they can be submitted again. Bookings are not changed.

## Owner verification and direct publishing (migration 0010, Issue #11)

Owners are verified once instead of every listing being approved: an administrator reviews the owner's identity document, each registered boat and its license and registration, and each captain's license. A verified owner then publishes listings directly.

| Table / column | Purpose |
|---|---|
| `boat_owners.suspended_at`, `suspension_note` | Administrator suspension. Verification itself is not stored; it is the state of the owner's identity document. |
| `boats` | The owner's boats: name, registration number (unique per owner while not archived), capacity, details, `review_status` of those details, suspension and archive. Changing the name, registration number or capacity sends the boat back to `pending_review`. |
| `captains` | The owner's captains: full name, `is_owner` (at most one per owner) and archive. A captain is verified by their license document. |
| `documents.owner_id`, `boat_id`, `captain_id` | Who a document belongs to: identity documents to the owner, boat documents to a boat and captain licenses to a captain (`documents_subject_valid`; composite foreign keys keep the boat or captain the owner's own). `listing_id` is set only for documents uploaded per listing before this migration. |
| `documents.validation_status` | Adds `revoked` (approval withdrawn, a note is required) and `superseded` (replaced by a newer approved version). At most one version per document is waiting for review and one is approved (`documents_one_pending_key`, `documents_one_approved_key`); uploads add versions and never overwrite an approved one. |
| `trip_listings.boat_id`, `captain_id` | The boat and captain of the trip; composite foreign keys keep them the listing owner's own. |
| `trip_listings.status` | `draft`, `published`, `archived` or `suspended` (an administrator's moderation, with `moderation_note`). `published_at` records publication. |
| `review_events` | One history for owners, boats, documents and listings: `owner_id` always, `boat_id`, `document_id` or `listing_id` as applicable; decisions `approved`, `rejected`, `revoked`, `suspended` and `restored`. |

A listing can be published and booked only while its owner is verified and not suspended, its boat is approved, has an approved and unexpired license and registration and is not suspended or archived, its capacity fits the boat, its captain's license is approved and unexpired, a registered marina is chosen and its description, booking type and schedule are set. The rule is SQL in `backend/app/eligibility.py`, shared by publishing, public search, availability and booking; it is not stored, so it cannot disagree with the documents.

**Existing data.** Approved listings became `published`; listings waiting for review or rejected became `draft`, so nothing is published without its owner. Their earlier decisions were kept in `review_events` (a missing history row is added from the listing) before the listing review columns were dropped; `submitted_at` is kept as history. Each owner's latest identity document with a file became their account document with its review state, because it shows the same person whichever listing it was uploaded for. Boat and captain documents stay with their listing, because nothing recorded says which boat or captain they describe; no boats or captains are created and nothing is marked verified without an approved document. Existing listings therefore stay hidden from customers until their owners register a verified boat and captain and publish them again. Bookings, passengers and payments are not changed.

## Single listing text and amenities (migration 0011, Issue #11)

Owners write each listing text once, in Arabic, English or both, and customers see it as written in either app language.

| Table / column | Purpose |
|---|---|
| `listing_text_archive` | The English titles and descriptions entered before this migration, one row per listing that had any, kept as written (`listing_text_archive_not_empty`). They are history only: no query reads them and they are never merged into the main text. Deleting a listing deletes its row. |
| `trip_listings.amenities` | What the operator says is available on board: a list of `meals`, `drinks`, `snacks`, `fishing_equipment`, `snorkeling_equipment`, `shaded_seating`, `toilet` and `audio_system` (`trip_listings_amenities_valid`), empty by default. It describes the trip and never changes the price. |

**Existing data.** The migration copies every non-empty `title_en` or `description_en` into `listing_text_archive` before dropping the two columns; `title` and `description` are unchanged. Existing listings start with no amenities. Bookings are not changed.

## Simulated payment protection (migration 0012, Issue #11)

Prototype only: `payment_protections` holds simulated states and stores no card, bank account or payment-gateway data. Each booking made through the API gets one row when it is created. The lifecycle is `pending → held → released`, `pending → cancelled` (cancelled before payment: nothing held, nothing refunded) and `held → refunded` (cancelled before departure: refunded in full). The rules and endpoints are described in [backend/README.md](../backend/README.md#simulated-payment-protection-issue-11).

| Table / column | Purpose |
|---|---|
| `payment_protections.payment_status` | Adds `cancelled`. A released payment keeps `held` with `release_status = 'released'`, as before. |
| `payment_protections.trip_ends_at` | The booked trip's scheduled end, fixed when the booking is made, so a later schedule edit cannot bring completion forward. `NULL` only for demo rows of listings without a schedule, which can then never be completed. |
| `payment_protections.owner_confirmed_at`, `customer_confirmed_at` | When the boat owner, then the customer, confirmed after the trip that it took place. |
| `payment_protections.disputed_at`, `dispute_reason` | The customer's report that the trip did not take place as booked (3–500 characters). The payment then stays held for review. |
| `payment_protections_release_requires_both_confirmations` | `released` only with both confirmations and no dispute. |
| `payment_protections_confirmations_only_while_held` | Confirmations and disputes only on a `held` payment. |
| `payment_protections_customer_confirms_after_owner`, `payment_protections_confirm_or_dispute`, `payment_protections_dispute_has_reason` | The customer confirms only after the owner, cannot both confirm and dispute, and a dispute always has its reason. |
| `payment_protections_confirmed_after_trip_end` | Neither confirmation can be dated before `trip_ends_at`. |
| `payment_protections_enforce_trip_end` (trigger, insert and update) | Compares every newly recorded confirmation, and every release, with the database's own clock (`clock_timestamp()`): the trip must have a `trip_ends_at` and it must have passed, and no confirmation may be dated in the future. Rows already confirmed or released are not re-checked. |
| `payment_protections_enforce_transitions` (trigger) | Refuses any other change: the booking, amount and trip end never change; a released payment is final; the status moves only `pending → held/cancelled` or `held → refunded`; a recorded confirmation or dispute never changes. |
| `notifications.notification_type` | Adds `booking_cancelled`, sent to the customer, with the reason, when the boat owner cancels their booking. |

**Existing data.** Bookings made through the API before this migration get a `pending` payment, or a `cancelled` one if already cancelled, with the trip end from the listing's current schedule. A demo payment that was already released counts as confirmed by both sides at its creation time, or at its trip's end if that is later. Other existing payments, and all bookings, are unchanged.

## In-app notifications (migration 0013, Issue #13)

Users read their own notifications in the app (`/me/notifications`). Notifications are only stored, never pushed.
The booking service creates them after a booking change has committed: a new booking (to the boat owner), a confirmed
booking (to the customer), a cancellation (to the other party) and a completed trip (a rating request to the customer).

| Column / index | Purpose |
|---|---|
| `notifications.read_at` | When the user read the notification; `NULL` while unread. |
| `notifications.booking_id` | The booking the notification is about (`NULL` for others), so the app can open it. |
| `notifications_booking_event_key` | Unique `(booking_id, user_id, notification_type)` where `booking_id` is set: each booking event is stored once per person, so a repeated request never duplicates it. It also indexes the foreign key. |

**Existing data.** Existing notifications keep their text and become unread notifications without a booking.

## Accounts and roles (Issue #5)

No migration was needed. Each Firebase account maps to one `users` row through the unique `firebase_uid`; the email comes from the verified Firebase token. `users.role` decides access. A boat owner also has a `boat_owners` row (business name), and an administrator an `administrators` row; the composite foreign keys keep these consistent with `users.role`. No passwords are stored.

A boat owner counts as a *verified operator* while an administrator-approved identity document of theirs is valid (migration 0010); approved listings no longer decide it. The administrator role is only granted with `python -m app.grant_admin` (see [backend/README.md](../backend/README.md#authentication-and-roles)).

## Entities and relationships

| ERD entity | Table | Relationships |
|---|---|---|
| USER | `users` | Parent of every role table and of bookings, passenger submissions, reviews and notifications |
| BOAT_OWNER | `boat_owners` | One per `users` row with role `boat_owner`; owns many `trip_listings`, `boats`, `captains` and `documents` |
| ADMINISTRATOR | `administrators` | One per `users` row with role `administrator`; reviews `documents` and `boats` and moderates `trip_listings`, recorded in `review_events` |
| TRIP_LISTING | `trip_listings` | Belongs to one boat owner; uses one of the owner's `boats` and `captains`; has many `bookings` |
| BOOKING | `bookings` | Made by one user for one listing; has passengers, one mock payment and reviews |
| PASSENGER_INFO | `passenger_info` | Belongs to one booking; records which user submitted it |
| DOCUMENT | `documents` | Belongs to one owner, and to one of their boats or captains when it is a boat or captain document (before migration 0010: to one listing); optionally reviewed by one administrator |
| WEATHER_RECOMMENDATION | `weather_recommendations` | Belongs to one booking. Created from the ERD in migration 0001 and filled only by the demo seed; the application neither writes nor reads it (see *Deviations*) |
| PAYMENT_PROTECTION | `payment_protections` | At most one per booking |
| RATING_REVIEW | `rating_reviews` | Written by one user about one booking; one review per user per booking |
| NOTIFICATION | `notifications` | Belongs to one user |

All primary keys are `bigint` identity columns. Every foreign key column is indexed. Bookings, listings and users are never removed by cascades, so booking history is preserved; cancelling a booking is a status change. Passenger details, weather checks and documents are deleted together with their parent row, and notifications with their user.

## Booking rules

**Booking types**

- `shared`: the customer reserves `seat_count` seats on a departure that other customers can also book.
- `full_charter`: the customer reserves the whole boat for a departure. No other booking can exist for that departure.
- A listing has one `price`: per seat for `shared`, for the whole boat for `full_charter`. A booking must use the listing's booking type; listings without one (created before Issue #6) cannot be booked.

**Booking statuses**: `pending` → `confirmed` → `completed`, or `cancelled` from `pending` or `confirmed`. Every status except `cancelled` holds seats; an unpaid `pending` booking only for `BOOKING_HOLD_MINUTES` (default 10) after it was made, after which it is stored as `cancelled` by the next booking, payment or cancellation of its listing (Issue #14, no background job). Since Issue #8 the booking API creates bookings as `pending` (seats reserved, not paid, not confirmed). Since Issue #11 a booking becomes `confirmed` only together with its simulated payment becoming `held` (which needs a passenger for every seat), and `completed` only together with its release.

**Since migration 0006**: `unit_price` and `total_price` record the price calculated by the server when the booking was made (per seat for `shared`, for the whole boat for `full_charter`); it is not a payment. `request_id` is a client-generated UUID, unique per user, so a retried request returns the first booking. `cancelled_at` records when the customer cancelled. Rows created before 0006 keep `NULL` in all four.

**Capacity**: for each listing and `departure_at`, the sum of `seat_count` over non-cancelled bookings must not exceed `trip_listings.capacity`.

### Enforced by the database

| Rule | Mechanism |
|---|---|
| Seats on a departure never exceed listing capacity | `bookings_enforce_capacity` trigger |
| A full charter is exclusive for its departure, in both directions | `bookings_enforce_capacity` trigger |
| New bookings only for `published` listings (verification requirements are checked by the booking API in the same transaction) | `bookings_enforce_capacity` trigger (on insert) |
| Concurrent bookings cannot oversell | The trigger locks the listing row (`FOR NO KEY UPDATE`), so bookings for the same listing are checked one at a time; covered by a two-session test |
| Re-activating a cancelled booking re-checks capacity | Trigger also runs on status, seat, departure, type and listing updates |
| A new booking uses the listing's booking type (when the listing has one) | `bookings_enforce_capacity` trigger (on insert, migration 0006) |
| One booking per customer and request ID | Unique `(user_id, request_id)` |
| A price is stored complete; a cancellation time only on cancelled bookings | `bookings_price_complete`, `bookings_cancelled_at_only_when_cancelled` checks |
| Passenger records never exceed `seat_count`; no duplicate ID within a booking (checked at commit) | `passenger_info_enforce_limit` trigger, unique `(booking_id, national_id)` |
| Passengers stay with their booking and are never added to a cancelled one | `passenger_info_enforce_limit` trigger (migration 0007) |
| Only participants of a `completed` booking can review it, once each | `rating_reviews_enforce_verified` trigger, unique `(booking_id, user_id)` |
| Role tables match the user's role | Composite foreign key `(user_id, role)` |
| Approved or rejected documents record the reviewing admin and time | `documents_review_recorded` check |
| Mock payment can only be released while held; one per booking | Check constraint, unique `booking_id` |
| Release needs both completion confirmations, after the trip's scheduled end by the database's clock, and no dispute; no confirmation dated in the future; no forbidden payment transition (migration 0012) | Check constraints, `payment_protections_enforce_trip_end` and `payment_protections_enforce_transitions` triggers |

Violations raise SQLSTATE `23514` (`check_violation`) with a descriptive message, so the API layer can map them to a `409`/`422` response.

### Left to the backend booking logic

- Departure must be in the bookable window and match the listing's daily schedule (see `backend/app/bookings.py`), and booking-status transitions must follow the order above.
- Who may submit passenger details (since Issue #9: only the customer who made the booking, for shared seats and charter groups alike) and that they can change only while the booking is `pending` or `confirmed` and has not departed.
- A booking is confirmed only by the simulated payment, and only once passenger details exist for every seat; afterwards its list must stay complete (Issue #11).
- A booking's `seat_count` cannot change after booking (no endpoint changes it). While upcoming bookings hold seats, a listing edit cannot change its schedule, booking type, trip type, marina, boat or captain, remove an amenity, or lower its capacity below the seats booked on a departure; the boat and captain cannot be archived and the boat's capacity cannot drop below those seats (Issue #14, `app/listings.py`, `app/fleet.py`). Existing bookings keep their seats, price, departure time and payment `trip_ends_at` in any case.
- Mock payment release only after the trip's scheduled end, when the boat owner and then the customer confirm it (the database also requires both confirmations), and not while the listing, its owner or its boat is suspended.
- Cancellation and refund policy: before departure only; a held payment is refunded in full, an unpaid one is cancelled.
- Expiring unpaid holds: the trigger counts every non-cancelled booking, so the booking API stores an expired hold as `cancelled` under the listing lock before inserting (see `app/bookings.py`, "Unpaid holds").
- That the booking and its payment change together (`confirmed` with `held`, `completed` with `released`, `cancelled` with `refunded` or `cancelled`).

## Deviations from the CPIT498 ERD

| ERD | Schema | Reason |
|---|---|---|
| Entity names `USER`, `ADMINISTRATOR`, … | Plural snake_case tables (`users`, `administrators`, …) | `user` is a reserved word in PostgreSQL; snake_case follows PostgreSQL conventions |
| `int` keys | `bigint` identity keys | Avoids future key exhaustion at no practical cost |
| `double` price, amount | `numeric(10, 2)` | Exact arithmetic for money |
| — | `users.firebase_uid` | Links accounts to Firebase Authentication. No password data is stored. |
| — | `role` column on `boat_owners` and `administrators` | Enables the composite foreign key that keeps role tables consistent with `users.role` |
| `BOOKING.bookingDate` | `bookings.departure_at` (date and time) and `bookings.created_at` | "bookingDate" was ambiguous. Capacity must be counted per departure, and the weather feature recommends a time of day. |
| — | `bookings.seat_count` | Capacity cannot be enforced without knowing how many seats a booking takes |
| `NOTIFICATION.type`, `sentDate` | `notification_type`, `sent_at` | Clearer names; the timestamp keeps the time of day |
| `RATING_REVIEW.reviewDate` | `created_at` | Consistent timestamp naming |
| `windSpeed`, `waveHeight`, `visibility` | `wind_speed_kmh`, `wave_height_m`, `visibility_m` | Units in names, matching Open-Meteo output units |
| WEATHER_RECOMMENDATION 0..1 per booking (class diagram) | Table `weather_recommendations` exists (many per booking) but is not used by the application | Weather assessments are computed on request for a trip and date, from the forecast cached per weather zone (`weather_forecasts`, migration 0008), and are not stored per booking. The table is kept so the schema still matches the ERD; it is not dropped because that needs a new migration. |
| — | `documents.reviewed_at`, `documents.uploaded_at` | Audit trail for the administrator review |
| — | `created_at` on main tables | Basic auditing |

Allowed values for each status and type column are listed in the migration's `CHECK` constraints.

## Open questions for later issues

- **Listing photos:** owners currently pick an illustrative photo bundled with the app. Uploading their own photos is left for a later issue.
- **Document storage in production:** documents are on the backend server's local disk (migration 0004). A real deployment needs durable shared storage, backups, encryption at rest and a retention policy.
- **Passenger identity data:** `national_id` is personal data. Since Issue #9 access is limited to the booking's customer (full value) and the listing's owner (name and last 4 characters), and the prototype accepts only fictional `DEMO` IDs. Before real use, decide on real ID formats, a retention period (for example removing passengers some time after the trip or a cancellation) and column-level encryption.
- Since migration 0010, boats and captains are registered records (`boats`, `captains`); `boat_details` remains optional free text on a listing. Hourly rain is part of the cached forecast (`weather_forecasts`), not a column of its own.
