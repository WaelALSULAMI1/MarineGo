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

The app calls `GET /health` on the backend when it opens and tells the user, with a retry, only if it cannot be reached; a debug build writes the address and the result to the console. The backend address defaults to `http://localhost:8000` and can be changed at build time:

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

### Quick demo sign-in (local demonstrations only)

The sign-in screen can offer one-tap sign-in as a customer, a boat owner and an administrator, using accounts that already exist in the Firebase project and PostgreSQL. It is the normal email and password sign-in with the fields filled in: Firebase checks the password, and the role comes from the server, not from the button. Nobody is signed in until a button is tapped.

1. Copy `demo_accounts.example.json` to `demo_accounts.json` (ignored by Git) and fill in the email and password of one account per role. An account left empty is not offered.
2. Check that Git ignores the file: `git check-ignore demo_accounts.json` must print its name.
3. Run the app with both files:

```powershell
flutter run -d chrome --web-hostname=localhost --web-port=5000 --dart-define-from-file=firebase_config.json --dart-define-from-file=demo_accounts.json
```

To turn it off, leave out the second file or set `DEMO_SIGN_IN` to `"false"`; without it the app has no quick sign-in. To switch accounts, open **Account**, sign out and choose another one.

**Never publish a debug build made with this file.** A debug build contains the passwords, and hiding the buttons would not protect them. Release and profile builds cannot contain them: the list is a compile-time constant that is empty outside debug mode (`lib/services/demo_accounts.dart`), so the compiler drops the values even if the file is passed by mistake. Do not upload the output of `flutter build web --debug` or `flutter run` anywhere.

## Running a demonstration

Start in this order, each in its own PowerShell window, and keep the windows open. An internet connection is needed for Firebase, Open-Meteo and, on the web, the Arabic font and rendering engine.

1. **PostgreSQL**: normally already running as a Windows service.
2. **AI service** (about 25 seconds until `ready`): the command is in [backend/README.md](../backend/README.md#run).
3. **Backend**, from `backend`. If sign-in returns `503`, see the antivirus note in [backend/README.md](../backend/README.md#run):

   ```powershell
   $env:REQUESTS_CA_BUNDLE = "$PWD\local-ca.pem"   # only with antivirus HTTPS scanning
   .\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000
   ```

   `http://127.0.0.1:8000/health/db` must answer `connected`.
4. **App**, from `mobile`, with the quick demo sign-in command above. The first load of a debug build can take a while, longer when antivirus software scans it, so load the page before the audience arrives.

The AI service, the backend and the app listen on this computer only. To change role, open **Account**, sign out and choose another button.

| Role | What to show |
|---|---|
| Customer | Filters, a trip with its weather risk and recommendation; book it, watch the 10-minute countdown, add passengers (`DEMO…` IDs), make the simulated payment; cancel for a refund; notifications; after the trip's end, confirm it and rate it |
| Boat owner | My Verification, boats and captains, listings, the passenger list; after the trip's end, **Confirm trip completed** (before the customer does) |
| Administrator | Requests, a document preview, approving or rejecting with a note, suspending and restoring a trip |

Completion and rating need a trip that has really ended: pay for a booking of the next day's trip beforehand, and confirm it once its return time has passed. Cancel a booking you no longer need; an unpaid one is released after 10 minutes.

**If something stops:** the app keeps the user signed in and offers **Retry**. Start the stopped window's command again, then retry. Without the AI service, the trip page still shows the forecast and says that the assessment is unavailable.

**Stopping:** press `q` in the app's window and `Ctrl+C` in the backend's and AI service's. PostgreSQL can keep running.

## Test

```powershell
flutter analyze
flutter test
```

## Start-up, icons and errors

- **Splash screen** (`lib/screens/splash_screen.dart`, started by `startApp` in `lib/main.dart`): the MarineGo sailboat on navy while Firebase starts and a saved session is restored, then the trips screen with the user already signed in or not. It adds no delay of its own. If Firebase does not answer in 15 seconds or the profile in 6, the app opens anyway. On the web, `web/index.html` shows the same layout while the app downloads; on Android, the launch screen uses the same mark and colour.
- **App icon**: the sailboat of the app header (`Icons.sailing`, from Google's Material Icons, Apache License 2.0) in cyan `#00B4D8` on navy `#0A1628`. Files: `web/favicon.png` and `web/icons/`, `android/app/src/main/res/mipmap-*` with a vector for adaptive icons, and `windows/runner/resources/app_icon.ico`. They were made once from the font's own outline; no icon package is used.
- **Errors**: `ApiClient` turns every failure into an `ApiException` with the status and the server's `detail`, or no status when the server could not be reached in time. The functions in `lib/l10n/*_messages.dart` turn it into Arabic or English text; the raw error is never shown. A `401` or an expired Firebase session signs the user out with a notice. A network failure, a server error or a busy Firebase does not: the session is kept and can be retried.

## What is implemented

The app contains no business rules of its own that the server does not check again: buttons and sections only reflect what the server allows, and the backend checks the token, the role and every booking and payment rule on every request. Arabic (default, right to left) and English are supported throughout; times are Saudi Arabia local time.

- **Browse and trip details** (Issues #4 and #8): trips from `GET /trips` with search, filters (marina, trip type, booking type, price, capacity) and a responsive grid; trip details with operator, rating average, amenities, the marina's map link and a share button. A shared link (`/#/trips/<id>`) opens that trip.
- **Accounts** (Issue #5): sign-up and sign-in with Firebase Authentication. Sign-up creates the profile through `POST /me` as a customer or a boat owner; the administrator role is never offered in the app.
- **Booking, passengers and simulated payment** (Issues #8, #9 and #11): customers choose a date and party size, confirm the booking, enter every passenger's details and then make a **simulated payment** (no card or money is involved; the payment confirmation says that no real payment is processed). While a booking is unpaid, the payment card counts down the time left to pay (MM:SS, red under two minutes) from the server's `hold_seconds_left`, measuring the time since with a `Stopwatch` instead of the device clock, so a wrong device clock or reopening the screen does not change it; the booking is reloaded when the app comes back to the foreground and when the time runs out. Payment is then disabled and the app explains that the seats were released, with a way back to the trips; the server still decides. An upcoming booking whose trip no longer meets the verification requirements shows a warning above the details, with the existing cancellation (full refund of a held payment); a trip that is under review, or whose owner or boat is, says that it cannot be confirmed yet and the payment stays held. They can cancel before departure, confirm completion after the trip, or report a problem.
- **Ratings** (Issue #12): 1–5 stars for a completed booking, once.
- **Notifications** (Issue #13): a bell with the unread count and a list of booking notifications, loaded from the server when shown; there are no push notifications.
- **Weather** (Issue #10): the trip page shows the hourly forecast for the chosen date, the AI risk level and, loaded afterwards, the AI recommendation, with the source attribution. See [docs/ai-evaluation.md](../docs/ai-evaluation.md) for what the assessment can and cannot claim.
- **Boat owners** (Issues #6 and #11): a dashboard with listing counts; verification of the owner's identity document, boats and captains; a three-tab listing form (details, amenities, review and publish) where a draft is published directly once the verification requirements hold; and a passenger list per listing, where the owner confirms finished trips or cancels a booking with a reason.
- **Administrators** (Issues #7 and #11): verification requests, owner, boat and document review with decision history, and suspension or restoration of owners, boats and listings.

The six showcase trips seeded for development cannot be booked; their pages show "Not available for booking". Owners choose one of the bundled photos as a cover image; photo uploads are not implemented.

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
