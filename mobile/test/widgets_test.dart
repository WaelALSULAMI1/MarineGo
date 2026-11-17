import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/l10n/formatters.dart';
import 'package:marinego/widgets/marina_location_card.dart';
import 'package:marinego/widgets/trip_image.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

const suppliedMapsUrl = 'https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8?g_st=iw';

void main() {
  group('trip images', () {
    testWidgets('every cover image in the showcase seed is a bundled asset', (tester) async {
      final seed = File('../database/seeds/showcase_trips.sql').readAsStringSync();
      final coverImages = RegExp(r"'([a-z0-9_]+\.jpg)'").allMatches(seed).map((match) => match[1]!).toSet();

      expect(coverImages, hasLength(6));
      for (final image in coverImages) {
        final data = await rootBundle.load('assets/images/$image');
        expect(data.lengthInBytes, greaterThan(0), reason: image);
      }
    });

    for (final path in ['assets/images/missing.jpg', null]) {
      testWidgets('shows a placeholder when the image is ${path ?? 'not set'}', (tester) async {
        await tester.pumpWidget(localizedTestApp(
          SizedBox(width: 300, height: 200, child: TripImage(assetPath: path)),
        ));
        await tester.pumpAndSettle();

        expect(find.byType(TripImagePlaceholder), findsOneWidget);
        expect(find.bySemanticsLabel(arabic.imageUnavailable), findsOneWidget);
      });
    }
  });

  group('marina location', () {
    testWidgets('opens the exact supplied Google Maps link', (tester) async {
      Uri? opened;
      await tester.pumpWidget(localizedTestApp(
        MarinaLocationCard(
          marinaName: 'مرسى البحر الأحمر، أبحر الشمالية، جدة',
          mapsUrl: suppliedMapsUrl,
          openUrl: (url) async {
            opened = url;
            return true;
          },
        ),
      ));

      expect(find.text('مرسى البحر الأحمر، أبحر الشمالية، جدة'), findsOneWidget);
      await tester.tap(find.text(arabic.openInGoogleMaps));
      await tester.pumpAndSettle();

      expect(opened.toString(), suppliedMapsUrl);
      expect(find.text(arabic.mapOpenFailed), findsNothing);
    });

    testWidgets('tells the user when Google Maps cannot be opened', (tester) async {
      await tester.pumpWidget(localizedTestApp(
        MarinaLocationCard(marinaName: 'Red Sea Marina', mapsUrl: suppliedMapsUrl, openUrl: (url) async => false),
        locale: const Locale('en'),
      ));

      await tester.tap(find.text(english.openInGoogleMaps));
      await tester.pumpAndSettle();

      expect(find.text(english.mapOpenFailed), findsOneWidget);
    });

    testWidgets('hides the map button when no link is stored', (tester) async {
      await tester.pumpWidget(localizedTestApp(const MarinaLocationCard(marinaName: 'Test marina', mapsUrl: null)));

      expect(find.text(arabic.openInGoogleMaps), findsNothing);
      expect(find.text(arabic.locationLinkUnavailable), findsOneWidget);
    });
  });

  group('formatting', () {
    testWidgets('formats times, durations and prices in both languages', (tester) async {
      await tester.pumpWidget(localizedTestApp(const SizedBox()));

      expect(formatTime(const TimeOfDay(hour: 17, minute: 0), arabic), '5:00 م');
      expect(formatTime(const TimeOfDay(hour: 5, minute: 30), english), '5:30 AM');
      expect(formatDuration(arabic, 120), 'ساعتان');
      expect(formatDuration(arabic, 45), '45 دقيقة');
      expect(formatDuration(english, 90), '1 hour 30 minutes');
      expect(formatPrice(1500, 'en'), '1,500');
      expect(formatPrice(99.5, 'ar'), '99.50');
    });
  });
}
