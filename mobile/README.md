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
flutter run -d chrome
```

The app calls `GET /health` on the backend and shows whether it is reachable. The backend address defaults to `http://localhost:8000` and can be changed at build time:

```powershell
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

An Android emulator reaches the host computer through `10.0.2.2`. The backend allows browser requests only from `localhost` and `127.0.0.1` origins (local development).

## Test

```powershell
flutter analyze
flutter test
```

## What is implemented

- Browse screen: trips loaded from `GET /trips`, with search, category filters, a responsive grid (1, 2 or 3 columns) and backend connection status. It shows a loading indicator, an error with a retry button when the backend cannot be reached, and a "no trips" message when the database has none.
- Trip details screen: loaded from `GET /trips/{id}`, showing price, capacity, departure and return times, duration, operator, description, the marina with its Google Maps link, and a weather assistant placeholder.
- Arabic (default) and English with a language switch; layout direction follows the language. Interface text comes from the ARB files; trip text comes from the database in Arabic, with English shown when a translation exists.

The app contains no trip data of its own: if the backend is down, no trips are shown. During development, the database's six showcase trips (see [database/README.md](../database/README.md)) are marked "Showcase" and cannot be booked. Booking, payment, live weather, document verification and login are not implemented yet; the booking button is disabled and the weather card is labelled "coming soon". Times are shown in Saudi Arabia local time.

## Structure

```text
lib/
├── main.dart             # Entry point
├── app.dart              # MaterialApp, theme and language state
├── l10n/                 # ARB translations, generated AppLocalizations and formatters
├── theme/app_theme.dart  # Colours, spacing and theme from the CPIT498 design
├── models/trip.dart      # Trip, TripDetails and TripCategory parsed from API JSON
├── services/api_client.dart  # /health, /trips and /trips/{id}
├── screens/              # Home (browse) and trip details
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
| url_launcher | Opens Google Maps links | BSD-3-Clause |
| flutter_lints (dev) | Recommended lint rules | BSD-3-Clause |

Photos are from Unsplash under the Unsplash License; see [docs/image-sources.md](../docs/image-sources.md).
