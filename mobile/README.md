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

- Browse screen: trips loaded from `GET /trips`, with search, category filters, a responsive grid (1, 2 or 3 columns) and backend connection status. It shows a loading indicator, an error with a retry button when the backend cannot be reached, and a "no trips" message when the database has none.
- Trip details screen: loaded from `GET /trips/{id}`, showing price, capacity, departure and return times, duration, operator, description, the marina with its Google Maps link, and a weather assistant placeholder.
- Arabic (default) and English with a language switch; layout direction follows the language. Interface text comes from the ARB files; trip text comes from the database in Arabic, with English shown when a translation exists.
- Account screen (person icon in the browse screen's top bar): email/password sign-in and sign-up with Firebase Authentication, sessions that survive app restarts, and sign-out. The sign-up form collects the full name, email, password and confirmation, the account type (customer or boat owner) and, for boat owners, the business name; the Firebase account is created first and the profile is then stored in PostgreSQL through `POST /me`. If that second step fails, a completion screen shows the typed details again with the reason, so they can be saved with one tap once the server is reachable. The administrator role is never offered in the app. The signed-in screen shows the role, whether the email is verified, and a role-specific section: boat owners see their verification status (new boat owners start unverified) and listing counts, administrators see items awaiting review. Trip browsing does not require an account.
- Personalized greeting: once the profile is loaded from `GET /me`, the browse screen greets the user by first name ("أهلاً، محمد 👋" / "Welcome, Mohammed 👋"). It follows the selected language and disappears as soon as the user signs out.
- Form checks before anything is sent: a valid email address (spaces around it are removed), a password of 8 to 128 characters with at least one letter and one number for new accounts, a matching confirmation, and names of 2 to 150 characters made of letters in any script (Arabic, English, accents and diacritics) with spaces, hyphens, apostrophes and periods; business names may also contain digits. Names are trimmed and repeated spaces are collapsed, and the backend applies the same rules again. Sign-in only checks that a password was entered. Firebase errors are shown as translated messages; a wrong password and an unknown email give the same message.

- Boat owner dashboard (Issue #6): opened automatically after a boat owner signs in or completes sign-up, from the dashboard icon in the browse screen's top bar, or from the account screen. It greets the owner, shows the business name, counts of all listings and of each status, and the owner's listings from `GET /owner/listings`, with loading, empty and error states and pull-to-refresh.
- Listing form: create and edit listings with title, optional English title, trip type, description and optional English description, how the trip is sold (shared seats priced per person, or full charter priced for the whole boat), price, capacity, optional boat details, departure marina with optional English name and Google Maps link, usual departure and return time, and an optional illustrative cover photo chosen from the bundled photos. Each field is checked in the app with the same rules the server applies (Arabic-Indic digits are accepted for numbers), errors are shown in the selected language, and the save button cannot send twice.
- Listing page: status with an explanation, the listing details, and only the actions the server allows for its status (edit, submit for review, withdraw, archive, restore, delete draft). Submitting, archiving and deleting ask for confirmation. Showcase listings are read-only. Owners cannot approve their own listings; administrator review is Issue #7.
- Listing documents: the listing page has a Documents card with the four required documents (owner ID, captain licence, boat licence, boat registration). Owners pick a PDF, JPEG or PNG file (up to 5 MB) from the device, the app checks the size and the file's own content before sending it, asks for an optional expiry date, and shows progress while uploading. Each document shows its file name, size, upload and expiry dates and review status, with replace, delete (confirmed), download (saved through the system save dialog) and, for images, an in-app preview. Changes are only offered while the listing is a draft or rejected, and the listing explains which documents are still missing before it can be submitted. Downloads use the signed-in owner's token; there are no public document links.

- Bookings, passengers and simulated payment (Issues #8, #9 and #11): customers book a departure, add every passenger's details, then make a **simulated payment** that MarineGo holds (no card, no money; every payment area is labelled "DEMO · SIMULATION" in Arabic and English). The booking details screen shows the payment state (awaiting payment, held, released, refunded, nothing charged) with what it means: the boat owner does not receive the payment until, after the trip, the owner and then the customer confirm it took place; a cancellation before departure refunds it in full; a reported problem keeps it held for review. Boat owners see each booking's payment state in their passenger list, confirm finished trips (which never releases the payment by itself) and can cancel a booking with a reason that is sent to the customer.

The app contains no trip data of its own: if the backend is down, no trips are shown. During development, the database's six showcase trips (see [database/README.md](../database/README.md)) are marked "Showcase" and cannot be booked. Photo uploads are not implemented: owners choose one of the bundled photos. The role sections and buttons only reflect what the server allows; the backend checks the token, the role and every booking and payment rule on every request. Times are shown in Saudi Arabia local time.

## Structure

```text
lib/
├── main.dart             # Entry point
├── app.dart              # MaterialApp, theme and language state
├── l10n/                 # ARB translations, generated AppLocalizations and formatters
├── theme/app_theme.dart  # Colours, spacing and theme from the CPIT498 design
├── models/               # Trip, owner listing and user profile data parsed from API JSON
├── services/
│   ├── api_client.dart          # Backend requests (trips, profile, role summaries, owner listings)
│   ├── auth_service.dart        # Firebase Authentication setup and error codes
│   ├── auth_controller.dart     # Session state: signed out, profile setup, signed in
│   ├── validators.dart          # Email, password and name rules
│   ├── listing_validators.dart  # Listing field rules, matching backend/app/listings.py
│   └── document_files.dart      # File picking, saving and PDF/JPEG/PNG checks for listing documents
├── screens/              # Home (browse), trip details, account, sign-in/sign-up, owner dashboard,
│                         # owner listing page and listing form
└── widgets/              # Reusable widgets
assets/images/            # Trip photos (sources in docs/image-sources.md)
```

To add or change text, edit `lib/l10n/app_en.arb` and `lib/l10n/app_ar.arb`, then run `flutter gen-l10n` (also run automatically by `flutter pub get`).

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
