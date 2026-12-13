// Issue #11: the simulated payment protection (escrow) screens, for the customer and the boat owner.
import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/models/booking.dart';
import 'package:marinego/screens/booking_details_screen.dart';
import 'package:marinego/widgets/booking_widgets.dart';
import 'package:marinego/widgets/review_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'passenger_test.dart' show manifestJson, openBooking, openOwnerListing, tap;
import 'test_helpers.dart';

Finder button(String label) => find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>());

/// The confirming button of the open dialog, which may share its label with the button that opened it.
Finder dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(FilledButton, label));

void main() {
  group('models', () {
    test('the customer and the owner read the same payment states', () {
      final customer = SimulatedPayment.fromJson(paymentJson(status: 'held', ownerConfirmed: true));
      expect((customer.status, customer.amountSar, customer.ownerConfirmed, customer.disputed),
          (PaymentStatus.held, 300, true, false));

      final owner = SimulatedPayment.fromJson(ownerPaymentJson(status: 'held', disputed: true));
      expect((owner.status, owner.amountSar, owner.disputed), (PaymentStatus.held, null, true));
      expect(() => PaymentStatus.fromApi('paid'), throwsFormatException);
    });
  });

  group('customer', () {
    testWidgets('a pending booking shows the demo payment and pays only after confirming', (tester) async {
      final backend = await openBooking(tester, [bookingJson(passengersSubmitted: 2, canPay: true)]);

      expect(find.byType(SimulatedPaymentCard), findsOneWidget);
      expect(find.text(arabic.demoSimulation), findsOneWidget);
      expect(find.text(arabic.paymentStatusPending), findsOneWidget);
      expect(find.text(arabic.paymentPendingHint), findsOneWidget);

      await tap(tester, button(arabic.payNow));
      expect(find.text(arabic.payConfirmTitle), findsOneWidget);
      await tap(tester, find.text(arabic.cancel));
      expect(backend.bookingRequests.where((request) => request.endsWith('/pay')), isEmpty);

      await tap(tester, button(arabic.payNow));
      await tap(tester, button(arabic.payConfirm));

      expect(backend.bookingRequests.last, 'POST /bookings/900/pay');
      expect(find.text(arabic.paymentHeldMessage), findsOneWidget);
      expect(find.text(arabic.paymentStatusHeld), findsOneWidget);
      expect(find.text(arabic.bookingStatusConfirmed), findsOneWidget);
      expect(button(arabic.payNow), findsNothing);
    });

    testWidgets('paying needs every passenger first', (tester) async {
      await openBooking(tester, [bookingJson(passengersSubmitted: 1)]);

      expect(find.text(arabic.paymentNeedsPassengers), findsOneWidget);
      expect(button(arabic.payNow), findsNothing);
    });

    testWidgets('a held payment explains that the owner does not receive it yet', (tester) async {
      await openBooking(tester, [bookingJson(status: 'confirmed', passengersSubmitted: 2)]);

      expect(find.text(arabic.paymentStatusHeld), findsOneWidget);
      expect(find.text(arabic.paymentHeldHint), findsOneWidget);
      expect(find.textContaining(arabic.paymentAfterTripHint('').split('(').first), findsOneWidget);
      expect(button(arabic.confirmTripCompleted), findsNothing);
      expect(button(arabic.reportProblem), findsNothing);
    });

    testWidgets('after the owner confirms, the customer confirms and the payment is released', (tester) async {
      final backend = await openBooking(tester, [
        bookingJson(status: 'confirmed', passengersSubmitted: 2, canCancel: false, ownerConfirmed: true,
            canConfirmCompletion: true, canDispute: true),
      ]);
      expect(find.text(arabic.paymentOwnerConfirmedHint), findsOneWidget);

      await tap(tester, button(arabic.confirmTripCompleted));
      expect(find.text(arabic.confirmTripBody), findsOneWidget);
      await tap(tester, button(arabic.confirmAndRelease));

      expect(backend.bookingRequests.last, 'POST /bookings/900/confirm-completion');
      expect(find.text(arabic.paymentStatusReleased), findsOneWidget);
      expect(find.text(arabic.paymentReleasedHint), findsOneWidget);
      expect(button(arabic.reportProblem), findsNothing);
    });

    testWidgets('a reported problem keeps the payment held', (tester) async {
      final backend = await openBooking(tester, [
        bookingJson(status: 'confirmed', passengersSubmitted: 2, canCancel: false, canDispute: true),
      ]);
      expect(find.text(arabic.paymentAwaitingOwnerHint), findsOneWidget);

      await tap(tester, button(arabic.reportProblem));
      expect(find.byType(ReasonDialog), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'لم يُبحر القارب أبدًا');
      await tap(tester, button(arabic.disputeSubmit));

      expect(backend.bookingRequests.last, 'POST /bookings/900/dispute');
      expect(backend.disputeBodies.single, {'reason': 'لم يُبحر القارب أبدًا'});
      expect(find.text(arabic.paymentStatusHeld), findsOneWidget);
      expect(find.text(arabic.paymentDisputedHint), findsOneWidget);
      expect(button(arabic.confirmTripCompleted), findsNothing);
    });

    testWidgets('cancelling a paid booking shows the full refund', (tester) async {
      await openBooking(tester, [bookingJson(status: 'confirmed', passengersSubmitted: 2)]);

      await tap(tester, find.widgetWithText(OutlinedButton, arabic.cancelBooking));
      expect(find.text(arabic.confirmCancelBody), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, arabic.cancelBooking));

      expect(find.text(arabic.paymentStatusRefunded), findsOneWidget);
      expect(find.text(arabic.paymentRefundedHint), findsOneWidget);
    });

    testWidgets('cancelling an unpaid booking records nothing to refund', (tester) async {
      await openBooking(tester, [bookingJson()]);

      await tap(tester, find.widgetWithText(OutlinedButton, arabic.cancelBooking));
      await tap(tester, find.widgetWithText(FilledButton, arabic.cancelBooking));

      expect(find.text(arabic.paymentStatusCancelled), findsOneWidget);
      expect(find.text(arabic.paymentCancelledHint), findsOneWidget);
      expect(find.text(arabic.paymentStatusRefunded), findsNothing);
    });

    testWidgets('an action the server refuses reloads the booking and says it changed', (tester) async {
      final backend = await openBooking(tester, [bookingJson(passengersSubmitted: 2, canPay: true)]);
      backend.bookings.single['can_pay'] = false;  // e.g. cancelled on another device meanwhile

      await tap(tester, button(arabic.payNow));
      await tap(tester, button(arabic.payConfirm));

      expect(find.text(arabic.escrowStateChanged), findsOneWidget);
      expect(find.text(arabic.paymentStatusPending), findsOneWidget);
      expect(button(arabic.payNow), findsNothing);
    });

    testWidgets('the payment is labelled as a simulation in English too', (tester) async {
      await openBooking(tester, [bookingJson(passengersSubmitted: 2, canPay: true)], inEnglish: true);

      expect(find.text(english.demoSimulation), findsOneWidget);
      expect(find.text(english.payNow), findsOneWidget);
      expect(find.text(english.paymentAmountLabel('SAR 300')), findsOneWidget);
    });
  });

  group('boat owner', () {
    Map<String, dynamic> endedTrip({bool ownerConfirmed = false, bool disputed = false, bool canConfirm = true}) {
      final manifest = manifestJson();
      final booking = (((manifest['departures'] as List).first as Map)['bookings'] as List)[1] as Map<String, dynamic>;
      booking
        ..['payment'] = ownerPaymentJson(status: 'held', ownerConfirmed: ownerConfirmed, disputed: disputed)
        ..['can_confirm_completion'] = canConfirm
        ..['can_cancel'] = false;
      return manifest;
    }

    testWidgets('the list explains the escrow and offers no way to release a payment', (tester) async {
      final backend = await openOwnerListing(tester);
      backend.manifests[1] = manifestJson();
      await tap(tester, find.text(arabic.viewPassengerList));

      expect(find.text(arabic.ownerEscrowNote), findsOneWidget);
      expect(find.text(arabic.demoSimulation), findsNWidgets(3));
      expect(find.text(arabic.paymentStatusPending), findsOneWidget);
      expect(find.text(arabic.paymentStatusHeld), findsOneWidget);
      expect(find.textContaining('SAR'), findsNothing);  // The owner never sees the amount.
      expect(find.textContaining(arabic.confirmAndRelease), findsNothing);
      expect(button(arabic.ownerCancelBooking), findsNWidgets(2));
    });

    testWidgets('confirming a finished trip keeps the payment held until the customer confirms', (tester) async {
      final backend = await openOwnerListing(tester);
      backend.manifests[1] = endedTrip();
      await tap(tester, find.text(arabic.viewPassengerList));

      await tap(tester, button(arabic.ownerConfirmTrip));
      expect(find.text(arabic.ownerConfirmTripBody), findsOneWidget);
      await tap(tester, dialogButton(arabic.ownerConfirmTrip));

      expect(backend.ownerBookingRequests.single, 'POST /owner/bookings/802/confirm-completion');
      expect(find.text(arabic.ownerTripConfirmedMessage), findsOneWidget);
      expect(find.text(arabic.ownerAwaitingCustomer), findsOneWidget);
      expect(find.text(arabic.paymentStatusHeld), findsOneWidget);
      expect(button(arabic.ownerConfirmTrip), findsNothing);
    });

    testWidgets('a disputed trip is shown as held for review', (tester) async {
      final backend = await openOwnerListing(tester);
      backend.manifests[1] = endedTrip(disputed: true, canConfirm: false);
      await tap(tester, find.text(arabic.viewPassengerList));

      expect(find.text(arabic.ownerDisputed), findsOneWidget);
      expect(button(arabic.ownerConfirmTrip), findsNothing);
    });

    testWidgets('cancelling a booking needs a reason for the customer', (tester) async {
      final backend = await openOwnerListing(tester);
      backend.manifests[1] = manifestJson();
      await tap(tester, find.text(arabic.viewPassengerList));

      await tap(tester, button(arabic.ownerCancelBooking).last);
      expect(find.text(arabic.ownerCancelHint), findsOneWidget);
      await tap(tester, dialogButton(arabic.ownerCancelBooking));
      expect(backend.ownerBookingRequests, isEmpty);  // An empty reason is refused before sending.

      await tester.enterText(find.byType(TextFormField), 'عطل في محرك القارب');
      await tap(tester, dialogButton(arabic.ownerCancelBooking));

      expect(backend.ownerBookingRequests.single, 'POST /owner/bookings/802/cancel');
      expect(backend.ownerCancelBodies.single, {'reason': 'عطل في محرك القارب'});
      expect(find.text(arabic.ownerBookingCancelledMessage), findsOneWidget);
      expect(find.text(arabic.bookingNumber(802)), findsNothing);
    });

    testWidgets('a refused owner action reloads the list', (tester) async {
      final backend = await openOwnerListing(tester);
      backend
        ..manifests[1] = endedTrip()
        ..ownerBookingStatus = 409;
      await tap(tester, find.text(arabic.viewPassengerList));

      await tap(tester, button(arabic.ownerConfirmTrip));
      await tap(tester, dialogButton(arabic.ownerConfirmTrip));

      expect(find.text(arabic.escrowStateChanged), findsOneWidget);
      expect(backend.listingRequests.where((request) => request.endsWith('/manifest')), hasLength(2));
    });
  });

  for (final inEnglish in [false, true]) {
    testWidgets('the payment card fits a 320 px phone (${inEnglish ? 'English' : 'Arabic'})', (tester) async {
      await openBooking(
        tester,
        [bookingJson(status: 'confirmed', passengersSubmitted: 2, ownerConfirmed: true, canConfirmCompletion: true,
            canDispute: true)],
        size: const Size(320, 4000),
        inEnglish: inEnglish,
      );
      expect(find.byType(PaymentStatusPill), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  group('trip that lost its verification', () {
    testWidgets('an upcoming booking warns and keeps the cancellation', (tester) async {
      await openBooking(tester, [bookingJson(status: 'confirmed', passengersSubmitted: 2, tripVerified: false)]);

      expect(find.text(arabic.tripNotVerifiedWarning), findsOneWidget);
      expect(button(arabic.cancelBooking), findsOneWidget);
    });

    testWidgets('a completed booking shows no warning', (tester) async {
      await openBooking(tester, [
        bookingJson(status: 'completed', canCancel: false, passengersSubmitted: 2, tripVerified: false),
      ]);

      expect(find.text(arabic.tripNotVerifiedWarning), findsNothing);
    });

    testWidgets('a trip on hold explains why it cannot be confirmed, in English too', (tester) async {
      await openBooking(
        tester,
        [bookingJson(status: 'confirmed', passengersSubmitted: 2, canCancel: false, ownerConfirmed: true,
            completionOnHold: true, canDispute: true)],
        inEnglish: true,
      );

      expect(find.text(english.completionOnHold), findsOneWidget);
      expect(button(english.confirmTripCompleted), findsNothing);
      expect(button(english.reportProblem), findsOneWidget);
    });

    testWidgets('a confirmation refused because the trip went on hold says so', (tester) async {
      final backend = await openBooking(tester, [
        bookingJson(status: 'confirmed', passengersSubmitted: 2, canCancel: false, ownerConfirmed: true,
            canConfirmCompletion: true, canDispute: true),
      ]);
      backend.bookings.single['completion_on_hold'] = true; // suspended meanwhile

      await tap(tester, button(arabic.confirmTripCompleted));
      await tap(tester, button(arabic.confirmAndRelease));

      expect(find.text(arabic.completionOnHold), findsWidgets);
      expect(find.text(arabic.escrowStateChanged), findsNothing);
      expect(backend.bookings.single['payment']['status'], 'held');
    });
  });
}
