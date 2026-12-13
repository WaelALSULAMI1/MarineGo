import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:marinego/l10n/booking_messages.dart';
import 'package:marinego/models/booking.dart';
import 'package:marinego/models/trip.dart';
import 'package:marinego/screens/account_screen.dart';
import 'package:marinego/screens/booking_confirm_screen.dart';
import 'package:marinego/screens/booking_details_screen.dart';
import 'package:marinego/screens/home_screen.dart';
import 'package:marinego/screens/my_bookings_screen.dart';
import 'package:marinego/screens/trip_details_screen.dart';
import 'package:marinego/services/api_client.dart';
import 'package:marinego/services/auth_controller.dart';
import 'package:marinego/widgets/booking_panel.dart';
import 'package:marinego/widgets/booking_widgets.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/trip_card.dart';
import 'package:marinego/widgets/weather_card.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

final firstDay = fakeBookableFrom;
final firstDayText = isoDate(firstDay);

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<FakeBackend> start(
  WidgetTester tester, {
  String? role = 'customer',
  List<Map<String, dynamic>>? trips,
  Size size = const Size(800, 5000),
  Map<String, String>? accounts,
}) async {
  final backend = FakeBackend(profile: role == null ? null : profileJson(role: role), trips: trips ?? [bookableTripJson()]);
  await pumpApp(
    tester,
    size: size,
    apiClient: backend.client,
    authService: accounts == null ? FakeAuthService(signedIn: role != null) : FakeAuthService(accounts: accounts),
  );
  return backend;
}

Future<void> openTrip(WidgetTester tester) => tap(tester, find.byType(TripCard).first);

ButtonStyleButton buttonWith(WidgetTester tester, String label) => tester.widget<ButtonStyleButton>(
      find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>()).first,
    );

void main() {
  group('models', () {
    test('request IDs are version 4 UUIDs and differ per attempt', () {
      final pattern = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
      final ids = {for (var index = 0; index < 50; index++) newRequestId(Random(index))};
      expect(ids, hasLength(50));
      expect(ids.every(pattern.hasMatch), isTrue);
    });

    test('a booking request carries only what the customer chooses', () {
      final draft = BookingDraft(
        tripId: 10,
        departureDate: DateTime(2035, 12, 3),
        seatCount: 3,
        bookingType: BookingType.shared,
      );
      expect(draft.toJson().keys, unorderedEquals(['trip_id', 'departure_date', 'seat_count', 'booking_type', 'request_id']));
      expect(draft.toJson()['departure_date'], '2035-12-03');
    });

    test('filters become server query parameters', () {
      const empty = TripFilters();
      expect(empty.isEmpty, isTrue);
      expect(empty.toQuery(), isEmpty);
      final filters = empty.copyWith(
        query: '  sunset ',
        category: () => TripCategory.fishing,
        marina: () => 'Obhur',
        bookingType: () => BookingType.fullCharter,
        priceRange: (100, 500),
        minCapacity: () => 6,
      );
      expect(filters.toQuery(), {
        'q': 'sunset',
        'trip_type': 'fishing',
        'marina': 'Obhur',
        'booking_type': 'full_charter',
        'min_price': '100',
        'max_price': '500',
        'min_capacity': '6',
      });
      expect(filters.sheetFilterCount, 4);
      expect(filters.copyWith(priceRange: (null, null)).hasPriceRange, isFalse);
    });

    test('times are shown in Saudi time whatever the device time zone', () async {
      await initializeDateFormatting('en');
      final departure = DateTime.parse('2035-12-01T17:00:00+03:00');
      expect(saudiWallTime(departure).hour, 17);
      expect(formatSaudiTime(departure, english), '5:00 PM');
      expect(formatSaudiDay(DateTime.parse('2035-12-01T23:30:00+03:00'), english), contains('December 1'));
    });

    test('server refusals become clear messages', () {
      expect(bookingFailure(const ApiException('test', statusCode: 409, detail: 'This departure is sold out'), arabic).message,
          arabic.departureSoldOut);
      final lost = bookingFailure(Exception('socket'), arabic);
      expect((lost.message, lost.retryable), (arabic.bookingNetworkError, true));
      expect(bookingFailure(const ApiException('test', ), arabic).retryable, isTrue);
      expect(bookingFailure(const ApiException('test', statusCode: 409, detail: 'This departure has been chartered'), arabic).unavailable, isTrue);
      expect(bookingFailure(const ApiException('test', statusCode: 403), arabic).message, arabic.customersOnlyBooking);
    });
  });

  group('search and filters', () {
    final catalogue = [
      bookableTripJson(id: 1, title: 'رحلة غروب', price: '150.00', capacity: 12),
      tripJson(
        id: 2,
        title: 'يخت خاص',
        price: '2400.00',
        capacity: 8,
        marina: 'مرسى الكورنيش',
        marinaEn: 'Corniche Marina',
        isShowcase: false,
        bookingType: 'full_charter',
      ),
      tripJson(id: 3, title: 'صيد', tripType: 'fishing', price: '300.00', capacity: 6,
          isShowcase: false, bookingType: 'shared'),
    ];

    testWidgets('typing searches on the server after a short pause', (tester) async {
      final backend = await start(tester, trips: catalogue);

      await tester.enterText(find.byType(TextField), 'يخت');
      await tester.pump(const Duration(milliseconds: 100));
      expect(backend.tripQueries.last, isEmpty, reason: 'no request for every keystroke');
      await tester.pump(searchDebounce);
      await tester.pumpAndSettle();

      expect(backend.tripQueries.last, {'q': 'يخت'});
      expect(find.byType(TripCard), findsOneWidget);
      expect(find.text(arabic.chipSearch('يخت')), findsOneWidget);

      await tap(tester, find.byTooltip(arabic.removeFilter).first);
      expect(backend.tripQueries.last, isEmpty);
      expect(find.byType(TripCard), findsNWidgets(3));
    });

    testWidgets('the filter sheet sends marina, booking type and size to the server', (tester) async {
      final backend = await start(tester, trips: catalogue);

      await tap(tester, find.text(arabic.filtersButton));
      await tap(tester, find.byType(DropdownButtonFormField<String?>));
      await tap(tester, find.text('مرسى الكورنيش').last);
      await tap(tester, find.widgetWithText(ChoiceChip, arabic.bookingFullCharter));
      await tap(tester, find.widgetWithText(ChoiceChip, arabic.chipMinCapacity(6)));
      await tap(tester, find.text(arabic.filterApply));

      expect(backend.tripQueries.last, {'marina': 'مرسى الكورنيش', 'booking_type': 'full_charter', 'min_capacity': '6'});
      expect(find.byType(TripCard), findsOneWidget);
      expect(find.text('يخت خاص'), findsOneWidget);
      // Every filter is visible and removable on its own.
      for (final label in ['مرسى الكورنيش', arabic.bookingFullCharter, arabic.chipMinCapacity(6)]) {
        expect(find.widgetWithText(InputChip, label), findsOneWidget, reason: label);
      }
      expect(find.text('3'), findsOneWidget, reason: 'badge on the filters button');

      await tap(
        tester,
        find.descendant(
          of: find.widgetWithText(InputChip, arabic.bookingFullCharter),
          matching: find.byTooltip(arabic.removeFilter),
        ),
      );
      expect(backend.tripQueries.last, {'marina': 'مرسى الكورنيش', 'min_capacity': '6'});

      await tap(tester, find.text(arabic.clearAllFilters));
      expect(backend.tripQueries.last, isEmpty);
      expect(find.byType(InputChip), findsNothing);
    });

    testWidgets('category chips come from the server and filter there', (tester) async {
      final backend = await start(tester, trips: catalogue);

      expect(find.widgetWithText(ChoiceChip, arabic.categoryDiving), findsNothing);
      await tap(tester, find.widgetWithText(ChoiceChip, arabic.categoryFishing));

      expect(backend.tripQueries.last, {'trip_type': 'fishing'});
      expect(find.byType(TripCard), findsOneWidget);
    });

    testWidgets('no results offers to clear every filter', (tester) async {
      await start(tester, trips: catalogue);
      await tester.enterText(find.byType(TextField), 'submarine');
      await tester.pump(searchDebounce);
      await tester.pumpAndSettle();

      expect(find.text(arabic.noTripsFound), findsOneWidget);
      await tap(tester, find.widgetWithText(OutlinedButton, arabic.clearFilters));
      expect(find.byType(TripCard), findsNWidgets(3));
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    });
  });

  group('trip details and availability', () {
    testWidgets('shows the first bookable date, seats left and a per-seat price', (tester) async {
      final backend = await start(tester);
      backend.otherCustomersSeats['10/$firstDayText'] = 4;
      await openTrip(tester);

      expect(find.byType(BookingPanel), findsOneWidget);
      expect(find.text(formatDay(firstDay, arabic)), findsOneWidget);
      expect(find.text(arabic.seatsLeft(6)), findsOneWidget);
      expect(find.text(arabic.priceTimesSeats(sar(150, arabic), 1)), findsOneWidget);

      await tap(tester, find.byTooltip(arabic.moreSeats));
      await tap(tester, find.byTooltip(arabic.moreSeats));

      expect(find.text(arabic.priceTimesSeats(sar(150, arabic), 3)), findsOneWidget);
      expect(find.text(sar(450, arabic)), findsOneWidget);
    });

    testWidgets('the seat stepper stops at the seats left', (tester) async {
      final backend = await start(tester, trips: [bookableTripJson(capacity: 4)]);
      backend.otherCustomersSeats['10/$firstDayText'] = 2;
      await openTrip(tester);

      final more = find.byTooltip(arabic.moreSeats);
      await tap(tester, more);
      expect(tester.widget<IconButton>(find.ancestor(of: more, matching: find.byType(IconButton))).onPressed, isNull);
      expect(find.text(arabic.priceTimesSeats(sar(150, arabic), 2)), findsOneWidget);
    });

    testWidgets('choosing another date loads its own availability', (tester) async {
      final backend = await start(tester);
      backend.otherCustomersSeats['10/$firstDayText'] = 10;
      await openTrip(tester);
      expect(find.textContaining(arabic.departureSoldOut), findsOneWidget);
      expect(buttonWith(tester, arabic.continueBooking).onPressed, isNull);

      await tap(tester, find.text(arabic.changeDate));
      await tap(tester, find.text('5'));
      await tap(tester, find.text(MaterialLocalizations.of(tester.element(find.byType(Dialog))).okButtonLabel));

      expect(find.text(formatDay(DateTime(2035, 12, 5), arabic)), findsOneWidget);
      expect(find.text(arabic.seatsLeft(10)), findsOneWidget);
      expect(buttonWith(tester, arabic.continueBooking).onPressed, isNotNull);
    });

    testWidgets('the weather card follows the selected departure date', (tester) async {
      final backend = await start(tester);
      await openTrip(tester);

      expect(find.text(arabic.weatherRiskLower), findsOneWidget);
      expect(find.text('لا تُظهر التوقعات ما يدعو للقلق.'), findsOneWidget);
      expect(find.text(arabic.weatherAiNote), findsOneWidget);
      expect(find.textContaining(formatDay(firstDay, arabic)), findsWidgets);
      // The risk level comes first for the first bookable day, then the recommendation for that same date; the
      // panel's identical date does not repeat them.
      expect(backend.weatherQueries, [
        {'language': 'ar', 'recommendation': 'false'},
        {'date': isoDate(firstDay), 'language': 'ar'},
      ]);

      await tap(tester, find.text(arabic.changeDate));
      await tap(tester, find.text('5'));
      await tap(tester, find.text(MaterialLocalizations.of(tester.element(find.byType(Dialog))).okButtonLabel));

      expect(backend.weatherQueries.sublist(2), [
        {'date': '2035-12-05', 'language': 'ar', 'recommendation': 'false'},
        {'date': '2035-12-05', 'language': 'ar'},
      ]);
      expect(
        find.text(arabic.weatherForTrip(
          formatDay(DateTime(2035, 12, 5), arabic),
          formatSaudiTime(DateTime.utc(2035, 12, 5, 14), arabic),
          formatSaudiTime(DateTime.utc(2035, 12, 5, 17), arabic),
        )),
        findsOneWidget,
      );
    });

    testWidgets('a weather request that fails or times out shows why and can be retried', (tester) async {
      final backend = await start(tester)..weatherFails = true;
      await openTrip(tester);
      final inCard = find.descendant(of: find.byType(WeatherCard), matching: find.text(arabic.retry));

      expect(find.text(arabic.weatherLoadFailed), findsOneWidget);
      expect(find.text(arabic.weatherRiskLower), findsNothing);
      expect(find.text(arabic.weatherAiNote), findsOneWidget);

      backend.weatherFails = false;
      await tap(tester, inCard);

      expect(find.text(arabic.weatherLoadFailed), findsNothing);
      expect(find.text(arabic.weatherRiskLower), findsOneWidget);
    });

    // The assessments the server could not make: each explains why in the app language, shows no risk level, and
    // offers a retry only when the server says trying again may help.
    for (final (status, retryable, inEnglish) in [
      ('AI_UNAVAILABLE', true, false),
      ('INSUFFICIENT_DATA', false, false),
      ('WEATHER_UNAVAILABLE', true, true),
    ]) {
      testWidgets('$status is explained without a risk level${inEnglish ? ' (English)' : ''}', (tester) async {
        final backend = await start(tester)
          ..weatherStatus = status
          ..weatherRetryable = retryable;
        if (inEnglish) {
          await tap(tester, find.byType(LanguageButton).last);
        }
        await openTrip(tester);
        final l10n = inEnglish ? english : arabic;
        final message = switch (status) {
          'AI_UNAVAILABLE' => l10n.weatherAiUnavailable,
          'INSUFFICIENT_DATA' => l10n.weatherInsufficientData,
          _ => l10n.weatherServiceUnavailable,
        };
        final inCard = find.descendant(of: find.byType(WeatherCard), matching: find.text(l10n.retry));

        expect(find.text(message), findsOneWidget);
        for (final level in [l10n.weatherRiskLower, l10n.weatherRiskCaution, l10n.weatherRiskHigh]) {
          expect(find.text(level), findsNothing);
        }
        expect(inCard, retryable ? findsOneWidget : findsNothing);

        if (retryable) {
          backend.weatherStatus = 'ASSESSED';
          await tap(tester, inCard);
          expect(find.text(message), findsNothing);
          expect(find.text(l10n.weatherRiskLower), findsOneWidget);
        }
      });
    }

    testWidgets('the recommendation follows the app language, and so does its fallback', (tester) async {
      const arabicNote = 'لا تُظهر التوقعات ما يدعو للقلق.';
      const englishNote = 'No notable concerns are forecast.';
      final backend = await start(tester);
      await openTrip(tester);
      TextDirection direction() => Directionality.of(tester.element(find.byType(WeatherCard)));

      expect(find.text(arabicNote), findsOneWidget);
      expect(direction(), TextDirection.rtl);

      await tap(tester, find.byType(LanguageButton).last);
      expect(find.text(englishNote), findsOneWidget);
      expect(find.text(arabicNote), findsNothing);
      expect(find.text(english.weatherRiskLower), findsOneWidget);
      expect(direction(), TextDirection.ltr);
      expect(backend.weatherQueries.last, {'date': firstDayText, 'language': 'en'});

      await tap(tester, find.byType(LanguageButton).last);
      expect(find.text(arabicNote), findsOneWidget);
      expect(find.text(englishNote), findsNothing);

      backend.weatherRecommendationFails = true;
      await tap(tester, find.text(arabic.changeDate));
      await tap(tester, find.text('5'));
      await tap(tester, find.text(MaterialLocalizations.of(tester.element(find.byType(Dialog))).okButtonLabel));
      expect(find.text(arabic.weatherAdviceLower), findsOneWidget);
      expect(backend.weatherQueries.last, {'date': '2035-12-05', 'language': 'ar'});

      await tap(tester, find.byType(LanguageButton).last);
      expect(find.text(english.weatherAdviceLower), findsOneWidget);
      expect(find.text(arabic.weatherAdviceLower), findsNothing);
      expect(backend.weatherQueries.last, {'date': '2035-12-05', 'language': 'en'});
    });

    testWidgets('a full charter is priced for the whole boat', (tester) async {
      await start(tester, trips: [bookableTripJson(bookingType: 'full_charter', capacity: 8, price: '2400.00')]);
      await openTrip(tester);

      expect(find.text(arabic.partySizeLabel), findsWidgets);
      expect(find.text(arabic.partySizeHint(8)), findsOneWidget);
      expect(find.text(arabic.boatAvailable), findsOneWidget);
      for (var index = 0; index < 3; index++) {
        await tap(tester, find.byTooltip(arabic.moreSeats));
      }
      expect(find.text(arabic.priceWholeBoat), findsOneWidget);
      expect(find.text(sar(2400, arabic)), findsWidgets);
      expect(find.text(sar(9600, arabic)), findsNothing);
    });

    testWidgets('a chartered date cannot be booked', (tester) async {
      final backend = await start(tester, trips: [bookableTripJson(bookingType: 'full_charter')]);
      backend.bookings.add({...bookingJson(departure: '${firstDayText}T17:00:00+03:00'), 'booking_type': 'full_charter'});
      await openTrip(tester);

      expect(find.textContaining(arabic.departureChartered), findsOneWidget);
      expect(buttonWith(tester, arabic.continueBooking).onPressed, isNull);
    });

    for (final role in ['boat_owner', 'administrator']) {
      testWidgets('a $role cannot book', (tester) async {
        await start(tester, role: role);
        await openTrip(tester);

        expect(find.text(arabic.customersOnlyBooking), findsOneWidget);
        expect(find.text(arabic.continueBooking), findsNothing);
        expect(find.text(arabic.signInToBook), findsNothing);
      });
    }

    testWidgets('showcase trips are never offered for booking', (tester) async {
      await start(tester, trips: sampleTrips);
      await openTrip(tester);

      expect(buttonWith(tester, arabic.bookingUnavailable).onPressed, isNull);
      expect(find.text(arabic.seatsLabel), findsNothing);
    });

    testWidgets('availability errors can be retried', (tester) async {
      final backend = await start(tester)..availabilityStatus = 503;
      await openTrip(tester);

      expect(find.text(arabic.availabilityLoadFailed), findsOneWidget);
      backend.availabilityStatus = null;
      await tap(tester, find.widgetWithText(TextButton, arabic.retry));
      expect(find.text(arabic.seatsLeft(10)), findsOneWidget);
    });
  });

  group('booking', () {
    Future<FakeBackend> reachConfirmation(WidgetTester tester, {int seats = 2, FakeBackend? existing}) async {
      final backend = existing ?? await start(tester);
      await openTrip(tester);
      for (var index = 1; index < seats; index++) {
        await tap(tester, find.byTooltip(arabic.moreSeats));
      }
      await tap(tester, find.text(arabic.continueBooking));
      expect(find.byType(BookingConfirmScreen), findsOneWidget);
      return backend;
    }

    testWidgets('a customer books, sees the confirmation and finds it in My bookings', (tester) async {
      final backend = await reachConfirmation(tester, seats: 2);

      expect(find.text(arabic.bookingNoPaymentNote), findsOneWidget);
      expect(find.text(sar(300, arabic)), findsOneWidget);
      await tap(tester, find.text(arabic.confirmBookingButton));

      final body = backend.bookingBodies.single;
      expect(body.keys, unorderedEquals(['trip_id', 'departure_date', 'seat_count', 'booking_type', 'request_id']));
      expect((body['trip_id'], body['departure_date'], body['seat_count'], body['booking_type']),
          (10, firstDayText, 2, 'shared'));
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
      expect(find.textContaining(arabic.bookingCreatedTitle), findsOneWidget);
      expect(find.text(arabic.bookingStatusPending), findsOneWidget);
      expect(find.text(arabic.bookingStatusPendingHint), findsOneWidget);
      expect(find.text(sar(300, arabic)), findsOneWidget);

      await tap(tester, find.text(arabic.viewMyBookings));
      expect(find.byType(MyBookingsScreen), findsOneWidget);
      expect(find.text(arabic.upcomingBookings), findsOneWidget);
      expect(find.byType(BookingTile), findsOneWidget);
    });

    testWidgets('repeated taps send one booking', (tester) async {
      final backend = await reachConfirmation(tester);
      backend.responseGate = Completer<void>();

      await tester.tap(find.text(arabic.confirmBookingButton));
      await tester.pump();
      expect(find.text(arabic.bookingSubmitting), findsOneWidget);
      await tester.tap(find.text(arabic.bookingSubmitting), warnIfMissed: false);
      await tester.pump();
      backend.responseGate!.complete();
      await tester.pumpAndSettle();

      expect(backend.bookingBodies, hasLength(1));
      expect(backend.bookings, hasLength(1));
    });

    testWidgets('a lost response is retried with the same request and books once', (tester) async {
      final backend = await reachConfirmation(tester);
      backend.loseNextBookingResponse = true;

      await tap(tester, find.text(arabic.confirmBookingButton));
      expect(find.text(arabic.bookingNetworkError), findsOneWidget);
      expect(find.byType(BookingConfirmScreen), findsOneWidget);

      await tap(tester, find.text(arabic.retry));

      expect(find.byType(BookingDetailsScreen), findsOneWidget);
      expect(backend.bookings, hasLength(1));
      expect(backend.bookingBodies, hasLength(2));
      expect(backend.bookingBodies.first['request_id'], backend.bookingBodies.last['request_id']);
    });

    testWidgets('seats taken meanwhile send the customer back to choose again', (tester) async {
      final backend = await reachConfirmation(tester, seats: 3);
      backend.otherCustomersSeats['10/$firstDayText'] = 9;

      await tap(tester, find.text(arabic.confirmBookingButton));

      expect(find.text(arabic.departureNotEnoughSeats), findsOneWidget);
      expect(find.text(arabic.confirmBookingButton), findsNothing);
      await tap(tester, find.text(arabic.chooseAnotherDate));

      expect(find.byType(TripDetailsScreen), findsOneWidget);
      expect(find.textContaining(arabic.departureNotEnoughSeats), findsOneWidget);
      expect(backend.bookings, isEmpty);
    });

    testWidgets('a guest signs in and comes straight back to the booking', (tester) async {
      final backend = await start(tester, role: null, accounts: {'sara@example.com': 'Secret123!'});
      backend.profile = profileJson();
      await openTrip(tester);
      await tap(tester, find.byTooltip(arabic.moreSeats));
      expect(find.text(arabic.signInToBookHint), findsOneWidget);

      await tap(tester, find.text(arabic.signInToBook));
      expect(find.byType(AccountScreen), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextFormField, arabic.emailLabel), 'sara@example.com');
      await tester.enterText(find.widgetWithText(TextFormField, arabic.passwordLabel), 'Secret123!');
      await tap(tester, find.widgetWithText(FilledButton, arabic.signIn));

      expect(find.byType(AccountScreen), findsNothing);
      expect(find.byType(BookingConfirmScreen), findsOneWidget);
      expect(find.text(arabic.passengers(2)), findsOneWidget, reason: 'the chosen party size is kept');
    });

    testWidgets('English booking flow reads left to right', (tester) async {
      await start(tester);
      await tap(tester, find.byType(LanguageButton));
      await openTrip(tester);
      await tap(tester, find.text(english.continueBooking));

      expect(find.text(english.confirmBookingTitle), findsOneWidget);
      expect(find.text(english.priceTimesSeats(sar(150, english), 1)), findsOneWidget);
      expect(Directionality.of(tester.element(find.byType(BookingConfirmScreen))), TextDirection.ltr);
    });
  });

  group('my bookings', () {
    Future<FakeBackend> openMyBookings(WidgetTester tester, List<Map<String, dynamic>> bookings) async {
      final backend = await start(tester)..bookings.addAll(bookings);
      await tap(tester, find.byTooltip(arabic.myBookings));
      return backend;
    }

    testWidgets('only customers have the My bookings shortcut', (tester) async {
      for (final role in ['boat_owner', 'administrator']) {
        await start(tester, role: role);
        expect(find.byTooltip(arabic.myBookings), findsNothing, reason: role);
      }
      await start(tester, role: null);
      expect(find.byTooltip(arabic.myBookings), findsNothing);
    });

    testWidgets('splits upcoming bookings from past and cancelled ones', (tester) async {
      await openMyBookings(tester, [
        bookingJson(id: 1, title: 'قادمة'),
        bookingJson(id: 2, title: 'ملغاة', status: 'cancelled', canCancel: false),
        bookingJson(id: 3, title: 'مكتملة', status: 'completed', departure: '2025-01-05T17:00:00+03:00', canCancel: false),
      ]);

      final upcoming = tester.getRect(find.text(arabic.upcomingBookings));
      final past = tester.getRect(find.text(arabic.pastBookings));
      expect(tester.getRect(find.text('قادمة')).top, inInclusiveRange(upcoming.bottom, past.top));
      expect(tester.getRect(find.text('ملغاة')).top, greaterThan(past.bottom));
      expect(tester.getRect(find.text('مكتملة')).top, greaterThan(past.bottom));
      expect(find.text(arabic.bookingStatusCancelled), findsOneWidget);
      expect(find.text(arabic.bookingStatusCompleted), findsOneWidget);
    });

    testWidgets('an empty history points to the trips', (tester) async {
      await openMyBookings(tester, []);

      expect(find.text(arabic.myBookingsEmpty), findsOneWidget);
      await tap(tester, find.text(arabic.browseTrips));
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(MyBookingsScreen), findsNothing);
    });

    testWidgets('a loading error can be retried', (tester) async {
      final backend = FakeBackend(profile: profileJson(), trips: [bookableTripJson()])..bookingsStatus = 503;
      backend.bookings.add(bookingJson());
      await pumpApp(tester, size: const Size(800, 3000), apiClient: backend.client,
          authService: FakeAuthService(signedIn: true));
      await tap(tester, find.byTooltip(arabic.myBookings));

      expect(find.text(arabic.bookingsLoadFailed), findsOneWidget);
      backend.bookingsStatus = null;
      await tap(tester, find.text(arabic.retry));
      expect(find.byType(BookingTile), findsOneWidget);
    });

    testWidgets('cancelling asks first, then releases the booking', (tester) async {
      final backend = await openMyBookings(tester, [bookingJson()]);
      await tap(tester, find.byType(BookingTile));

      await tap(tester, find.widgetWithText(OutlinedButton, arabic.cancelBooking));
      expect(find.text(arabic.confirmCancelBody), findsOneWidget);
      await tap(tester, find.text(arabic.keepBooking));
      expect(backend.bookingRequests.where((request) => request.endsWith('/cancel')), isEmpty);

      await tap(tester, find.widgetWithText(OutlinedButton, arabic.cancelBooking));
      await tap(tester, find.widgetWithText(FilledButton, arabic.cancelBooking));

      expect(backend.bookingRequests.last, 'POST /bookings/900/cancel');
      expect(find.text(arabic.bookingCancelledMessage), findsOneWidget);
      expect(find.text(arabic.bookingStatusCancelled), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, arabic.cancelBooking), findsNothing);

      await tap(tester, find.byType(BackButton));
      expect(find.text(arabic.pastBookings), findsOneWidget);
      expect(find.text(arabic.upcomingBookings), findsNothing);
    });

    testWidgets('a booking that can no longer be cancelled says so', (tester) async {
      final backend = await openMyBookings(tester, [bookingJson()]);
      await tap(tester, find.byType(BookingTile));
      backend.bookings.single['can_cancel'] = false;

      await tap(tester, find.widgetWithText(OutlinedButton, arabic.cancelBooking));
      await tap(tester, find.widgetWithText(FilledButton, arabic.cancelBooking));

      expect(find.text(arabic.cannotCancelAnymore), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, arabic.cancelBooking), findsNothing);
    });

    testWidgets('other roles opening a customer page see why they cannot use it', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner'));
      final auth = AuthController(authService: FakeAuthService(signedIn: true), apiClient: backend.client);
      await tester.pumpWidget(localizedTestApp(MyBookingsScreen(auth: auth, onToggleLanguage: () {})));
      await tester.pumpAndSettle();

      expect(find.text(arabic.customerOnlyTitle), findsOneWidget);
      expect(backend.bookingRequests, isEmpty);
    });
  });

  group('responsive layout', () {
    for (final width in [320.0, 360.0, 390.0, 430.0, 768.0, 1024.0, 1440.0]) {
      testWidgets('booking flow at $width px in Arabic and English', (tester) async {
        final backend = await start(tester, size: Size(width, 6000));
        backend.bookings.add(bookingJson(id: 901, status: 'cancelled', canCancel: false));

        await openTrip(tester);
        expect(tester.takeException(), isNull);
        final panel = tester.getRect(find.byType(BookingPanel));
        final image = tester.getRect(find.byType(TripDetailsScreen));
        expect(panel.width, lessThanOrEqualTo(image.width));

        await tap(tester, find.text(arabic.continueBooking));
        expect(tester.takeException(), isNull);
        await tap(tester, find.text(arabic.confirmBookingButton));
        expect(tester.takeException(), isNull);
        await tap(tester, find.text(arabic.viewMyBookings));
        expect(tester.takeException(), isNull);
        expect(find.byType(BookingTile), findsNWidgets(2));

        await tap(tester, find.byType(LanguageButton));
        expect(tester.takeException(), isNull);
        expect(find.text(english.myBookings), findsOneWidget);
        await tap(tester, find.byType(BookingTile).first);
        expect(tester.takeException(), isNull);
        expect(find.byType(DetailRows), findsOneWidget);
      });
    }
  });
}
