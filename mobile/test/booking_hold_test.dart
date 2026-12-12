// Issue #14: the time left to pay an unpaid booking, what happens when it runs out, and owner changes refused
// because of upcoming bookings.
import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/l10n/app_localizations.dart';
import 'package:marinego/l10n/booking_messages.dart';
import 'package:marinego/l10n/listing_messages.dart';
import 'package:marinego/screens/booking_details_screen.dart';
import 'package:marinego/screens/home_screen.dart';
import 'package:marinego/services/api_client.dart';
import 'package:marinego/theme/app_theme.dart';
import 'package:marinego/widgets/booking_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'passenger_test.dart' show fill, openBooking, openPassengers, savePassengers, tap;
import 'test_helpers.dart';

Finder button(String label) => find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>());

/// Elapsed time the test sets itself; the countdown never reads the device clock.
class FakeStopwatch implements Stopwatch {
  Duration value = Duration.zero;
  bool running = false;

  @override
  Duration get elapsed => value;

  @override
  void start() => running = true;

  @override
  void stop() => running = false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The countdown alone, in English, counting down from [left] as measured by [watch].
Future<void> pumpCountdown(WidgetTester tester, Duration left, FakeStopwatch watch, {VoidCallback? onExpired}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: HoldCountdown(left: left, newStopwatch: () => watch..value = Duration.zero, onExpired: onExpired ?? () {}),
      ),
    ),
  );
}

Text countdownText(WidgetTester tester) =>
    tester.widget<Text>(find.descendant(of: find.byType(HoldCountdown), matching: find.byType(Text)));

/// Lets [watch] run for [time] and the countdown's timer tick.
Future<void> elapse(WidgetTester tester, FakeStopwatch watch, Duration time) async {
  watch.value += time;
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('countdown', () {
    test('MM:SS, rounded up so 00:00 means the time is up', () {
      expect(formatCountdown(const Duration(minutes: 10)), '10:00');
      expect(formatCountdown(const Duration(minutes: 9, seconds: 59, milliseconds: 1)), '10:00');
      expect(formatCountdown(const Duration(seconds: 61)), '01:01');
      expect(formatCountdown(const Duration(milliseconds: 1)), '00:01');
      expect(formatCountdown(Duration.zero), '00:00');
    });

    testWidgets('counts down every second from the server time left, measured with a stopwatch', (tester) async {
      final watch = FakeStopwatch();
      await pumpCountdown(tester, const Duration(minutes: 10), watch);
      expect(find.text(english.holdTimeLeft('10:00')), findsOneWidget);
      expect(watch.running, isTrue);

      await elapse(tester, watch, const Duration(seconds: 1));
      expect(find.text(english.holdTimeLeft('09:59')), findsOneWidget);

      await elapse(tester, watch, const Duration(minutes: 2, seconds: 59));
      expect(find.text(english.holdTimeLeft('07:00')), findsOneWidget);
    });

    testWidgets('turns red when less than two minutes are left', (tester) async {
      final watch = FakeStopwatch();
      await pumpCountdown(tester, const Duration(minutes: 2), watch);
      expect(countdownText(tester).style?.color, AppColors.ink);

      await elapse(tester, watch, const Duration(seconds: 1));
      expect(countdownText(tester).style?.color, AppColors.error);
    });

    testWidgets('reports the end once and then stops', (tester) async {
      final watch = FakeStopwatch();
      var reported = 0;
      await pumpCountdown(tester, const Duration(seconds: 1), watch, onExpired: () => reported++);

      await elapse(tester, watch, const Duration(seconds: 1));
      expect((find.text(english.holdTimeLeft('00:00')).evaluate().length, reported), (1, 1));

      await elapse(tester, watch, const Duration(minutes: 1));
      expect(reported, 1);
    });

    testWidgets('no time left is reported at once', (tester) async {
      var reported = 0;
      await pumpCountdown(tester, Duration.zero, FakeStopwatch(), onExpired: () => reported++);
      await tester.pump();
      expect((find.text(english.holdTimeLeft('00:00')).evaluate().length, reported), (1, 1));
    });

    testWidgets('fresh server data starts the count again, even after it stopped at 00:00', (tester) async {
      final watch = FakeStopwatch();
      var reported = 0;
      await pumpCountdown(tester, const Duration(seconds: 2), watch, onExpired: () => reported++);
      await elapse(tester, watch, const Duration(seconds: 2));
      expect(reported, 1);

      await pumpCountdown(tester, const Duration(minutes: 5), watch, onExpired: () => reported++);
      expect(find.text(english.holdTimeLeft('05:00')), findsOneWidget);
      await elapse(tester, watch, const Duration(seconds: 1));
      expect(find.text(english.holdTimeLeft('04:59')), findsOneWidget); // the timer runs again

      await elapse(tester, watch, const Duration(minutes: 5));
      expect(reported, 2);
    });

    testWidgets('leaving the screen stops the stopwatch and the timer', (tester) async {
      final watch = FakeStopwatch();
      var reported = 0;
      await pumpCountdown(tester, const Duration(seconds: 3), watch, onExpired: () => reported++);

      await tester.pumpWidget(const SizedBox());
      watch.value = const Duration(minutes: 1);
      await tester.pump(const Duration(seconds: 5));

      expect(watch.running, isFalse);
      expect(reported, 0); // no timer fired after dispose
    });
  });

  group('booking details', () {
    testWidgets('an unpaid booking shows the time left and can still be paid', (tester) async {
      final backend = await openBooking(tester, [bookingJson(passengersSubmitted: 2, canPay: true, holdSecondsLeft: 300)]);

      expect(find.byType(HoldCountdown), findsOneWidget);
      await tap(tester, button(arabic.payNow));
      await tap(tester, button(arabic.payConfirm));

      expect(backend.bookingRequests.last, 'POST /bookings/900/pay');
      expect(find.text(arabic.paymentStatusHeld), findsOneWidget);
      expect(find.byType(HoldCountdown), findsNothing);
    });

    testWidgets('fresh booking data from the server moves the countdown to the server time', (tester) async {
      final backend = await openBooking(tester, [bookingJson(holdSecondsLeft: 420)]);
      expect(tester.widget<HoldCountdown>(find.byType(HoldCountdown)).left, const Duration(seconds: 420));

      // The server says less time is left than this device counted, e.g. after the app slept.
      backend.bookings.single['hold_expires_at'] =
          DateTime.now().toUtc().add(const Duration(seconds: 90)).toIso8601String();
      await tap(
        tester,
        find.descendant(of: find.byType(PassengerSummaryCard), matching: find.bySubtype<ButtonStyleButton>()),
      );
      await tap(tester, find.byType(BackButton)); // coming back reloads the booking

      final left = tester.widget<HoldCountdown>(find.byType(HoldCountdown)).left;
      expect(left <= const Duration(seconds: 90) && left > const Duration(seconds: 80), isTrue, reason: '$left');
      expect(countdownText(tester).style?.color, AppColors.error);
    });

    testWidgets('when the time runs out on screen, payment is disabled and the trips are offered', (tester) async {
      final backend = await openBooking(tester, [bookingJson(passengersSubmitted: 2, canPay: true, holdSecondsLeft: 2)]);
      expect(find.byType(HoldCountdown), findsOneWidget);

      await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 3)));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text(arabic.holdExpiredMessage), findsOneWidget);
      expect(button(arabic.payNow), findsNothing);
      expect(backend.bookingRequests.last, 'GET /bookings/900'); // one reload when it ran out, not every second

      await tap(tester, button(arabic.browseTrips));
      expect(find.byType(BookingDetailsScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('a booking the server already released says so in English too', (tester) async {
      await openBooking(
        tester,
        [bookingJson(status: 'cancelled', canCancel: false, paymentStatus: 'cancelled', holdExpired: true)],
        inEnglish: true,
      );

      expect(find.text(english.holdExpiredMessage), findsOneWidget);
      expect(find.byType(HoldCountdown), findsNothing);
      expect(button(english.payNow), findsNothing);
    });

    testWidgets('a payment the server refuses as too late shows the expiry instead of a generic error', (tester) async {
      final backend = await openBooking(tester, [bookingJson(passengersSubmitted: 2, canPay: true, holdSecondsLeft: 300)])
        ..payHoldExpired = true;

      await tap(tester, button(arabic.payNow));
      await tap(tester, button(arabic.payConfirm));

      expect(find.text(arabic.holdExpiredMessage), findsOneWidget);
      expect(find.text(arabic.escrowStateChanged), findsNothing);
      expect(button(arabic.payNow), findsNothing);
      expect(backend.bookings.single['status'], 'cancelled');
    });

    testWidgets('coming back to the app reloads an unpaid booking', (tester) async {
      final backend = await openBooking(tester, [bookingJson(holdSecondsLeft: 300)]);
      int reloads() => backend.bookingRequests.where((request) => request == 'GET /bookings/900').length;
      final before = reloads();

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();

      expect(reloads(), before + 1);
      expect(find.byType(HoldCountdown), findsOneWidget);
    });
  });

  testWidgets('passenger details refused because the time ran out say so', (tester) async {
    final backend = await openPassengers(tester, bookingJson(holdSecondsLeft: 300))
      ..savePassengersStatus = 409
      ..savePassengersDetail = holdExpiredDetail;
    await fill(tester, 0, name: 'Sara Demo', id: 'DEMO1');

    await savePassengers(tester);

    expect(find.text(arabic.holdExpiredMessage), findsOneWidget);
    expect(find.text(arabic.passengersLocked), findsNothing);
    expect(backend.passengerBodies, hasLength(1));
  });

  test('owner changes refused because of upcoming bookings are explained in both languages', () {
    for (final l10n in [arabic, english]) {
      const listing = ApiException('conflict', statusCode: 409, detail: bookedChangeDetail);
      expect(listingFailureText(listing, l10n), l10n.listingBookedChange);
      const archive = ApiException('conflict', statusCode: 409, detail: fleetInUseDetail);
      expect(verificationFailureText(archive, l10n), l10n.fleetInUse);
      const capacity = ApiException('conflict', statusCode: 409, detail: fleetCapacityBookedDetail);
      expect(verificationFailureText(capacity, l10n), l10n.fleetCapacityBooked);
    }
  });
}
