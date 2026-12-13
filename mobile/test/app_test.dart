import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:marinego/screens/home_screen.dart';
import 'package:marinego/services/api_client.dart';
import 'package:marinego/services/auth_controller.dart';
import 'package:marinego/screens/trip_details_screen.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/trip_card.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

class SwitchableBackend {
  bool tripsWork = true;
  bool detailsWork = true;
  int tripListRequests = 0;

  late final client = ApiClient(
    baseUrl: testBaseUrl,
    httpClient: MockClient((request) async {
      final path = request.url.path;
      if (path == '/health') {
        return jsonResponse({'status': 'ok'});
      }
      if (path == '/trips') {
        tripListRequests++;
        return tripsWork ? jsonResponse(sampleTrips) : jsonResponse({'detail': 'unavailable'}, 503);
      }
      if (path == '/trips/filters') {
        return jsonResponse(filterOptionsJson(sampleTrips));
      }
      return detailsWork ? jsonResponse(detailsJson(sampleTrips.first)) : jsonResponse({'detail': 'unavailable'}, 503);
    }),
  );
}

TextDirection directionOf(WidgetTester tester, Type screen) {
  return Directionality.of(tester.element(find.byType(screen)));
}

Future<void> switchLanguage(WidgetTester tester) async {
  await tester.tap(find.byType(LanguageButton));
  await tester.pumpAndSettle();
}

Future<void> openFirstTrip(WidgetTester tester) async {
  await tester.tap(find.byType(TripCard).first);
  await tester.pumpAndSettle();
}

void main() {
  group('language', () {
    testWidgets('starts in Arabic with a right-to-left layout', (tester) async {
      await pumpApp(tester);

      expect(directionOf(tester, HomeScreen), TextDirection.rtl);
      expect(find.text(arabic.homeTagline), findsOneWidget);
      expect(find.text('رحلة غروب بالقارب الشراعي'), findsOneWidget);
      expect(find.text('5:00 م – 8:00 م'), findsOneWidget);
      expect(find.text('3 ساعات'), findsOneWidget);
      final searchField = tester.getRect(find.byType(TextField));
      expect(tester.getCenter(find.byIcon(Icons.search)).dx, greaterThan(searchField.center.dx));
    });

    testWidgets('switches to English left-to-right and back', (tester) async {
      await pumpApp(tester);

      await switchLanguage(tester);

      expect(directionOf(tester, HomeScreen), TextDirection.ltr);
      // A trip has one title, shown as its operator wrote it in every language.
      expect(find.text('رحلة غروب بالقارب الشراعي'), findsOneWidget);
      expect(find.text('Red Sea Marina, North Obhur, Jeddah'), findsOneWidget);
      expect(find.text('5:00 PM – 8:00 PM'), findsOneWidget);
      expect(find.text('3 hours'), findsOneWidget);
      expect(find.text('SAR 150'), findsOneWidget);
      final searchField = tester.getRect(find.byType(TextField));
      expect(tester.getCenter(find.byIcon(Icons.search)).dx, lessThan(searchField.center.dx));

      await switchLanguage(tester);

      expect(directionOf(tester, HomeScreen), TextDirection.rtl);
      expect(find.text('150 ر.س'), findsOneWidget);
    });

    testWidgets('trip details follow the selected language', (tester) async {
      await pumpApp(tester);
      await openFirstTrip(tester);

      expect(find.text('شراع الأفق'), findsOneWidget);
      await switchLanguage(tester);

      expect(directionOf(tester, TripDetailsScreen), TextDirection.ltr);
      expect(find.text('إبحار هادئ على طول الساحل.'), findsOneWidget);
      expect(find.text(english.amenityDrinks), findsOneWidget);
      expect(find.text(english.amenitiesPriceNote), findsOneWidget);
      expect(find.text('Horizon Sail'), findsOneWidget);
      expect(find.text('5:00 PM'), findsOneWidget);
      expect(find.text('8:00 PM'), findsOneWidget);
    });
  });

  group('loading trips from the API', () {
    testWidgets('shows the trips returned by the backend', (tester) async {
      await pumpApp(tester);

      expect(find.byType(TripCard), findsNWidgets(sampleTrips.length));
      expect(find.text(arabic.tripsFound(sampleTrips.length)), findsOneWidget);
      expect(find.text(arabic.showcaseBadge), findsNWidgets(sampleTrips.length));
    });

    testWidgets('shows a loading indicator until the response arrives', (tester) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = fakeApiClient();
      final auth = AuthController(authService: null, apiClient: client);
      await tester.pumpWidget(localizedTestApp(HomeScreen(apiClient: client, auth: auth, onToggleLanguage: () {})));

      expect(find.text(arabic.loadingTrips), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text(arabic.loadingTrips), findsNothing);
      expect(find.byType(TripCard), findsNWidgets(sampleTrips.length));
    });

    testWidgets('shows a clean empty state when the database has no trips', (tester) async {
      await pumpApp(tester, apiClient: fakeApiClient(trips: []));

      expect(find.byType(TripCard), findsNothing);
      expect(find.text(arabic.noTripsAvailable), findsOneWidget);
    });

    testWidgets('shows an error without fallback trips, then loads them on retry', (tester) async {
      final backend = SwitchableBackend()..tripsWork = false;
      await pumpApp(tester, apiClient: backend.client);

      expect(find.byType(TripCard), findsNothing);
      expect(find.text(arabic.tripsLoadFailed), findsOneWidget);

      backend.tripsWork = true;
      await tester.tap(find.widgetWithText(OutlinedButton, arabic.retry));
      await tester.pumpAndSettle();

      expect(backend.tripListRequests, 2);
      expect(find.text(arabic.tripsLoadFailed), findsNothing);
      expect(find.byType(TripCard), findsNWidgets(sampleTrips.length));
    });

    testWidgets('a disconnected backend shows both connection and trip errors', (tester) async {
      await pumpApp(tester, apiClient: fakeApiClient(tripsStatus: 503, healthStatus: 503));

      expect(find.text(arabic.serverUnavailable), findsOneWidget);
      expect(find.text(arabic.tripsLoadFailed), findsOneWidget);
      expect(find.byType(TripCard), findsNothing);
    });
  });

  group('browse filters', () {
    testWidgets('filters that could not be loaded can be retried from the sheet', (tester) async {
      var failing = true;
      await pumpApp(tester, apiClient: ApiClient(
        baseUrl: testBaseUrl,
        httpClient: MockClient((request) async => failing && request.url.path == '/trips/filters'
            ? jsonResponse({'detail': 'Service temporarily unavailable'}, 503)
            : tripRoutes(request)),
      ));
      await tester.tap(find.text(arabic.filtersButton));
      await tester.pumpAndSettle();
      expect(find.text(arabic.filterOptionsFailed), findsOneWidget);

      failing = false;
      await tester.tap(find.text(arabic.retry));
      await tester.pumpAndSettle();
      expect(find.text(arabic.filterOptionsFailed), findsNothing);
      expect(find.text(arabic.filterMarina), findsOneWidget);
    });

    testWidgets('offers category chips only for loaded trip types', (tester) async {
      await pumpApp(tester);

      expect(find.byType(ChoiceChip), findsNWidgets(4));
      expect(find.widgetWithText(ChoiceChip, arabic.categoryWaterSports), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, arabic.categoryDiving));
      await tester.pumpAndSettle();
      expect(find.byType(TripCard), findsOneWidget);
      expect(find.text('رحلة غوص في الشعاب المرجانية'), findsOneWidget);
    });

    testWidgets('searches by title and marina, with a clear-filters empty state', (tester) async {
      await pumpApp(tester);

      await tester.enterText(find.byType(TextField), 'لليخوت');
      await tester.pump(searchDebounce);
      await tester.pumpAndSettle();
      expect(find.byType(TripCard), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pump(searchDebounce);
      await tester.pumpAndSettle();
      expect(find.text(arabic.noTripsFound), findsOneWidget);

      await tester.tap(find.text(arabic.clearFilters));
      await tester.pumpAndSettle();
      expect(find.byType(TripCard), findsNWidgets(sampleTrips.length));
    });
  });

  group('trip details', () {
    testWidgets('loads details from the API and returns to browse', (tester) async {
      await pumpApp(tester);
      await openFirstTrip(tester);

      expect(find.byType(TripDetailsScreen), findsOneWidget);
      expect(find.text('150 ر.س'), findsOneWidget);
      expect(find.text(arabic.passengers(12)), findsOneWidget);
      expect(find.text('5:00 م'), findsOneWidget);
      expect(find.text('8:00 م'), findsOneWidget);
      expect(find.text('3 ساعات'), findsOneWidget);
      expect(find.text(arabic.scheduleNote), findsOneWidget);
      expect(find.text(arabic.openInGoogleMaps), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(TripDetailsScreen), findsNothing);
    });

    testWidgets('shows minutes when the schedule is not whole hours', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('رحلة غوص في الشعاب المرجانية'));
      await tester.pumpAndSettle();

      expect(find.text('4 ساعات و30 دقيقة'), findsOneWidget);
      await switchLanguage(tester);
      expect(find.text('4 hours 30 minutes'), findsOneWidget);
    });

    testWidgets('showcase trips are clearly marked and cannot be booked', (tester) async {
      await pumpApp(tester);
      await openFirstTrip(tester);

      final bookingButton = tester.widget<ButtonStyleButton>(
        find.ancestor(of: find.text(arabic.bookingUnavailable), matching: find.bySubtype<ButtonStyleButton>()),
      );
      expect(bookingButton.onPressed, isNull);
      expect(find.text(arabic.weatherTitle), findsOneWidget);
      expect(find.text('لا تُظهر التوقعات ما يدعو للقلق.'), findsOneWidget);
    });

    testWidgets('only showcase trips say that their schedule is a sample', (tester) async {
      await pumpApp(tester, apiClient: FakeBackend(trips: [bookableTripJson()]).client);
      await tester.tap(find.byType(TripCard));
      await tester.pumpAndSettle();

      expect(find.text(arabic.scheduleNote), findsNothing);
      expect(find.text(arabic.saudiTimeNote), findsOneWidget);
    });

    testWidgets('non-showcase trips have no showcase marking', (tester) async {
      await pumpApp(tester, apiClient: fakeApiClient(trips: [tripJson(isShowcase: false)]));

      expect(find.text(arabic.showcaseBadge), findsNothing);
      await openFirstTrip(tester);
      expect(find.text(arabic.showcaseBadge), findsNothing);
    });

    testWidgets('shows an error with retry when details cannot be loaded', (tester) async {
      final backend = SwitchableBackend()..detailsWork = false;
      await pumpApp(tester, apiClient: backend.client);
      await openFirstTrip(tester);

      expect(find.text(arabic.tripLoadFailed), findsOneWidget);
      expect(find.text('شراع الأفق'), findsNothing);

      backend.detailsWork = true;
      await tester.tap(find.widgetWithText(OutlinedButton, arabic.retry));
      await tester.pumpAndSettle();

      expect(find.text(arabic.tripLoadFailed), findsNothing);
      expect(find.text('شراع الأفق'), findsOneWidget);
    });
  });

  group('server connection', () {
    testWidgets('a reachable server is not mentioned, and its address is never shown', (tester) async {
      await pumpApp(tester);

      expect(find.byType(Card).evaluate().length, sampleTrips.length); // only the trips, no status card
      expect(find.textContaining(testBaseUrl), findsNothing);
    });

    for (final language in ['ar', 'en']) {
      testWidgets('an unreachable server can be retried until it answers ($language)', (tester) async {
        var up = false;
        Completer<void>? gate;
        await pumpApp(tester, apiClient: ApiClient(
          baseUrl: testBaseUrl,
          httpClient: MockClient((request) async {
            if (request.url.path == '/health') {
              await gate?.future;
            }
            return tripRoutes(request, healthStatus: up ? 200 : 503);
          }),
        ));
        if (language == 'en') {
          await tester.tap(find.byType(LanguageButton));
          await tester.pumpAndSettle();
        }
        final l10n = language == 'ar' ? arabic : english;
        expect(find.text(l10n.serverUnavailable), findsOneWidget);
        expect(find.textContaining(testBaseUrl), findsNothing);

        await tester.tap(find.text(l10n.retry));
        await tester.pumpAndSettle();
        expect(find.text(l10n.serverUnavailable), findsOneWidget); // still down

        up = true;
        gate = Completer<void>();
        await tester.tap(find.text(l10n.retry));
        await tester.pump();
        expect(find.text(l10n.serverChecking), findsOneWidget);
        expect(find.text(l10n.retry), findsNothing); // no second request meanwhile

        gate.complete();
        await tester.pumpAndSettle();
        expect(find.text(l10n.serverChecking), findsNothing);
        expect(find.text(l10n.serverUnavailable), findsNothing);
      });
    }
  });
}
