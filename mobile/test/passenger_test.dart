import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/models/passenger.dart';
import 'package:marinego/screens/booking_details_screen.dart';
import 'package:marinego/screens/my_bookings_screen.dart';
import 'package:marinego/screens/owner_manifest_screen.dart';
import 'package:marinego/screens/passenger_details_screen.dart';
import 'package:marinego/services/auth_controller.dart';
import 'package:marinego/services/validators.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// A customer with [bookings], on the details of the first one.
Future<FakeBackend> openBooking(
  WidgetTester tester,
  List<Map<String, dynamic>> bookings, {
  Size size = const Size(800, 4000),
  bool inEnglish = false,
}) async {
  final backend = FakeBackend(profile: profileJson(), trips: [bookableTripJson()])..bookings.addAll(bookings);
  await pumpApp(tester, size: size, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
  if (inEnglish) {
    await tap(tester, find.byType(LanguageButton));
  }
  await tap(tester, find.byTooltip(inEnglish ? english.myBookings : arabic.myBookings));
  await tap(tester, find.byType(BookingTile).first);
  return backend;
}

/// From the booking details to the passenger form.
Future<FakeBackend> openPassengers(
  WidgetTester tester,
  Map<String, dynamic> booking, {
  Size size = const Size(800, 4000),
  bool inEnglish = false,
}) async {
  final backend = await openBooking(tester, [booking], size: size, inEnglish: inEnglish);
  await tap(
    tester,
    find.descendant(of: find.byType(PassengerSummaryCard), matching: find.bySubtype<ButtonStyleButton>()),
  );
  expect(find.byType(PassengerDetailsScreen), findsOneWidget);
  return backend;
}

Finder field(String label, int index) => find.widgetWithText(TextFormField, label).at(index);

Future<void> fill(WidgetTester tester, int index, {String? name, String? id}) async {
  if (name != null) {
    await tester.enterText(field(arabic.passengerNameLabel, index), name);
  }
  if (id != null) {
    await tester.enterText(field(arabic.demoIdLabel, index), id);
  }
  await tester.pump();
}

Future<void> savePassengers(WidgetTester tester) => tap(tester, find.text(arabic.savePassengers));

Map<String, dynamic> manifestJson({List<Map<String, dynamic>>? departures}) => {
      'listing_id': 1,
      'title': 'رحلة معتمدة',
      'departures': departures ??
          [
            {
              'departure_at': '2035-12-05T17:00:00+03:00',
              'reserved': 5,
              'submitted': 2,
              'complete': false,
              'bookings': [
                {
                  'booking_id': 801,
                  'booking_type': 'shared',
                  'status': 'pending',
                  'seat_count': 2,
                  'submitted': 2,
                  'complete': true,
                  'passengers': [
                    {'full_name': 'سارة التجريبية', 'id_number_last4': '0123'},
                    {'full_name': 'Omar Demo', 'id_number_last4': '0456'},
                  ],
                  'payment': ownerPaymentJson(),
                  'can_confirm_completion': false,
                  'can_cancel': true,
                },
                {
                  'booking_id': 802,
                  'booking_type': 'shared',
                  'status': 'confirmed',
                  'seat_count': 3,
                  'submitted': 0,
                  'complete': false,
                  'passengers': <Map<String, dynamic>>[],
                  'payment': ownerPaymentJson(status: 'held'),
                  'can_confirm_completion': false,
                  'can_cancel': true,
                },
              ],
            },
          ],
    };

/// A boat owner on the details of their approved listing.
Future<FakeBackend> openOwnerListing(WidgetTester tester, {Size size = const Size(800, 4000), bool showcase = false}) async {
  final backend = FakeBackend(profile: profileJson(role: 'boat_owner'))
    ..ownerListings.add(ownerListingJson(id: 1, title: 'رحلة معتمدة', status: 'published', isShowcase: showcase));
  await pumpApp(tester, size: size, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
  await tap(tester, find.byTooltip(arabic.ownerDashboardTitle));
  await tap(tester, find.text('رحلة معتمدة'));
  return backend;
}

void main() {
  group('models and validation', () {
    test('passenger lists are read from the server and new passengers are sent without an ID', () {
      final data = BookingPassengers.fromJson({
        'booking_id': 7,
        'trip_title': 'رحلة',
        'booking_type': 'full_charter',
        'status': 'pending',
        'departure_at': '2035-12-05T17:00:00+03:00',
        'seat_count': 4,
        'submitted': 1,
        'remaining': 3,
        'complete': false,
        'can_edit': true,
        'version': 2,
        'passengers': [
          {'id': 3, 'full_name': 'Sara Demo', 'id_number': 'DEMO1', 'updated_at': '2035-11-22T09:00:00Z'},
        ],
      });
      expect((data.seatCount, data.remaining, data.version, data.passengers.single.id), (4, 3, 2, 3));
      expect(data.tripTitle, 'رحلة');
      expect(const PassengerDraft(fullName: 'A B', idNumber: 'DEMO1').toJson(), {'full_name': 'A B', 'id_number': 'DEMO1'});
      expect(const PassengerDraft(id: 3, fullName: 'A B', idNumber: 'DEMO1').toJson()['id'], 3);
    });

    test('only fictional DEMO IDs are accepted', () {
      expect(validateDemoIdNumber('DEMO482913'), isNull);
      expect(validateDemoIdNumber(' demo 4829 13 '), isNull);
      expect(normalizeIdNumber(' demo 4829 13 '), 'DEMO482913');
      expect(validateDemoIdNumber(''), InputError.required);
      for (final invalid in ['1012345678', '2123456789', 'A12345678', 'DEMO', 'DEMO-12', 'DEMO${'1' * 17}']) {
        expect(validateDemoIdNumber(invalid), InputError.invalidDemoId, reason: invalid);
      }
    });
  });

  group('booking details', () {
    testWidgets('an upcoming booking shows how many passengers are added and opens the form', (tester) async {
      await openBooking(tester, [bookingJson(seatCount: 3, passengersSubmitted: 1)]);

      expect(find.byType(PassengerSummaryCard), findsOneWidget);
      expect(find.text(arabic.passengersProgress(1, 3)), findsOneWidget);
      expect(find.text(arabic.passengersRemaining(2)), findsOneWidget);
      await tap(tester, find.text(arabic.editPassengerDetails));
      expect(find.byType(PassengerDetailsScreen), findsOneWidget);
    });

    testWidgets('a booking without passengers offers to add them', (tester) async {
      await openBooking(tester, [bookingJson()]);
      expect(find.text(arabic.addPassengerDetails), findsOneWidget);
      expect(find.text('باقي بيانات راكبين'), findsOneWidget);
    });

    testWidgets('a cancelled booking only lets the customer view the saved details', (tester) async {
      await openBooking(tester, [
        bookingJson(status: 'cancelled', canCancel: false, passengersSubmitted: 1),
      ]);
      expect(find.text(arabic.viewPassengerDetails), findsOneWidget);
      expect(find.text(arabic.addPassengerDetails), findsNothing);
    });

    testWidgets('a cancelled booking without details has no passenger section', (tester) async {
      await openBooking(tester, [bookingJson(status: 'cancelled', canCancel: false)]);
      expect(find.byType(PassengerSummaryCard), findsNothing);
    });

    testWidgets('My bookings shows the completion of upcoming bookings', (tester) async {
      final backend = FakeBackend(profile: profileJson(), trips: [bookableTripJson()])
        ..bookings.addAll([
          bookingJson(id: 1, title: 'ناقصة', passengersSubmitted: 1),
          bookingJson(id: 2, title: 'مكتملة', departure: '2035-12-06T17:00:00+03:00', passengersSubmitted: 2),
          bookingJson(id: 3, title: 'ملغاة', status: 'cancelled', canCancel: false),
        ]);
      await pumpApp(tester, size: const Size(800, 3000), apiClient: backend.client,
          authService: FakeAuthService(signedIn: true));
      await tap(tester, find.byTooltip(arabic.myBookings));

      expect(find.text(arabic.passengersProgress(1, 2)), findsOneWidget);
      expect(find.text(arabic.passengersProgress(2, 2)), findsOneWidget);
      expect(find.text(arabic.passengersProgress(0, 2)), findsNothing);  // Cancelled: nothing left to add.
    });
  });

  group('shared booking form', () {
    testWidgets('one form per booked seat; the customer saves part of the list', (tester) async {
      final backend = await openPassengers(tester, bookingJson(seatCount: 2));

      expect(find.text(arabic.passengerNumber(1)), findsOneWidget);
      expect(find.text(arabic.passengerNumber(2)), findsOneWidget);
      expect(find.text(arabic.addPassenger), findsNothing);
      expect(find.text(arabic.demoIdNotice), findsOneWidget);
      expect(find.text(arabic.passengersProgress(0, 2)), findsOneWidget);

      await fill(tester, 0, name: '  سارة   التجريبية ', id: 'demo 4829');
      expect(find.text(arabic.unsavedChanges), findsOneWidget);
      await savePassengers(tester);

      expect(backend.passengerBodies.single, {
        'expected_version': 0,
        'passengers': [
          {'full_name': 'سارة التجريبية', 'id_number': 'DEMO4829'},
        ],
      });
      expect(find.text(arabic.passengersSaved), findsOneWidget);
      expect(find.text(arabic.passengersProgress(1, 2)), findsOneWidget);
      expect(find.text('باقي بيانات راكب واحد'), findsOneWidget);
      expect(find.text(arabic.unsavedChanges), findsNothing);

      // Back on the booking, the count is refreshed.
      await tap(tester, find.byType(BackButton));
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
      expect(find.text(arabic.passengersProgress(1, 2)), findsOneWidget);
    });

    testWidgets('a single seat asks for "your details"', (tester) async {
      await openPassengers(tester, bookingJson(seatCount: 1));
      expect(find.text(arabic.yourDetailsTitle), findsOneWidget);
      expect(find.text(arabic.passengerNumber(1)), findsNothing);
    });

    testWidgets('a half-filled passenger and a real-looking ID are refused before sending', (tester) async {
      final backend = await openPassengers(tester, bookingJson(seatCount: 2));

      await fill(tester, 0, name: 'سارة التجريبية');
      await savePassengers(tester);
      expect(find.text(arabic.errorRequired), findsOneWidget);
      expect(find.text(arabic.passengersCheckDetails), findsOneWidget);

      await fill(tester, 0, id: '1012345678');
      await savePassengers(tester);
      expect(find.text(arabic.errorDemoIdNumber), findsOneWidget);

      await fill(tester, 1, name: '12345', id: 'DEMO1');
      await savePassengers(tester);
      expect(find.text(arabic.errorNameNeedsLetters), findsOneWidget);
      expect(backend.passengerBodies, isEmpty);
    });

    testWidgets('two passengers cannot share an ID', (tester) async {
      final backend = await openPassengers(tester, bookingJson(seatCount: 2));
      await fill(tester, 0, name: 'Sara Demo', id: 'DEMO1');
      await fill(tester, 1, name: 'Omar Demo', id: 'demo1');

      await savePassengers(tester);

      expect(find.text(arabic.errorDuplicateIdNumber), findsNWidgets(2));
      expect(backend.passengerBodies, isEmpty);
    });

    testWidgets('editing keeps the saved passenger and clearing a seat removes it', (tester) async {
      final backend = await openPassengers(tester, bookingJson(seatCount: 2));
      await fill(tester, 0, name: 'Sara Demo', id: 'DEMO1');
      await fill(tester, 1, name: 'Omar Demo', id: 'DEMO2');
      await savePassengers(tester);
      final ids = [for (final passenger in backend.passengerLists[900]!) passenger['id']];

      await fill(tester, 0, name: 'Sara Ali Demo');
      await tap(tester, find.byTooltip(arabic.clearPassenger(2)));
      await savePassengers(tester);

      expect(backend.passengerBodies.last, {
        'expected_version': 1,
        'passengers': [
          {'id': ids.first, 'full_name': 'Sara Ali Demo', 'id_number': 'DEMO1'},
        ],
      });
      expect(find.text(arabic.passengersProgress(1, 2)), findsOneWidget);
    });
  });

  group('full charter form', () {
    testWidgets('the group is added one by one up to the party size', (tester) async {
      final backend = await openPassengers(tester, bookingJson(bookingType: 'full_charter', seatCount: 3));

      expect(find.text(arabic.groupPassengersTitle), findsOneWidget);
      expect(find.text(arabic.charterPassengersIntro(3)), findsOneWidget);
      expect(find.widgetWithText(TextFormField, arabic.passengerNameLabel), findsOneWidget);

      await fill(tester, 0, name: 'Fahad Demo', id: 'DEMO10');
      await tap(tester, find.text(arabic.addPassenger));
      await fill(tester, 1, name: 'Huda Demo', id: 'DEMO11');
      await tap(tester, find.text(arabic.addPassenger));
      expect(find.widgetWithText(TextFormField, arabic.passengerNameLabel), findsNWidgets(3));
      expect(find.text(arabic.addPassenger), findsNothing, reason: 'the party is full');

      await tap(tester, find.byTooltip(arabic.removePassenger(3)));
      expect(find.text(arabic.addPassenger), findsOneWidget);
      await savePassengers(tester);

      expect((backend.passengerBodies.single['passengers'] as List).length, 2);
      expect(find.text(arabic.passengersProgress(2, 3)), findsOneWidget);
      expect(find.text('باقي بيانات راكب واحد'), findsOneWidget);
    });

    testWidgets('saved passengers come back for editing without duplicates', (tester) async {
      final booking = bookingJson(bookingType: 'full_charter', seatCount: 4, passengersSubmitted: 2);
      final backend = FakeBackend(profile: profileJson(), trips: [bookableTripJson()])
        ..bookings.add(booking)
        ..passengerLists[900] = [
          {'id': 41, 'full_name': 'Fahad Demo', 'id_number': 'DEMO10', 'updated_at': '2035-11-22T09:00:00Z'},
          {'id': 42, 'full_name': 'Huda Demo', 'id_number': 'DEMO11', 'updated_at': '2035-11-22T09:00:00Z'},
        ]
        ..passengerVersions[900] = 3;
      await pumpApp(tester, size: const Size(800, 4000), apiClient: backend.client,
          authService: FakeAuthService(signedIn: true));
      await tap(tester, find.byTooltip(arabic.myBookings));
      await tap(tester, find.byType(BookingTile));
      await tap(tester, find.text(arabic.editPassengerDetails));

      expect(find.text('Fahad Demo'), findsOneWidget);
      expect(find.text('Huda Demo'), findsOneWidget);
      await savePassengers(tester);

      expect(backend.passengerBodies.single, {
        'expected_version': 3,
        'passengers': [
          {'id': 41, 'full_name': 'Fahad Demo', 'id_number': 'DEMO10'},
          {'id': 42, 'full_name': 'Huda Demo', 'id_number': 'DEMO11'},
        ],
      });
      expect(backend.passengerLists[900], hasLength(2));
    });
  });

  group('saving and leaving', () {
    testWidgets('leaving with unsaved changes asks first', (tester) async {
      await openPassengers(tester, bookingJson());
      await fill(tester, 0, name: 'Sara Demo');

      await tap(tester, find.byType(BackButton));
      expect(find.text(arabic.discardChangesTitle), findsOneWidget);
      await tap(tester, find.text(arabic.keepEditing));
      expect(find.byType(PassengerDetailsScreen), findsOneWidget);
      expect(find.text('Sara Demo'), findsOneWidget);

      await tap(tester, find.byType(BackButton));
      await tap(tester, find.text(arabic.discardChanges));
      expect(find.byType(PassengerDetailsScreen), findsNothing);
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
    });

    testWidgets('leaving without changes does not ask', (tester) async {
      await openPassengers(tester, bookingJson());
      await tap(tester, find.byType(BackButton));
      expect(find.text(arabic.discardChangesTitle), findsNothing);
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
    });

    testWidgets('a list saved on another device is reloaded instead of overwritten', (tester) async {
      final backend = await openPassengers(tester, bookingJson());
      backend
        ..passengerLists[900] = [
          {'id': 77, 'full_name': 'Noura Demo', 'id_number': 'DEMO77', 'updated_at': '2035-11-22T09:00:00Z'},
        ]
        ..passengerVersions[900] = 1;
      await fill(tester, 0, name: 'Sara Demo', id: 'DEMO1');

      await savePassengers(tester);

      expect(find.text(arabic.passengersOutdated), findsOneWidget);
      expect(find.text('Noura Demo'), findsOneWidget);
      expect(find.text('Sara Demo'), findsNothing);
      expect(backend.passengerLists[900]!.single['full_name'], 'Noura Demo');
    });

    testWidgets('a booking cancelled meanwhile becomes read-only', (tester) async {
      final backend = await openPassengers(tester, bookingJson());
      backend.bookings.single['can_edit_passengers'] = false;
      await fill(tester, 0, name: 'Sara Demo', id: 'DEMO1');

      await savePassengers(tester);

      expect(find.text(arabic.passengersLocked), findsOneWidget);
      expect(find.text(arabic.savePassengers), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
    });

    testWidgets('a failed save keeps what was typed and can be retried', (tester) async {
      final backend = await openPassengers(tester, bookingJson())..savePassengersStatus = 503;
      await fill(tester, 0, name: 'Sara Demo', id: 'DEMO1');

      await savePassengers(tester);
      expect(find.text(arabic.passengersSaveFailed), findsOneWidget);
      expect(find.text('Sara Demo'), findsOneWidget);

      backend.savePassengersStatus = null;
      await savePassengers(tester);
      expect(find.text(arabic.passengersSaved), findsOneWidget);
      expect(backend.passengerLists[900], hasLength(1));
    });

    testWidgets('a duplicate ID reported by the server is explained', (tester) async {
      final backend = await openPassengers(tester, bookingJson())
        ..savePassengersStatus = 422
        ..savePassengersDetail = duplicateIdDetail;
      await fill(tester, 0, name: 'Sara Demo', id: 'DEMO1');
      await savePassengers(tester);
      expect(find.text(arabic.errorDuplicateIdNumber), findsOneWidget);
      expect(backend.passengerLists[900], isNull);
    });

    testWidgets('loading errors can be retried', (tester) async {
      final backend = await openBooking(tester, [bookingJson()]);
      backend.passengersStatus = 503;
      await tap(tester, find.text(arabic.addPassengerDetails));

      expect(find.text(arabic.passengersLoadFailed), findsOneWidget);
      backend.passengersStatus = null;
      await tap(tester, find.text(arabic.retry));
      expect(find.text(arabic.savePassengers), findsOneWidget);
    });

    testWidgets('read-only lists show the saved passengers', (tester) async {
      final backend = FakeBackend(profile: profileJson(), trips: [bookableTripJson()])
        ..bookings.add(bookingJson(status: 'completed', canCancel: false, passengersSubmitted: 1,
            departure: '2025-01-05T17:00:00+03:00'))
        ..passengerLists[900] = [
          {'id': 5, 'full_name': 'Sara Demo', 'id_number': 'DEMO5', 'updated_at': '2035-11-22T09:00:00Z'},
        ];
      await pumpApp(tester, size: const Size(800, 4000), apiClient: backend.client,
          authService: FakeAuthService(signedIn: true));
      await tap(tester, find.byTooltip(arabic.myBookings));
      await tap(tester, find.byType(BookingTile));
      await tap(tester, find.text(arabic.viewPassengerDetails));

      expect(find.text(arabic.passengersLocked), findsOneWidget);
      expect(find.text('Sara Demo'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      expect(backend.passengerBodies, isEmpty);
    });

    testWidgets('only customers can open the passenger form', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner'));
      final auth = AuthController(authService: FakeAuthService(signedIn: true), apiClient: backend.client);
      await tester.pumpWidget(
        localizedTestApp(PassengerDetailsScreen(auth: auth, onToggleLanguage: () {}, bookingId: 900)),
      );
      await tester.pumpAndSettle();

      expect(find.text(arabic.customerOnlyTitle), findsOneWidget);
      expect(backend.bookingRequests, isEmpty);
    });
  });

  group('owner passenger list', () {
    testWidgets('the owner opens the read-only list of their listing', (tester) async {
      final backend = await openOwnerListing(tester);
      backend.manifests[1] = manifestJson();

      await tap(tester, find.text(arabic.viewPassengerList));

      expect(find.byType(OwnerManifestScreen), findsOneWidget);
      expect(backend.listingRequests.last, 'GET /owner/listings/1/manifest');
      expect(find.text(arabic.manifestDepartureSummary(5, 2)), findsOneWidget);
      expect(find.text(arabic.bookingNumber(801)), findsOneWidget);
      expect(find.text(arabic.bookingNumber(802)), findsOneWidget);
      expect(find.text('سارة التجريبية'), findsOneWidget);
      expect(find.text(arabic.idEndingWith('0123')), findsOneWidget);
      expect(find.text(arabic.detailsComplete), findsOneWidget);
      expect(find.text(arabic.detailsIncomplete), findsOneWidget);
      // Missing passengers are counted, never invented.
      expect(find.text('لم تُضف بيانات 3 ركاب بعد'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
    });

    testWidgets('a listing without upcoming bookings says so', (tester) async {
      await openOwnerListing(tester);
      await tap(tester, find.text(arabic.viewPassengerList));
      expect(find.text(arabic.manifestEmptyTitle), findsOneWidget);
      expect(find.text(arabic.manifestEmptyBody), findsOneWidget);
    });

    testWidgets('loading errors can be retried', (tester) async {
      final backend = await openOwnerListing(tester);
      backend
        ..manifestStatus = 503
        ..manifests[1] = manifestJson();
      await tap(tester, find.text(arabic.viewPassengerList));
      expect(find.text(arabic.manifestLoadFailed), findsOneWidget);

      backend.manifestStatus = null;
      await tap(tester, find.text(arabic.retry));
      expect(find.text(arabic.bookingNumber(801)), findsOneWidget);
    });

    testWidgets('showcase listings have no passenger list', (tester) async {
      await openOwnerListing(tester, showcase: true);
      expect(find.text(arabic.viewPassengerList), findsNothing);
    });

    testWidgets('other roles opening the passenger list see why they cannot use it', (tester) async {
      final backend = FakeBackend(profile: profileJson());
      final auth = AuthController(authService: FakeAuthService(signedIn: true), apiClient: backend.client);
      await tester.pumpWidget(localizedTestApp(OwnerManifestScreen(auth: auth, onToggleLanguage: () {}, listingId: 1)));
      await tester.pumpAndSettle();

      expect(find.text(arabic.ownerOnlyTitle), findsOneWidget);
      expect(backend.listingRequests, isEmpty);
    });
  });

  group('responsive layout', () {
    for (final width in [320.0, 360.0, 390.0, 430.0, 768.0, 1024.0, 1440.0]) {
      for (final language in ['ar', 'en']) {
        testWidgets('passenger forms and owner list at $width px ($language)', (tester) async {
          final size = Size(width, 5000);
          final englishUi = language == 'en';
          final backend = await openPassengers(
            tester,
            bookingJson(bookingType: 'full_charter', seatCount: 3, passengersSubmitted: 0),
            size: size,
            inEnglish: englishUi,
          );
          expect(tester.takeException(), isNull);
          final l10n = englishUi ? english : arabic;
          await tap(tester, find.text(l10n.addPassenger));
          await tap(tester, find.text(l10n.addPassenger));
          await tester.enterText(find.widgetWithText(TextFormField, l10n.passengerNameLabel).first, 'Abdulrahman Mohammed Demo');
          await tester.enterText(find.widgetWithText(TextFormField, l10n.demoIdLabel).first, 'DEMO1234567890123456');
          await tap(tester, find.text(l10n.savePassengers));
          expect(tester.takeException(), isNull);
          expect(backend.passengerLists[900], hasLength(1));
          expect(find.text(l10n.passengersProgress(1, 3)), findsOneWidget);

          // Every action stays at least 48 px tall and inside the screen.
          for (final button in find.byType(IconButton).evaluate()) {
            final rect = tester.getRect(find.byWidget(button.widget));
            expect(rect.height, greaterThanOrEqualTo(48));
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(width));
          }

          final owner = FakeBackend(profile: profileJson(role: 'boat_owner'))
            ..ownerListings.add(ownerListingJson(id: 1, title: 'رحلة معتمدة', status: 'published'))
            ..manifests[1] = manifestJson();
          final auth = AuthController(authService: FakeAuthService(signedIn: true), apiClient: owner.client);
          await tester.pumpWidget(localizedTestApp(
            OwnerManifestScreen(auth: auth, onToggleLanguage: () {}, listingId: 1),
            locale: Locale(language),
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(l10n.bookingNumber(801)), findsOneWidget);
        });
      }
    }

    testWidgets('form fields follow the reading direction', (tester) async {
      await openPassengers(tester, bookingJson(), size: const Size(390, 4000));
      final nameField = tester.getRect(field(arabic.passengerNameLabel, 0));
      final nameIcon = tester.getRect(find.byIcon(Icons.person_outline).first);
      expect(nameIcon.center.dx, greaterThan(nameField.center.dx), reason: 'Arabic starts on the right');
      // The demo ID itself is always typed left to right.
      final idField = tester.widget<TextField>(
        find.descendant(of: field(arabic.demoIdLabel, 0), matching: find.byType(TextField)),
      );
      expect(idField.textDirection, TextDirection.ltr);
    });
  });
}
