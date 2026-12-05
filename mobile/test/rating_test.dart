// Issue #12: rating a completed trip, and the operator's rating before booking.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:marinego/l10n/app_localizations.dart';
import 'package:marinego/screens/my_bookings_screen.dart';
import 'package:marinego/services/api_client.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/trip_card.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The fake backend, plus the rating endpoint as the server answers it: stored once, then no longer rateable.
Future<List<Map<String, dynamic>>> start(
  WidgetTester tester, {
  List<Map<String, dynamic>> bookings = const [],
  List<Map<String, dynamic>>? trips,
  bool inEnglish = false,
}) async {
  final backend = FakeBackend(profile: profileJson(), trips: trips ?? [bookableTripJson()])..bookings.addAll(bookings);
  final ratings = <Map<String, dynamic>>[];
  final client = ApiClient(
    baseUrl: testBaseUrl,
    httpClient: MockClient((request) async {
      if (!request.url.path.endsWith('/rating')) {
        return backend.handle(request);
      }
      ratings.add(jsonDecode(request.body) as Map<String, dynamic>);
      final booking = backend.bookings.single
        ..['rating'] = ratings.last['rating']
        ..['can_rate'] = false;
      return jsonResponse(booking, 201);
    }),
  );
  await pumpApp(tester, size: const Size(800, 3000), apiClient: client, authService: FakeAuthService(signedIn: true));
  if (inEnglish) {
    await tap(tester, find.byType(LanguageButton));
  }
  return ratings;
}

Future<void> openBooking(WidgetTester tester, AppLocalizations l10n) async {
  await tap(tester, find.byTooltip(l10n.myBookings));
  await tap(tester, find.byType(BookingTile));
}

Finder starsLabelled(String label) =>
    find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.label == label);

Map<String, dynamic> completedBooking({int? rating}) => {
      ...bookingJson(status: 'completed', departure: '2025-01-05T17:00:00+03:00', canCancel: false),
      'rating': rating,
      'can_rate': rating == null,
    };

void main() {
  for (final status in ['pending', 'confirmed', 'cancelled']) {
    testWidgets('a $status booking cannot be rated', (tester) async {
      await start(tester, bookings: [bookingJson(status: status, canCancel: status != 'cancelled')]);
      await openBooking(tester, arabic);
      expect(find.text(arabic.rateTrip), findsNothing);
    });
  }

  for (final (l10n, inEnglish) in [(arabic, false), (english, true)]) {
    testWidgets('a completed trip is rated once with the chosen stars (${l10n.localeName})', (tester) async {
      final ratings = await start(tester, bookings: [completedBooking()], inEnglish: inEnglish);
      await openBooking(tester, l10n);

      await tap(tester, find.widgetWithText(FilledButton, l10n.rateTrip));
      final submit = find.widgetWithText(FilledButton, l10n.submitRating);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);  // nothing chosen yet
      await tap(tester, find.byTooltip(l10n.starsOutOfFive(4)));
      await tap(tester, submit);

      expect(ratings, [{'rating': 4}]);
      expect(find.text(l10n.ratingThanks), findsOneWidget);
      expect(find.text(l10n.yourRating), findsOneWidget);
      expect(starsLabelled(l10n.starsOutOfFive(4)), findsOneWidget);
      expect(find.widgetWithText(FilledButton, l10n.rateTrip), findsNothing);
      expect(Directionality.of(tester.element(find.text(l10n.yourRating))),
          inEnglish ? TextDirection.ltr : TextDirection.rtl);
    });

    testWidgets('trip details show the operator rating (${l10n.localeName})', (tester) async {
      await start(tester, trips: [
        {...bookableTripJson(), 'operator_rating_average': '4.5', 'operator_rating_count': 2},
      ], inEnglish: inEnglish);
      await tap(tester, find.byType(TripCard).first);

      final average = NumberFormat.decimalPatternDigits(locale: l10n.localeName, decimalDigits: 1).format(4.5);
      expect(find.text(l10n.operatorRatingLabel), findsOneWidget);
      expect(find.text(l10n.operatorRating(average, 2)), findsOneWidget);
    });
  }

  testWidgets('an existing rating is shown without the rating action', (tester) async {
    await start(tester, bookings: [completedBooking(rating: 5)]);
    await openBooking(tester, arabic);

    expect(find.text(arabic.yourRating), findsOneWidget);
    expect(starsLabelled(arabic.starsOutOfFive(5)), findsOneWidget);
    expect(find.widgetWithText(FilledButton, arabic.rateTrip), findsNothing);
  });

  testWidgets('an operator without ratings says so', (tester) async {
    await start(tester);
    await tap(tester, find.byType(TripCard).first);
    expect(find.text(arabic.operatorNoRatings), findsOneWidget);
  });
}
