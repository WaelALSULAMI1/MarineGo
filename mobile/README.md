# MarineGo Frontend

Flutter application for MarineGo. Target: mobile-first, responsive, Arabic-first interface.

## Requirements

- Flutter SDK 3.50 or later (Dart 3.14+)
- Android Studio with an Android emulator, or Chrome for web

Verify the installation with `flutter doctor`.

## First-time setup

The application source (`lib/`, `test/`, `pubspec.yaml`) is committed; the platform folders are generated locally once:

```powershell
cd mobile
flutter create --org sa.edu.kau --project-name marinego --platforms android,ios,web .
flutter pub get
```

`flutter create` keeps existing files, so `lib/main.dart` and `pubspec.yaml` are not overwritten. Commit the generated platform folders afterwards.

## Run

```powershell
flutter run
```

## Test

```powershell
flutter test
flutter analyze
```

## Dependencies

| Package | Purpose | License |
|---|---|---|
| material_ui | Material Design widgets (standalone package replacing `package:flutter/material.dart` since Flutter 3.50) | BSD-3-Clause |
| flutter_lints (dev) | Recommended lint rules | BSD-3-Clause |
