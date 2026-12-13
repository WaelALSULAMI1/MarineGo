# System and integration testing (Issue #14)

This document records the testing evidence for MarineGo: what was run, at which level, and what it showed. It
separates automated tests, API-level system tests, scripted browser testing, and GUI testing by a person. The result for
each requirement of Issue #14 is at the [end](#issue-14-acceptance-review).

## Test levels

| Level | What it exercises | Tooling |
|---|---|---|
| Unit tests | Rules in isolation: booking strategies, escrow decisions, hold expiry, AI request checks | pytest, `flutter test` |
| API integration tests | FastAPI endpoints with signed Firebase-style tokens against a migrated PostgreSQL schema; races between independent database connections | pytest (`backend/tests`) |
| Flutter widget tests | Screens and widgets against a fake backend that mirrors the API's rules | `flutter test` (`mobile/test`) |
| API-level system tests | The running backend over HTTP, PostgreSQL, the Firebase Auth Emulator, the local AI service and live Open-Meteo forecasts | Scripts kept outside the repository, run on 2026-12-12 |
| Browser walkthrough | The real Flutter web app in headless Chrome, with the API, PostgreSQL and the Firebase Auth Emulator | Scripts outside the repository, with screenshots checked one by one, run on 2026-12-13 |
| Real-system verification | The same app with the real Firebase project, the development database and the real AI service | Browser and API scripts outside the repository, run on 2026-12-13 |
| GUI testing | The Flutter app in a browser, by a person | Manual checklist (below) |

## Automated tests

Results of the last full runs, on 2026-12-13, on branch `feature/issue-14-testing-phase1`:

| Suite | Result |
|---|---|
| Backend (pytest, real PostgreSQL) | 933 passed, 2 skipped |
| Firebase Auth Emulator tests (the 2 skipped above) | 2 passed |
| Flutter (`flutter test`) | 431 passed |
| `flutter analyze` | 2 info notices in generated localization code, no warnings or errors |
| `flutter build web` | Succeeded. It deleted the three generated localization files, because the ARB files had changed; `flutter gen-l10n` restored them unchanged (see [mobile/README.md](../mobile/README.md)) |

`backend/tests/test_lifecycle.py` runs the whole workflow through the API: owner profile, boat, captain and documents,
administrator approval, publishing, search, booking, passengers, simulated payment, both completion confirmations,
release, rating and notifications. It is an API integration test, not a frontend end-to-end test.

## API-level system tests

The backend ran as a separate process on a throwaway PostgreSQL schema (created and migrated by the project's own
runner, dropped afterwards), with sign-in through the Firebase Auth Emulator, so neither the development data nor
the real Firebase project was touched. Requests were plain HTTP calls with emulator-issued tokens. To test trip
completion without waiting for a real trip, the trip's end was moved into the past in the throwaway schema, as the
automated tests do; nothing was inserted as already completed.

| Area | Checks | Result |
|---|---|---|
| Accounts, roles, verification, publishing, browsing, booking, passengers, payment, cancellations, completion, rating, notifications, Phase 2 listing and fleet protections, authorization (including another owner's listing, manifest and booking) | 60 | All passed |
| Suspended boat: completion on hold, payment held, refund still possible, completion after restoring, booking flags | 8 | All passed |
| Unpaid hold expiring in real time (10 minutes, no clock moved): server countdown, lazy release, refused payment, seats rebooked | 9 | All passed |

Failure handling against the running system:

| Scenario | Observed behaviour |
|---|---|
| AI service stopped | Forecast still returned; `status` `AI_UNAVAILABLE`, risk `UNKNOWN`, `retryable: true` |
| Database unreachable | `/health` 200; `/health/db` and data endpoints `503 "Service temporarily unavailable"`, no internal details |
| Backend not running | Connection refused; the app's handling is covered by widget tests (retry, kept input, session handling) |
| No token, forged token, wrong role, another user's booking, invalid identifiers, client-set price, malformed JSON, repeated request | 401, 401, 403, 404, 422, 422, 422, same booking returned |

### Eligibility of booked trips

Observed through the API: when a boat or owner is suspended, a captain's license is revoked, a required document
expires or a boat goes back to review, the trip disappears from search and unpaid bookings cannot be paid (they
expire). Paid bookings stay confirmed with their payment held and, before departure, can be cancelled for a full
refund. While the listing, its owner or its boat is suspended, neither party can confirm completion, so the payment
stays held until the suspension is lifted; a dispute stays possible. An expired or revoked document does not block
completion, because it may lapse after the trip took place, and neither does a listing its owner archived or
unpublished. Customers see a warning on an upcoming booking whose trip no longer meets the verification requirements.

The listing suspension was added after the live run above: it is covered by the API integration tests
(`backend/tests/test_escrow.py`, including a suspension racing a release), not by the live run.

### AI service

The real Qwen3-8B service with the QLoRA v2 adapter classified synthetic lower-risk, caution, high-risk and
missing-data windows as the labelling rules define them, and the live forecast for a Jeddah trip as lower risk. With the
recommendation, a response took 2.5–6.4 s. Some recommendation texts contained unsupported statements or Arabic
grammar errors, as stated in [ai-evaluation.md](ai-evaluation.md#8-bilingual-recommendation). These results show
agreement with rule-derived labels, not real-world marine safety.

One live text assured passengers that "the boat will remain stable". The backend's AI client now leaves out such explicit
assurances of a stable boat or a safe trip, in both languages, and the app shows its fixed advice. Unit tests cover
assurances that are left out and cautions that are kept (for example "may make the boat unstable"). In a one-off check
on about 6,260 texts recorded in the earlier recommendation experiments, it left out none, including the warnings that
the boat would be unstable or the trip not safe. It was not run against the live model. It matches a few sentence
forms only, so other unsupported wordings, wrong causes and grammar errors can still appear; it does not guarantee a
correct recommendation.

## Browser walkthrough (throwaway data)

A debug web build ran in headless Chrome against the running backend, a throwaway database schema and emulator accounts, in
Arabic at 390 × 844 and English at 1366 × 800. The AI service was not running.

| Checked | Result |
|---|---|
| Start-up | Navy splash from the first frame to the trips screen, no white flash; a reload restored the session |
| Quick demo sign-in | Customer, boat owner and administrator signed in through Firebase (emulator) with the role from PostgreSQL; signing out and switching worked |
| Booking | Trip, confirmation, passenger details, countdown and simulated payment, through to "held by MarineGo" |
| Server stopped while saving passengers | Clear message, typed details kept; saving again after the restart worked |
| Server stopped while browsing, opening a shared link or starting the app | An error with a retry that worked afterwards; the user was not signed out |
| AI service not running | Forecast shown, "assessment unavailable" with a retry |
| Completion and rating (the trip's end was moved into the past in the throwaway schema) | The owner confirmed, then the customer; the payment was released, the trip rated 5 stars, and the rating appeared on the trip page |
| Owner and administrator dashboards, listing form, verification, filters, notifications | Displayed correctly after the fixes below |

A release build made with the demo accounts file contained none of its values.

## Real-system verification

The app ran in headless Chrome with the three real demo accounts, the real Firebase project, the development database and
the AI service with the QLoRA v2 adapter. Local files were handed to Chrome directly, because antivirus scanning delayed
the large debug bundle. Nothing was changed through SQL.

| Area | Level | Result |
|---|---|---|
| Quick sign-in, role and account switching for the three accounts; session kept after a reload | Browser | Passed |
| Owner: registering a boat and captain, uploading four documents marked as fictional, creating three trips | API | Passed; publishing before approval was refused with the reasons |
| Administrator: document preview, approval of the owner, boat and captain | Browser | Passed |
| Owner: publishing three trips; passenger list with only the last four ID digits | Browser | Passed |
| Customer: browsing, booking, countdown (09:56 to 09:42 in step with the clock), passengers, simulated payment, cancellation with full refund, notifications | Browser, Arabic on a phone size and English on desktop | Passed |
| Wrong role, approving one's own document, paying without passengers, confirming before the trip's end, rating early, too many seats, repeated request | API | 403, 403, 409, 409, 409, 409, same booking returned |
| Weather and AI for three trips on two dates in both languages | API, and in the browser | 12 of 12 assessed (6 `CAUTION`, 6 `LOWER_RISK`) in 3.9–9.2 s; none contained an unsupported assurance; 2 had no AI text and use the app's advice; some Arabic phrases are awkward |
| Backend stopped and started again during a session | Browser | Clear message, user still signed in, retry worked |

Completion and rating with real accounts need a trip that has ended, so they were not run on the development database.

## Defects found and fixed in Issue #14

| Defect | Regression tests |
|---|---|
| Unpaid bookings held their seats forever | `test_booking_holds.py`, `booking_hold_test.dart` |
| An owner could change the schedule, boat or capacity of a trip that customers had booked | `test_booking_holds.py` |
| A payment could be released while the listing, owner or boat was suspended | `test_escrow.py` |
| An AI text assured passengers of a stable boat | `test_marine_ai.py` |
| A brief network failure at start-up signed the user out; a slow Firebase left a blank page | `auth_test.dart`, `startup_test.dart` |
| An internal server error looked like a lost connection in the browser | `test_cors.py` |
| A new boat did not appear in the trip form; shared links, filters and account summaries could not be retried | `owner_test.dart`, `notifications_test.dart`, `app_test.dart`, `auth_test.dart` |
| A bookable trip said that it could not be booked; Arabic dates mixed two kinds of digits | `app_test.dart`, `startup_test.dart` |
| The selected tab of the listing form was navy on navy; the wind unit broke across two lines | Checked in the browser |

Known minor issues, not fixed: after cancelling right after booking, the note "Your seats are reserved" stays above the
cancelled booking until the page is reopened; the administrator sees "(you)" beside an owner who is also the captain; English
texts use both "license" and "licence".

## Not executed

- **GUI testing by a person:** the project owner reviewed the Phase 4 features by hand on 2026-12-13, but the checklist
  below was not filled in item by item.
- Android and Windows builds: neither toolchain is installed on the development machine, so their icons and launch
  screens have only been checked as files.
- An expired sign-in token (unit tests with signed tokens cover it) and an Open-Meteo network failure (covered by adapter
  unit tests).

## Manual GUI checklist

In Arabic and English, and at a narrow phone width:

- [ ] The browser tab shows the sailboat icon; the splash screen leads to the trips without a white flash.
- [ ] With `demo_accounts.json`, each of the three quick sign-in buttons opens the right account and role; without it, the
      buttons are absent.
- [ ] Sign up as a customer and as a boat owner; the owner uploads documents and registers a boat and captain.
- [ ] The administrator approves them, rejects a renewal with a note, and suspends and restores a boat.
- [ ] The owner publishes a trip; the customer finds it with the filters and opens it.
- [ ] The weather card shows the risk level, then the AI recommendation.
- [ ] Booking: the countdown starts near 10:00, keeps counting after visiting the passenger form, after a page refresh
      and after returning to the app, turns red under 2:00, and at 00:00 disables payment and offers the trips.
- [ ] Paying before the end confirms the booking.
- [ ] The owner cannot change the schedule of a booked trip or archive its boat; the refusal is explained.
- [ ] A cancellation by the owner shows the reason to the customer.
- [ ] A suspended boat or listing shows the warning on the customer's upcoming booking, and a past trip's completion on
      hold.
- [ ] With the AI service stopped, the trip page explains that the assessment is unavailable and offers a retry.
- [ ] No text overflows, layouts follow the reading direction, and every button works.

## Issue #14 acceptance review

| Requirement | Status | Evidence and limits |
|---|---|---|
| Unit tests for booking rules and role permissions | Met | `test_bookings.py`, `test_booking_holds.py`, `test_escrow.py`, `test_auth.py` |
| Backend API integration tests | Met | 933 backend tests against real PostgreSQL |
| Frontend widget and screen tests | Met | 431 Flutter tests |
| End-to-end listing approval, booking, trip completion and rating | Met | Automated through the API (`test_lifecycle.py`); in the browser, approval to payment with the real system, and completion and rating with throwaway data |
| Concurrent capacity updates and invalid data | Met | Races between independent PostgreSQL connections and invalid input (`test_bookings.py`, `test_booking_holds.py`, `test_escrow.py`) |
| Bugs and regression results recorded | Met | "Defects found and fixed" above |
| Critical workflows pass on target devices | **Partly met** | Passed on the web in Chrome, on phone and desktop sizes. Android and Windows builds were never made or tested |
| No outstanding critical data or authorization bugs | Met | None known after the tests and review above |
| Test evidence is documented | Met | This document |
