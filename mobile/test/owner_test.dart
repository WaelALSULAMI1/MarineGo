import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/models/trip.dart';
import 'package:marinego/screens/owner_dashboard_screen.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/listing_status_badge.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

Finder field(String label) => find.widgetWithText(TextFormField, label);

Finder inDialog(String text) => find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

Future<FakeBackend> start(
  WidgetTester tester, {
  List<Map<String, dynamic>> listings = const [],
  String role = 'boat_owner',
  Size size = const Size(800, 4000),
}) async {
  final backend = FakeBackend(profile: profileJson(role: role))..ownerListings.addAll(listings);
  await pumpApp(tester, size: size, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
  return backend;
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openDashboard(WidgetTester tester) => tap(tester, find.byTooltip(arabic.ownerDashboardTitle));

Future<void> openNewListingForm(WidgetTester tester) => tap(tester, find.text(arabic.newListing));

Future<void> save(WidgetTester tester) => tap(tester, find.text(arabic.saveDraft));

/// Opens the time picker and accepts the suggested time (08:00 for departure, two hours later for the return).
Future<void> acceptTime(WidgetTester tester, String label) async {
  await tap(tester, find.textContaining('$label:'));
  final ok = MaterialLocalizations.of(tester.element(find.byType(TimePickerDialog))).okButtonLabel;
  await tester.tap(find.text(ok));
  await tester.pumpAndSettle();
}

Future<void> fillValidListing(WidgetTester tester, {String price = '175.5', bool chooseMarinaFromList = true}) async {
  await tester.enterText(field(arabic.listingTitleLabel), '  رحلة   صيد صباحية ');
  await tester.enterText(field(arabic.descriptionLabel), 'رحلة صيد ممتعة مع طاقم ذي خبرة ومعدات كاملة.');
  await tap(tester, find.byType(DropdownButtonFormField<TripCategory>));
  await tap(tester, find.text(arabic.categoryFishing).last);
  await tester.enterText(field(arabic.priceFieldLabel), price);
  await tester.enterText(field(arabic.capacityFieldLabel), '8');
  if (chooseMarinaFromList) {
    await chooseMarina(tester, 'نادي جدة لليخوت، أبحر، جدة');
  }
  await acceptTime(tester, arabic.departureTimeLabel);
  await acceptTime(tester, arabic.returnTimeLabel);
}

Future<void> openListing(WidgetTester tester, String title) => tap(tester, find.text(title));

Future<void> chooseMarina(WidgetTester tester, String name) async {
  await tap(tester, find.byType(DropdownButtonFormField<int>));
  await tap(tester, find.text(name).last);
}

void main() {
  group('dashboard', () {
    testWidgets('only boat owners get the dashboard button in the top bar', (tester) async {
      await start(tester, role: 'customer');
      expect(find.byTooltip(arabic.ownerDashboardTitle), findsNothing);
    });

    testWidgets('shows the owner, business name, counts and listings from the server', (tester) async {
      await start(tester, listings: [
        ownerListingJson(id: 1, title: 'رحلة مسودة'),
        ownerListingJson(id: 2, title: 'رحلة قيد المراجعة', status: 'pending_review'),
        ownerListingJson(id: 3, title: 'رحلة معتمدة', status: 'approved', bookingType: 'full_charter', price: '900.00'),
      ]);

      await openDashboard(tester);

      expect(find.text(arabic.welcomeGreeting('Sara')), findsOneWidget);
      expect(find.text('Red Sea Boats'), findsOneWidget);
      expect(find.text(arabic.operatorNotVerified), findsOneWidget);
      final counts = find.byType(ListingCounts);
      expect(find.descendant(of: counts, matching: find.text('3')), findsOneWidget);
      expect(find.descendant(of: counts, matching: find.text('1')), findsNWidgets(3));
      expect(find.descendant(of: counts, matching: find.text('0')), findsNWidgets(2));
      expect(find.byType(OwnerListingCard), findsNWidgets(3));
      expect(find.text('رحلة معتمدة'), findsOneWidget);
      expect(find.text(arabic.priceWithUnit(arabic.priceSar('900'), arabic.pricePerTrip)), findsOneWidget);
      expect(find.descendant(of: find.byType(OwnerListingCard), matching: find.byType(ListingStatusBadge)),
          findsNWidgets(3));
    });

    testWidgets('shows a loading indicator, then an empty state that offers to create a listing', (tester) async {
      final backend = await start(tester);
      backend.responseGate = Completer<void>();

      await tester.tap(find.byTooltip(arabic.ownerDashboardTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(arabic.loadingListings), findsOneWidget);

      backend.responseGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(arabic.noListingsYet), findsOneWidget);

      await tap(tester, find.text(arabic.createFirstListing));
      expect(find.text(arabic.createListingTitle), findsOneWidget);
    });

    testWidgets('a failed load shows an error without any listings and can be retried', (tester) async {
      final backend = await start(tester, listings: [ownerListingJson()]);
      backend.listingsStatus = 503;

      await openDashboard(tester);
      expect(find.text(arabic.listingsLoadFailed), findsOneWidget);
      expect(find.byType(OwnerListingCard), findsNothing);

      backend.listingsStatus = null;
      await tap(tester, find.text(arabic.retry));
      expect(find.byType(OwnerListingCard), findsOneWidget);
    });

    testWidgets('a token the server rejects signs the owner out with a notice', (tester) async {
      final backend = await start(tester);
      backend.listingsStatus = 401;

      await openDashboard(tester);

      expect(find.text(arabic.ownerOnlyTitle), findsOneWidget);
      expect(find.text(arabic.sessionExpiredNotice), findsOneWidget);
      expect(find.text(arabic.newListing), findsNothing);
      await tap(tester, find.text(arabic.backToTrips));
      expect(find.text(arabic.signIn), findsOneWidget);
    });

    testWidgets('signing in as a boat owner continues to the dashboard', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner'));
      final auth = FakeAuthService(accounts: {'sara@example.com': 'Harbour2026'});
      await pumpApp(tester, size: const Size(800, 3000), apiClient: backend.client, authService: auth);

      await tap(tester, find.text(arabic.signIn));
      await tester.enterText(field(arabic.emailLabel), 'sara@example.com');
      await tester.enterText(field(arabic.passwordLabel), 'Harbour2026');
      await tap(tester, find.widgetWithText(FilledButton, arabic.signIn));

      expect(find.text(arabic.ownerDashboardTitle), findsOneWidget);
      expect(find.text(arabic.noListingsYet), findsOneWidget);
    });

    testWidgets('signing in as a customer stays on the account page', (tester) async {
      final backend = FakeBackend(profile: profileJson());
      final auth = FakeAuthService(accounts: {'sara@example.com': 'Harbour2026'});
      await pumpApp(tester, size: const Size(800, 3000), apiClient: backend.client, authService: auth);

      await tap(tester, find.text(arabic.signIn));
      await tester.enterText(field(arabic.emailLabel), 'sara@example.com');
      await tester.enterText(field(arabic.passwordLabel), 'Harbour2026');
      await tap(tester, find.widgetWithText(FilledButton, arabic.signIn));

      expect(find.text(arabic.ownerDashboardTitle), findsNothing);
      expect(find.text(arabic.customerAreaHint), findsOneWidget);
      expect(backend.listingRequests, isEmpty);
    });
  });

  group('creating a listing', () {
    testWidgets('an empty form shows Arabic errors and sends nothing', (tester) async {
      final backend = await start(tester);
      await openDashboard(tester);
      await openNewListingForm(tester);

      await save(tester);

      expect(find.text(arabic.errorRequired), findsNWidgets(7));
      expect(find.text(arabic.formHasErrors), findsOneWidget);
      expect(backend.listingBodies, isEmpty);
    });

    testWidgets('validation messages follow the selected language', (tester) async {
      await start(tester);
      await openDashboard(tester);
      await tap(tester, find.byType(LanguageButton));
      await tap(tester, find.text(english.newListing));

      await tap(tester, find.text(english.saveDraft));

      expect(find.text(english.errorRequired), findsNWidgets(7));
      expect(find.text(arabic.errorRequired), findsNothing);
      expect(Directionality.of(tester.element(find.text(english.createListingTitle))), TextDirection.ltr);
    });

    testWidgets('invalid values are explained and nothing is sent', (tester) async {
      final backend = await start(tester);
      await openDashboard(tester);
      await openNewListingForm(tester);
      await fillValidListing(tester, price: '0');
      await tester.enterText(field(arabic.listingTitleLabel), '12345');
      await tester.enterText(field(arabic.descriptionLabel), 'قصير');
      await tester.enterText(field(arabic.capacityFieldLabel), '2.5');

      await save(tester);

      expect(find.text(arabic.errorTextNeedsLetters), findsOneWidget);
      expect(find.text(arabic.errorMinLength(20)), findsOneWidget);
      expect(find.text(arabic.errorPriceInvalid), findsOneWidget);
      expect(find.text(arabic.errorCapacityInvalid), findsOneWidget);
      expect(backend.listingBodies, isEmpty);
    });

    testWidgets('a return time before departure is refused', (tester) async {
      final backend = await start(tester);
      await openDashboard(tester);
      await openNewListingForm(tester);
      await fillValidListing(tester);
      await tap(tester, find.textContaining('${arabic.returnTimeLabel}:'));
      await tap(tester, find.byIcon(Icons.keyboard_outlined));
      final hourField = find.descendant(of: find.byType(TimePickerDialog), matching: find.byType(TextField)).first;
      await tester.enterText(hourField, '7');
      await tap(tester, find.text(MaterialLocalizations.of(tester.element(find.byType(TimePickerDialog))).okButtonLabel));

      await save(tester);

      expect(find.text(arabic.errorEndBeforeStart), findsOneWidget);
      expect(backend.listingBodies, isEmpty);
    });

    testWidgets('a valid listing is saved as a private draft and appears on the dashboard', (tester) async {
      final backend = await start(tester);
      await openDashboard(tester);
      await openNewListingForm(tester);
      await fillValidListing(tester, price: '١٥٠٫٥');
      await tap(tester, find.text(arabic.bookingFullCharter));
      await tap(tester, find.bySemanticsLabel(arabic.coverPhotoNumber(3)));

      await save(tester);

      expect(backend.listingBodies.single, {
        'title': 'رحلة صيد صباحية',
        'title_en': null,
        'description': 'رحلة صيد ممتعة مع طاقم ذي خبرة ومعدات كاملة.',
        'description_en': null,
        'boat_details': null,
        'trip_type': 'fishing',
        'booking_type': 'full_charter',
        'price_sar': '150.5',
        'capacity': 8,
        'marina_id': 5,
        'start_time': '08:00',
        'end_time': '10:00',
        'cover_image': 'fishing_trawler_open_sea.jpg',
      });
      expect(find.text(arabic.ownerDashboardTitle), findsOneWidget);
      expect(find.text(arabic.listingSaved), findsOneWidget);
      expect(find.text('رحلة صيد صباحية'), findsOneWidget);
      expect(find.text(arabic.statusDraft), findsOneWidget);
    });

    testWidgets('repeated taps while saving create only one listing', (tester) async {
      final backend = await start(tester);
      await openDashboard(tester);
      await openNewListingForm(tester);
      await fillValidListing(tester);
      backend.responseGate = Completer<void>();

      final saveButton = find.text(arabic.saveDraft);
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pump();
      await tester.tap(find.byType(FilledButton).last, warnIfMissed: false);
      await tester.pump();
      backend.responseGate!.complete();
      await tester.pumpAndSettle();

      expect(backend.listingBodies, hasLength(1));
      expect(backend.ownerListings, hasLength(1));
    });

    testWidgets('a server refusal keeps the form and the typed values', (tester) async {
      final backend = await start(tester);
      await openDashboard(tester);
      await openNewListingForm(tester);
      await fillValidListing(tester);
      backend.changeStatus = 422;

      await save(tester);

      expect(find.text(arabic.listingRejectedByServer), findsOneWidget);
      expect(find.text(arabic.createListingTitle), findsOneWidget);
      expect(tester.widget<TextFormField>(field(arabic.capacityFieldLabel)).controller!.text, '8');
    });
  });

  group('managing a listing', () {
    testWidgets('a draft can be submitted for review after confirming', (tester) async {
      final backend = await start(tester, listings: [ownerListingJson()]);
      await openDashboard(tester);
      await openListing(tester, 'رحلة غروب عائلية');

      expect(find.text(arabic.statusDraftHint), findsOneWidget);
      for (final label in [arabic.actionSubmit, arabic.actionEdit, arabic.actionArchive, arabic.actionDelete]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text(arabic.actionWithdraw), findsNothing);

      await tap(tester, find.text(arabic.actionSubmit));
      await tap(tester, inDialog(arabic.cancel));
      expect(backend.listingRequests.where((request) => request.endsWith('/submit')), isEmpty);

      await tap(tester, find.text(arabic.actionSubmit));
      await tap(tester, inDialog(arabic.actionSubmit));

      expect(backend.listingRequests.last, 'POST /owner/listings/1/submit');
      expect(find.text(arabic.statusPendingReviewHint), findsOneWidget);
      expect(find.text(arabic.listingSubmitted), findsOneWidget);
      expect(find.text(arabic.actionWithdraw), findsOneWidget);
      expect(find.text(arabic.actionEdit), findsNothing);

      await tap(tester, find.text(arabic.actionWithdraw));
      expect(find.text(arabic.statusDraftHint), findsOneWidget);
    });

    testWidgets('deleting a draft asks first and returns to the updated dashboard', (tester) async {
      final backend = await start(tester, listings: [ownerListingJson()]);
      await openDashboard(tester);
      await openListing(tester, 'رحلة غروب عائلية');

      await tap(tester, find.text(arabic.actionDelete));
      expect(find.text(arabic.confirmDeleteBody), findsOneWidget);
      await tap(tester, inDialog(arabic.actionDelete));

      expect(backend.ownerListings, isEmpty);
      expect(find.text(arabic.listingDeleted), findsOneWidget);
      expect(find.text(arabic.noListingsYet), findsOneWidget);
    });

    testWidgets('editing starts from the current values and saves the changes', (tester) async {
      final backend = await start(tester, listings: [ownerListingJson(status: 'rejected')]);
      await openDashboard(tester);
      await openListing(tester, 'رحلة غروب عائلية');
      expect(find.text(arabic.statusRejectedHint), findsOneWidget);

      await tap(tester, find.text(arabic.actionEdit));
      expect(find.text(arabic.editListingTitle), findsOneWidget);
      expect(tester.widget<TextFormField>(field(arabic.priceFieldLabel)).controller!.text, '175.50');
      expect(tester.widget<TextFormField>(field(arabic.capacityFieldLabel)).controller!.text, '10');
      await tester.enterText(field(arabic.listingTitleLabel), 'رحلة غروب محدثة');
      await tap(tester, find.text(arabic.saveChanges));

      expect(backend.listingRequests.last, 'PUT /owner/listings/1');
      expect(backend.listingBodies.single['title'], 'رحلة غروب محدثة');
      expect(backend.listingBodies.single['start_time'], '17:00');
      expect(backend.listingBodies.single['marina_id'], 1);
      expect(find.text(arabic.statusDraftHint), findsOneWidget);
      expect(find.text('رحلة غروب محدثة'), findsWidgets);
    });

    testWidgets('the marina is chosen from the registered marinas only', (tester) async {
      await start(tester);
      await openDashboard(tester);
      await openNewListingForm(tester);
      await tap(tester, find.byType(DropdownButtonFormField<int>));

      for (final marina in fakeMarinas) {
        expect(find.text(marina['name']! as String), findsWidgets);
      }
      expect(find.text(arabic.marinaHelper), findsOneWidget);
      expect(field(arabic.marinaLabel), findsNothing);
    });

    testWidgets('a listing typed before the registry must choose a registered marina', (tester) async {
      final backend = await start(tester, listings: [ownerListingJson(status: 'rejected', marinaId: null)]);
      await openDashboard(tester);
      await openListing(tester, 'رحلة غروب عائلية');
      await tap(tester, find.text(arabic.actionEdit));

      await tap(tester, find.text(arabic.saveChanges));
      expect(find.text(arabic.errorRequired), findsOneWidget);
      expect(backend.listingBodies, isEmpty);

      await chooseMarina(tester, 'مرسى البحر الأحمر، أبحر الشمالية، جدة');
      await tap(tester, find.text(arabic.saveChanges));
      expect(backend.listingBodies.single['marina_id'], 1);
    });

    testWidgets('marinas that fail to load can be retried and nothing is sent meanwhile', (tester) async {
      final backend = await start(tester);
      backend.marinasStatus = 503;
      await openDashboard(tester);
      await openNewListingForm(tester);
      expect(find.text(arabic.marinasLoadFailed), findsOneWidget);
      await fillValidListing(tester, chooseMarinaFromList: false);

      await save(tester);
      expect(find.text(arabic.formHasErrors), findsOneWidget);
      expect(backend.listingBodies, isEmpty);

      backend.marinasStatus = null;
      await tap(tester, find.text(arabic.retry));
      await chooseMarina(tester, 'نادي جدة لليخوت، أبحر، جدة');
      await save(tester);
      expect(backend.listingBodies.single['marina_id'], 5);
    });

    testWidgets('an approved listing can only be archived, after confirming', (tester) async {
      final backend = await start(tester, listings: [ownerListingJson(status: 'approved')]);
      await openDashboard(tester);
      await openListing(tester, 'رحلة غروب عائلية');

      expect(find.text(arabic.statusApprovedHint), findsOneWidget);
      expect(find.text(arabic.actionEdit), findsNothing);
      expect(find.text(arabic.actionDelete), findsNothing);

      await tap(tester, find.text(arabic.actionArchive));
      await tap(tester, inDialog(arabic.actionArchive));

      expect(backend.ownerListings.single['status'], 'archived');
      expect(find.text(arabic.actionRestore), findsOneWidget);
    });

    testWidgets('showcase listings are read-only', (tester) async {
      await start(tester, listings: [ownerListingJson(status: 'approved', isShowcase: true)]);
      await openDashboard(tester);
      await openListing(tester, 'رحلة غروب عائلية');

      expect(find.text(arabic.showcaseReadOnly), findsOneWidget);
      for (final label in [arabic.actionArchive, arabic.actionEdit, arabic.actionSubmit, arabic.actionDelete]) {
        expect(find.text(label), findsNothing, reason: label);
      }
    });

    testWidgets('an action the server refuses shows why and refreshes the listing', (tester) async {
      final backend = await start(tester, listings: [ownerListingJson()]);
      await openDashboard(tester);
      await openListing(tester, 'رحلة غروب عائلية');
      // An administrator or another device changed the listing in the meantime.
      backend.ownerListings[0] = withListingStatus(backend.ownerListings[0], 'pending_review');

      await tap(tester, find.text(arabic.actionArchive));
      backend.changeStatus = 409;
      await tap(tester, inDialog(arabic.actionArchive));

      expect(find.text(arabic.listingActionConflict), findsOneWidget);
      expect(find.text(arabic.statusPendingReviewHint), findsOneWidget);
    });
  });

  group('layout', () {
    for (final language in ['ar', 'en']) {
      testWidgets('dashboard, details and form fit a narrow phone ($language)', (tester) async {
        await start(tester, size: const Size(320, 2600), listings: [
          ownerListingJson(title: 'رحلة غروب عائلية طويلة جدًا على طول ساحل جدة الشمالي مع العشاء'),
          ownerListingJson(id: 2, status: 'pending_review'),
        ]);
        if (language == 'en') {
          await tap(tester, find.byType(LanguageButton).first);
        }
        final l10n = language == 'en' ? english : arabic;
        await tap(tester, find.byTooltip(l10n.ownerDashboardTitle));
        expect(tester.takeException(), isNull);
        expect(Directionality.of(tester.element(find.byType(ListingCounts))),
            language == 'en' ? TextDirection.ltr : TextDirection.rtl);

        await tap(tester, find.byType(OwnerListingCard).first);
        expect(tester.takeException(), isNull);
        await tap(tester, find.text(l10n.actionEdit));
        expect(tester.takeException(), isNull);
        await tap(tester, find.text(l10n.saveChanges));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('desktop shows all counters in one row and listings in two columns', (tester) async {
      await start(tester, size: const Size(1280, 1600), listings: [
        ownerListingJson(),
        ownerListingJson(id: 2, title: 'رحلة ثانية'),
      ]);
      await openDashboard(tester);

      expect(ListingCounts.columnsFor(1280), 6);
      expect(ListingCounts.columnsFor(360), 2);
      final cards = find.byType(OwnerListingCard);
      expect(tester.getTopLeft(cards.at(0)).dy, tester.getTopLeft(cards.at(1)).dy);
      expect(tester.takeException(), isNull);
    });
  });
}
