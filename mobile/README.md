# MarineGo Frontend

Flutter application for MarineGo: mobile-first, responsive, Arabic-first (RTL) with English support. The screens follow the CPIT498 sample interfaces (final presentation, "Mobile App Interfaces — Sample").

## Requirements

- Flutter SDK 3.50 or later (Dart 3.14+)
- Chrome for web, or Android Studio with an Android emulator

Verify the installation with `flutter doctor`.

## Run

Start the backend first (see [backend/README.md](../backend/README.md)), then:

```powershell
cd mobile
flutter pub get
flutter run -d chrome --web-port=5000
```

Always use the same port. The browser keeps the Firebase sign-in session per origin (host and port), so a run on a random port looks like a different website and the user appears signed out.

The app calls `GET /health` on the backend and shows whether it is reachable. The backend address defaults to `http://localhost:8000` and can be changed at build time:

```powershell
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

An Android emulator reaches the host computer through `10.0.2.2`. The backend allows browser requests only from `localhost` and `127.0.0.1` origins (local development).

### Sign-in (Firebase Authentication)

Without Firebase settings the app still runs and trips can be browsed; the account screen says sign-in is not available.

**Local Firebase Auth Emulator** (no Firebase project needed). Start the emulator and configure the backend as described in [backend/README.md](../backend/README.md#authentication-and-roles), then:

```powershell
flutter run -d chrome --web-port=5000 --dart-define=FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
```

The app then uses the demo project `demo-marinego`. Accounts live only in the emulator and are lost when it stops.

**Real Firebase project.** Copy `firebase_config.example.json` to `firebase_config.json` (ignored by Git), fill in the values of the project's Web app from the Firebase console, then:

```powershell
flutter run -d chrome --dart-define-from-file=firebase_config.json
```

These client values identify the project but are not secret; access is controlled by Firebase Authentication and by the backend. Do not put service account keys or passwords in this file.

## Test

```powershell
flutter analyze
flutter test
```

## What is implemented

The app contains no business rules of its own that the server does not check again: buttons and sections only reflect what the server allows, and the backend checks the token, the role and every booking and payment rule on every request. Arabic (default, right to left) and English are supported throughout; times are Saudi Arabia local time.

- **Browse and trip details** (Issues #4 and #8): trips from `GET /trips` with search, filters (marina, trip type, booking type, price, capacity) and a responsive grid; trip details with operator, rating average, amenities, the marina's map link and a share button. A shared link (`/#/trips/<id>`) opens that trip.
- **Accounts** (Issue #5): sign-up and sign-in with Firebase Authentication. Sign-up creates the profile through `POST /me` as a customer or a boat owner; the administrator role is never offered in the app.
- **Booking, passengers and simulated payment** (Issues #8, #9 and #11): customers choose a date and party size, confirm the booking, enter every passenger's details and then make a **simulated payment** (every payment area is labelled "DEMO · SIMULATION"; no card or money is involved). While a booking is unpaid, the payment card counts down the time left to pay (MM:SS, red under two minutes) from the server's `hold_seconds_left`, measuring the time since with a `Stopwatch` instead of the device clock, so a wrong device clock or reopening the screen does not change it; the booking is reloaded when the app comes back to the foreground and when the time runs out. Payment is then disabled and the app explains that the seats were released, with a way back to the trips; the server still decides. An upcoming booking whose trip no longer meets the verification requirements shows a warning above the details, with the existing cancellation (full refund of a held payment); a trip that is under review, or whose owner or boat is, says that it cannot be confirmed yet and the payment stays held. They can cancel before departure, confirm completion after the trip, or report a problem.
- **Ratings** (Issue #12): 1–5 stars for a completed booking, once.
- **Notifications** (Issue #13): a bell with the unread count and a list of booking notifications, loaded from the server when shown; there are no push notifications.
- **Weather** (Issue #10): the trip page shows the hourly forecast for the chosen date, the AI risk level and, loaded afterwards, the AI recommendation, with the source attribution. See [docs/ai-evaluation.md](../docs/ai-evaluation.md) for what the assessment can and cannot claim.
- **Boat owners** (Issues #6 and #11): a dashboard with listing counts; verification of the owner's identity document, boats and captains; a three-tab listing form (details, amenities, review and publish) where a draft is published directly once the verification requirements hold; and a passenger list per listing, where the owner confirms finished trips or cancels a booking with a reason.
- **Administrators** (Issues #7 and #11): verification requests, owner, boat and document review with decision history, and suspension or restoration of owners, boats and listings.

The six showcase trips seeded for development are marked "Showcase" and cannot be booked. Owners choose one of the bundled photos as a cover image; photo uploads are not implemented.

## Structure

```text
lib/
├── main.dart     # Entry point
├── app.dart      # MaterialApp, theme, language and shared-link routes
├── l10n/         # ARB translations, generated AppLocalizations and message helpers
├── theme/        # Colours, spacing and theme from the CPIT498 design
├── models/       # Data parsed from the API's JSON
├── services/     # API client, Firebase sign-in, session state, validators and document file checks
├── screens/      # Customer, boat owner and administrator screens
└── widgets/      # Reusable widgets
assets/images/    # Trip photos (sources in docs/image-sources.md)
```

To add or change text, edit `lib/l10n/app_en.arb` and `lib/l10n/app_ar.arb`, then run `flutter gen-l10n` (also run automatically by `flutter pub get`).

When the ARB files have changed since the last build, `flutter build web` can delete the generated `lib/l10n/app_localizations*.dart` files, which are checked in. Run `flutter gen-l10n` after the build, and check `git status` before committing:

```powershell
flutter build web
flutter gen-l10n
git status --short lib/l10n
```

No generated file should be listed as deleted (` D`).

## Dependencies

| Package | Purpose | License |
|---|---|---|
| material_ui | Material Design widgets and localizations (replaces `package:flutter/material.dart` since Flutter 3.50) | BSD-3-Clause |
| flutter_localizations | Flutter's official localization support | BSD-3-Clause |
| intl | Message formatting and plurals for generated localizations | BSD-3-Clause |
| http | HTTP client for the backend API | BSD-3-Clause |
| file_picker | Choose document files on the device and save downloaded ones (Android, web, Windows) | MIT |
| url_launcher | Opens Google Maps links | BSD-3-Clause |
| firebase_core, firebase_auth | Firebase Authentication (official FlutterFire plugins) | BSD-3-Clause |
| flutter_lints (dev) | Recommended lint rules | BSD-3-Clause |

Photos are from Unsplash under the Unsplash License; see [docs/image-sources.md](../docs/image-sources.md).
