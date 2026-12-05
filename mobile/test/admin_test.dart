import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:marinego/screens/account_screen.dart';
import 'package:marinego/screens/admin_dashboard_screen.dart';
import 'package:marinego/screens/admin_listing_screen.dart';
import 'package:marinego/screens/admin_owner_screen.dart';
import 'package:marinego/screens/home_screen.dart';
import 'package:marinego/services/auth_controller.dart';
import 'package:marinego/services/document_files.dart';
import 'package:marinego/widgets/admin_ui.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/listing_status_badge.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

/// An owner with a national ID waiting for review, a renewed captain license waiting beside the approved one,
/// and a boat whose details wait for a decision.
Map<String, dynamic> ownerFixture() => ownerDetailJson(
      boats: [
        boatJson(status: 'pending', reviewStatus: 'pending_review', licenseState: 'pending', registrationState: 'verified'),
      ],
      captains: [captainJson(id: 4, fullName: 'Khalid Captain', isOwner: false)],
      documents: [
        adminDocumentJson(id: 11),
        adminDocumentJson(id: 13, type: 'captain_license', captainId: 4, captainName: 'Khalid Captain', isRenewal: true),
        adminDocumentJson(
          id: 12,
          type: 'captain_license',
          status: 'approved',
          captainId: 4,
          captainName: 'Khalid Captain',
          fileName: 'license-2025.pdf',
        ),
        adminDocumentJson(id: 14, type: 'boat_license', boatId: 3, boatName: 'Blue Pearl'),
        adminDocumentJson(id: 9, type: 'owner_id', status: 'superseded', fileName: 'old-id.pdf'),
      ],
    );

Future<FakeBackend> start(
  WidgetTester tester, {
  String role = 'administrator',
  void Function(FakeBackend backend)? setUp,
  Size size = const Size(800, 6000),
}) async {
  final backend = FakeBackend(profile: profileJson(role: role));
  setUp?.call(backend);
  await pumpApp(tester, size: size, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
  return backend;
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder inDialog(String text) => find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

ButtonStyleButton button(WidgetTester tester, String label) => tester.widget<ButtonStyleButton>(
      find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton)).first,
    );

Future<void> openDashboard(WidgetTester tester) => tap(tester, find.byTooltip(arabic.adminDashboardTitle));

/// The document card with this title.
Finder card(String title) => find.ancestor(of: find.text(title), matching: find.byType(DecoratedBox)).first;

Finder inCard(String title, String text) => find.descendant(of: card(title), matching: find.text(text));

/// Opens the dashboard, then the owner from the only verification request.
Future<FakeBackend> openOwner(WidgetTester tester, {Map<String, dynamic>? owner, Size size = const Size(800, 6000)}) async {
  final backend = await start(
    tester,
    size: size,
    setUp: (backend) => backend
      ..verificationRequests.add(verificationRequestJson())
      ..adminOwners[7] = owner ?? ownerFixture(),
  );
  await openDashboard(tester);
  await tap(tester, find.text(arabic.adminSectionRequests));
  await tap(tester, find.text(arabic.requestOwnerIdentity).last);
  expect(find.byType(AdminOwnerScreen), findsOneWidget);
  return backend;
}

Future<FakeBackend> openListing(WidgetTester tester, {Map<String, dynamic>? listing, Size size = const Size(800, 6000)}) async {
  final details = listing ?? adminListingJson();
  final backend = await start(
    tester,
    size: size,
    setUp: (backend) => backend
      ..moderationListings[details['id'] as int] = details
      ..adminOwners[7] = ownerFixture(),
  );
  await openDashboard(tester);
  await tap(tester, find.text(arabic.adminSectionTrips));
  await tap(tester, find.text(details['title'] as String));
  expect(find.byType(AdminListingScreen), findsOneWidget);
  return backend;
}

Future<void> giveReason(WidgetTester tester, String confirm, String reason) async {
  await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField)), reason);
  await tap(tester, inDialog(confirm));
}

void main() {
  group('navigation', () {
    testWidgets('only administrators get the dashboard button', (tester) async {
      for (final role in ['customer', 'boat_owner']) {
        await start(tester, role: role);
        expect(find.byTooltip(arabic.adminDashboardTitle), findsNothing, reason: role);
      }
      await start(tester);
      expect(find.byTooltip(arabic.adminDashboardTitle), findsOneWidget);
      expect(find.byTooltip(arabic.ownerDashboardTitle), findsNothing);
    });

    testWidgets('an administrator who signs in is taken to the dashboard', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'administrator'));
      await pumpApp(
        tester,
        apiClient: backend.client,
        authService: FakeAuthService(accounts: {'sara@example.com': 'Secret123!'}),
      );
      await tap(tester, find.text(arabic.signIn));
      await tester.enterText(find.widgetWithText(TextFormField, arabic.emailLabel), 'sara@example.com');
      await tester.enterText(find.widgetWithText(TextFormField, arabic.passwordLabel), 'Secret123!');
      await tap(tester, find.widgetWithText(FilledButton, arabic.signIn));

      expect(find.byType(AdminDashboardScreen), findsOneWidget);
      expect(find.text(arabic.adminWelcome('Sara')), findsOneWidget);
    });

    testWidgets('the dashboard links to the account and back to public browsing', (tester) async {
      await start(tester);
      await openDashboard(tester);

      await tap(tester, find.byTooltip(arabic.account));
      expect(find.byType(AccountScreen), findsOneWidget);
      expect(find.text('sara@example.com'), findsOneWidget);

      Navigator.of(tester.element(find.byType(AccountScreen))).pop();
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip(arabic.navBrowseTrips));
      expect(find.byType(AdminDashboardScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('the account screen shows the verification counts and opens the dashboard', (tester) async {
      await start(tester);
      await tap(tester, find.byTooltip(arabic.account));

      expect(find.text(arabic.adminCountPending), findsOneWidget);
      expect(find.text(arabic.metricBoatsAwaiting), findsOneWidget);
      await tap(tester, find.text(arabic.openReviewDashboard));

      expect(find.byType(AdminDashboardScreen), findsOneWidget);
    });

    testWidgets('other roles opening an admin screen see why they cannot use it', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner'));
      final auth = AuthController(authService: FakeAuthService(signedIn: true), apiClient: backend.client);
      await tester.pumpWidget(localizedTestApp(AdminDashboardScreen(auth: auth, onToggleLanguage: () {})));
      await tester.pumpAndSettle();

      expect(find.text(arabic.adminOnlyTitle), findsOneWidget);
      expect(backend.adminRequests, isEmpty);
    });
  });

  group('dashboard', () {
    testWidgets('the overview shows the counts from the server; each opens its section', (tester) async {
      final backend = await start(tester, setUp: (backend) => backend.adminOwners[7] = ownerFixture());
      await openDashboard(tester);

      for (final (label, count) in [
        (arabic.adminCountPending, 4),
        (arabic.metricVerifiedOwners, 2),
        (arabic.metricSuspendedOwners, 1),
        (arabic.metricRegisteredBoats, 5),
        (arabic.metricBoatsAwaiting, 1),
        (arabic.metricPublishedTrips, 6),
        (arabic.metricSuspendedTrips, 2),
        (arabic.adminCustomers, 7),
      ]) {
        expect(find.widgetWithText(MetricCard, label), findsOneWidget, reason: label);
        expect(find.descendant(of: find.widgetWithText(MetricCard, label), matching: find.text('$count')), findsOneWidget);
      }
      // No trace of the old trip-approval queue.
      expect(find.text(arabic.statusDraft), findsNothing);
      expect(backend.adminRequests, ['GET /admin/verification-requests']);

      await tap(tester, find.widgetWithText(MetricCard, arabic.metricRegisteredBoats));
      expect(find.text('Blue Pearl'), findsOneWidget);
      expect(backend.adminRequests.last, 'GET /admin/boats');
    });

    testWidgets('the hero opens the request waiting longest, then refreshes', (tester) async {
      final backend = await start(
        tester,
        setUp: (backend) => backend
          ..verificationRequests.addAll([
            verificationRequestJson(),
            verificationRequestJson(kind: 'boat', documentId: null, documentType: null, boatId: 3, boatName: 'Blue Pearl'),
          ])
          ..adminOwners[7] = ownerFixture(),
      );
      await openDashboard(tester);

      expect(find.text(arabic.nextRequest('${arabic.requestOwnerIdentity} · قوارب البحر الأحمر')), findsOneWidget);
      await tap(tester, find.text(arabic.startReviewing));
      expect(find.byType(AdminOwnerScreen), findsOneWidget);

      Navigator.of(tester.element(find.byType(AdminOwnerScreen))).pop();
      await tester.pumpAndSettle();
      expect(backend.adminRequests.where((request) => request == 'GET /admin/verification-requests'), hasLength(2));
    });

    testWidgets('nothing waiting is said clearly in the hero and the requests section', (tester) async {
      await start(tester);
      await openDashboard(tester);

      expect(find.text(arabic.heroAllClear), findsOneWidget);
      await tap(tester, find.text(arabic.adminSectionRequests));
      expect(find.text(arabic.requestsEmpty), findsOneWidget);
    });

    testWidgets('owners, boats and trips can be filtered by status', (tester) async {
      await start(
        tester,
        setUp: (backend) => backend
          ..adminOwners[7] = ownerFixture()
          ..adminOwners[8] = {...ownerDetailJson(id: 8, status: 'suspended', boats: []), 'business_name': 'مرسى الصيادين'}
          ..moderationListings[1] = adminListingJson()
          ..moderationListings[2] = adminListingJson(id: 2, title: 'رحلة موقوفة', status: 'suspended'),
      );
      await openDashboard(tester);

      await tap(tester, find.text(arabic.adminSectionOwners));
      expect(find.text('مرسى الصيادين'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilterPill, arabic.verificationPending));
      expect(find.text('مرسى الصيادين'), findsNothing);
      expect(find.text('قوارب البحر الأحمر'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilterPill, arabic.verificationExpired));
      expect(find.text(arabic.queueEmpty), findsOneWidget);

      await tap(tester, find.text(arabic.adminSectionTrips));
      expect(find.text('رحلة موقوفة'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilterPill, arabic.statusPublished));
      expect(find.text('رحلة موقوفة'), findsNothing);
      expect(find.byType(ListingStatusBadge), findsOneWidget);
    });

    testWidgets('a list that cannot be loaded offers a retry', (tester) async {
      final backend = await start(tester, setUp: (backend) => backend.adminListStatus = 503);
      await openDashboard(tester);
      await tap(tester, find.text(arabic.adminSectionOwners));

      expect(find.text(arabic.queueLoadFailed), findsOneWidget);
      backend.adminListStatus = null;
      backend.adminOwners[7] = ownerFixture();
      await tap(tester, find.text(arabic.retry).last);
      expect(find.text('قوارب البحر الأحمر'), findsOneWidget);
    });
  });

  group('owner review', () {
    testWidgets('shows identity, boats, captains and the documents worth deciding', (tester) async {
      await openOwner(tester);

      expect(find.text('Omar Owner'), findsOneWidget);
      expect(find.text('+966500000000'), findsOneWidget);
      expect(find.text(arabic.waitingCount(4)), findsOneWidget, reason: 'three documents and the boat details');
      expect(find.text(arabic.boatDetailsWaiting), findsOneWidget);
      expect(find.text('old-id.pdf'), findsNothing, reason: 'superseded versions are history');
      expect(find.text('license-2025.pdf'), findsOneWidget);
      expect(find.text(arabic.documentRenewal), findsOneWidget);
      expect(find.text(arabic.actionRevoke), findsOneWidget, reason: 'only the approved version can be revoked');
      expect(find.text(arabic.historyEmpty), findsOneWidget);
      // Wording never claims an official verification.
      expect(find.text(arabic.reviewDisclaimer), findsOneWidget);
    });

    testWidgets('approving a document is confirmed and sends the version on screen', (tester) async {
      final backend = await openOwner(tester);

      await tap(tester, inCard(arabic.documentOwnerId, arabic.actionApprove));
      expect(find.text(arabic.confirmDocumentApproveTitle), findsOneWidget);
      await tap(tester, inDialog(arabic.actionApprove));

      expect(backend.adminBodies.single, {'decision': 'approved', 'note': null, 'expected_version': 1});
      expect(backend.adminRequests, contains('POST /admin/documents/11/review'));
      expect(find.text(arabic.documentApprovedMessage), findsOneWidget);
      expect(find.text(arabic.adminDocApproved), findsWidgets);
      expect(find.text(arabic.documentOwnerId), findsWidgets, reason: 'named in the history');
    });

    testWidgets('cancelling a confirmation sends nothing', (tester) async {
      final backend = await openOwner(tester);

      await tap(tester, inCard(arabic.documentOwnerId, arabic.actionApprove));
      await tap(tester, inDialog(arabic.cancel));

      expect(backend.adminBodies, isEmpty);
    });

    testWidgets('rejecting a document requires a reason, which is then shown', (tester) async {
      final backend = await openOwner(tester);

      await tap(tester, inCard(arabic.documentOwnerId, arabic.actionReject));
      await tap(tester, inDialog(arabic.actionReject));
      expect(find.text(arabic.rejectionNoteRequired), findsOneWidget);
      await giveReason(tester, arabic.actionReject, '12345');
      expect(find.text(arabic.rejectionNoteRequired), findsOneWidget);
      expect(backend.adminBodies, isEmpty);

      await giveReason(tester, arabic.actionReject, '  الصورة غير واضحة  ');

      expect(backend.adminBodies.single, {'decision': 'rejected', 'note': 'الصورة غير واضحة', 'expected_version': 1});
      expect(find.text(arabic.adminDocRejected), findsOneWidget);
      expect(find.text(arabic.documentReviewNote('الصورة غير واضحة')), findsOneWidget);
    });

    testWidgets('approving a renewal supersedes the version in force', (tester) async {
      final backend = await openOwner(tester);

      final renewal = '${arabic.documentCaptainLicense} · Khalid Captain';
      await tap(tester, find.descendant(of: card(renewal), matching: find.text(arabic.actionApprove)).first);
      await tap(tester, inDialog(arabic.actionApprove));

      final documents = (backend.adminOwners[7]!['documents'] as List).cast<Map<String, dynamic>>();
      expect(documents.firstWhere((doc) => doc['id'] == 12)['validation_status'], 'superseded');
      expect(find.text('license-2025.pdf'), findsNothing);
    });

    testWidgets('an approved document can be revoked with a reason', (tester) async {
      final backend = await openOwner(tester);

      await tap(tester, find.text(arabic.actionRevoke));
      expect(find.text(arabic.revokeDialogHint), findsOneWidget);
      await giveReason(tester, arabic.actionRevoke, 'الرخصة موقوفة من الجهة المصدرة');

      expect(backend.adminBodies.single,
          {'decision': 'revoked', 'note': 'الرخصة موقوفة من الجهة المصدرة', 'expected_version': 1});
      expect(backend.adminRequests, contains('POST /admin/documents/12/review'));
      expect(find.text(arabic.documentRevokedMessage), findsOneWidget);
      // The renewal waiting for review is now the only version shown; the revocation is in the history.
      expect(find.text('license-2025.pdf'), findsNothing);
      expect(find.textContaining(arabic.decisionRevoked), findsOneWidget);
    });

    testWidgets('expired documents and failed checks are flagged and cannot be approved', (tester) async {
      await openOwner(
        tester,
        owner: ownerDetailJson(documents: [
          adminDocumentJson(expiryState: 'expired', expiryDate: '2026-01-31', formatChecks: 'failed'),
        ]),
      );

      final expired = DateFormat.yMMMd('ar').format(DateTime(2026, 1, 31));
      expect(find.text(arabic.expiryExpired(expired)), findsOneWidget);
      expect(find.text(arabic.formatChecksFailed), findsOneWidget);
      expect(find.text(arabic.actionApprove), findsNothing);
      expect(find.text(arabic.actionReject), findsOneWidget);
    });

    testWidgets('boat details are approved or rejected with the version on screen', (tester) async {
      final backend = await openOwner(tester);

      final boat = find.ancestor(of: find.text(arabic.boatDetailsWaiting), matching: find.byType(Column)).at(1);
      await tap(tester, find.descendant(of: boat, matching: find.text(arabic.actionReject)).first);
      expect(find.text(arabic.rejectBoatTitle('Blue Pearl')), findsOneWidget);
      await giveReason(tester, arabic.actionReject, 'رقم التسجيل غير مطابق للاستمارة');

      expect(backend.adminBodies.single,
          {'decision': 'rejected', 'note': 'رقم التسجيل غير مطابق للاستمارة', 'expected_version': 1});
      expect(backend.adminRequests, contains('POST /admin/boats/3/review'));
      expect(find.text(arabic.boatRejectedMessage), findsOneWidget);
      expect(find.text(arabic.boatDetailsWaiting), findsNothing);
      expect(find.text(arabic.historyBoat('Blue Pearl')), findsOneWidget);
    });

    testWidgets('owners and boats are suspended with a reason and restored', (tester) async {
      final backend = await openOwner(tester);

      await tap(tester, find.text(arabic.suspendOwner));
      expect(find.text(arabic.suspendDialogHint), findsOneWidget);
      await giveReason(tester, arabic.actionSuspend, 'شكاوى متكررة من العملاء');
      expect(backend.adminBodies.last, {'reason': 'شكاوى متكررة من العملاء'});
      expect(find.text(arabic.suspensionNote('شكاوى متكررة من العملاء')), findsOneWidget);
      expect(find.text(arabic.verificationSuspended), findsWidgets);

      await tap(tester, find.text(arabic.restoreOwner));
      await tap(tester, inDialog(arabic.actionRestore));
      expect(backend.adminRequests, contains('POST /admin/owners/7/restore'));
      expect(find.text(arabic.restoreOwner), findsNothing);

      await tap(tester, find.text(arabic.suspendBoat));
      await giveReason(tester, arabic.actionSuspend, 'القارب تحت الصيانة');
      expect(backend.adminRequests, contains('POST /admin/boats/3/suspend'));
      expect(find.text(arabic.restoreBoat), findsOneWidget);
    });

    testWidgets('a decision refused because the item changed reloads it and explains why', (tester) async {
      final backend = await openOwner(tester);
      backend.decisionStatus = 409;
      backend.decisionDetail = 'It changed since you opened it; reload it and review it again';
      final loadsBefore = backend.adminRequests.where((request) => request == 'GET /admin/owners/7').length;

      await tap(tester, inCard(arabic.documentOwnerId, arabic.actionApprove));
      await tap(tester, inDialog(arabic.actionApprove));

      expect(find.text(arabic.reviewChanged), findsOneWidget);
      expect(backend.adminRequests.where((request) => request == 'GET /admin/owners/7'), hasLength(loadsBefore + 1));
    });

    testWidgets('image documents can be previewed and every document downloaded', (tester) async {
      final saved = <String>[];
      final originalSave = DocumentFiles.save;
      DocumentFiles.save = (name, bytes, mimeType) async {
        saved.add('$name $mimeType');
        return true;
      };
      addTearDown(() => DocumentFiles.save = originalSave);
      final backend = await openOwner(
        tester,
        owner: ownerDetailJson(documents: [
          adminDocumentJson(contentType: 'image/png', fileName: 'id.png'),
          adminDocumentJson(id: 14, type: 'boat_license', boatId: 3, boatName: 'Blue Pearl'),
        ]),
      );
      backend.adminFiles[11] = Uint8List.fromList(png);
      backend.adminFiles[14] = Uint8List.fromList('%PDF-1.7 %%EOF'.codeUnits);

      await tap(tester, find.text(arabic.documentView));
      expect(find.byType(Image), findsOneWidget);
      await tap(tester, find.text(MaterialLocalizations.of(tester.element(find.byType(Dialog))).closeButtonLabel));
      await tap(tester, find.text(arabic.documentDownload).at(1));

      expect(backend.adminRequests, containsAll(['GET /admin/documents/11/file', 'GET /admin/documents/14/file']));
      expect(saved, ['scan.pdf application/pdf']);
      expect(find.text(arabic.documentSaved), findsOneWidget);
    });

    testWidgets('a decision cannot be sent twice while it is running', (tester) async {
      final backend = await openOwner(tester);
      backend.responseGate = Completer<void>();

      await tap(tester, inCard(arabic.documentOwnerId, arabic.actionApprove));
      await tester.tap(inDialog(arabic.actionApprove));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(button(tester, arabic.suspendOwner).onPressed, isNull);
      await tester.tap(inCard(arabic.documentOwnerId, arabic.actionApprove), warnIfMissed: false);
      backend.responseGate!.complete();
      await tester.pumpAndSettle();
      expect(backend.adminBodies, hasLength(1));
    });
  });

  group('trip moderation', () {
    testWidgets('shows the trip, amenities and whether its owner, boat and captain are verified', (tester) async {
      await openListing(tester);

      expect(find.text(arabic.moderationPanelTitle), findsOneWidget);
      expect(find.text(arabic.amenityDrinks), findsOneWidget);
      expect(find.text(arabic.passengers(10)), findsOneWidget);
      expect(find.text(arabic.verificationVerified), findsNWidgets(3));
      expect(find.text(arabic.suspendListing), findsOneWidget);
      // There is no approval: owners publish directly.
      expect(find.text(arabic.actionApprove), findsNothing);
    });

    testWidgets('suspending requires a reason; restoring publishes the trip again', (tester) async {
      final backend = await openListing(tester);

      await tap(tester, find.text(arabic.suspendListing));
      await tap(tester, inDialog(arabic.actionSuspend));
      expect(find.text(arabic.rejectionNoteRequired), findsOneWidget);
      await giveReason(tester, arabic.actionSuspend, 'وصف مضلل للرحلة');

      expect(backend.adminBodies.single, {'reason': 'وصف مضلل للرحلة'});
      expect(find.text(arabic.listingSuspendedMessage), findsOneWidget);
      expect(find.text(arabic.suspensionNote('وصف مضلل للرحلة')), findsOneWidget);
      expect(find.descendant(of: find.byType(ListingStatusBadge), matching: find.text(arabic.statusSuspended)),
          findsOneWidget);

      await tap(tester, find.text(arabic.restoreListing));
      await tap(tester, inDialog(arabic.actionRestore));
      expect(backend.adminRequests.last, 'POST /admin/listings/1/restore');
      expect(find.text(arabic.suspendListing), findsOneWidget);
      expect(find.textContaining(arabic.decisionRestored), findsOneWidget);
    });

    testWidgets('a suspended trip whose requirements lapsed cannot be restored, and says why', (tester) async {
      await openListing(
        tester,
        listing: adminListingJson(status: 'suspended', blockers: ['captain_not_verified'], moderationNote: 'شكوى'),
      );

      expect(find.text(arabic.blockerCaptainNotVerified), findsOneWidget);
      expect(button(tester, arabic.restoreListing).onPressed, isNull);
    });

    testWidgets('opens the owner behind the trip', (tester) async {
      await openListing(tester);

      await tap(tester, find.text(arabic.openOwner));

      expect(find.byType(AdminOwnerScreen), findsOneWidget);
    });
  });

  group('responsive layout', () {
    const widths = [320.0, 360.0, 390.0, 430.0, 768.0, 1024.0, 1440.0];

    testWidgets('the sidebar opens the account and the trips; the current page is not a button', (tester) async {
      await start(tester, size: const Size(1440, 3000));
      await openDashboard(tester);

      final current = find.ancestor(of: find.text(arabic.adminDashboardTitle), matching: find.byType(InkWell));
      expect(tester.widget<InkWell>(current.first).onTap, isNull);

      await tap(tester, find.text(arabic.account));
      expect(find.byType(AccountScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(AccountScreen))).pop();
      await tester.pumpAndSettle();

      await tap(tester, find.text(arabic.navBrowseTrips));
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(AdminDashboardScreen), findsNothing);
    });

    for (final width in widths) {
      testWidgets('dashboard and owner review at $width px in Arabic and English', (tester) async {
        await openOwner(tester, size: Size(width, 9000));
        expect(tester.takeException(), isNull);
        Navigator.of(tester.element(find.byType(AdminOwnerScreen))).pop();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // The side navigation replaces the app bar actions from 1024 px.
        expect(find.text(arabic.adminConsoleLabel), width >= 1024 ? findsOneWidget : findsNothing);
        expect(find.byTooltip(arabic.navBrowseTrips), width >= 1024 ? findsNothing : findsOneWidget);
        for (final section in [arabic.adminSectionOverview, arabic.adminSectionBoats, arabic.adminSectionTrips]) {
          await tap(tester, find.text(section));
          expect(tester.takeException(), isNull, reason: section);
        }

        await tap(tester, find.byType(LanguageButton));
        expect(tester.takeException(), isNull);
        expect(find.text(english.adminWelcome('Sara')), findsOneWidget);
        await tap(tester, find.text(english.adminSectionRequests));
        await tap(tester, find.text(english.requestOwnerIdentity).last);
        expect(tester.takeException(), isNull);
        expect(Directionality.of(tester.element(find.byType(AdminOwnerScreen))), TextDirection.ltr);
      });

      testWidgets('trip moderation at $width px in Arabic and English', (tester) async {
        await openListing(tester, size: Size(width, 9000));
        expect(tester.takeException(), isNull);

        final facts = tester.getRect(find.text(arabic.tripDetailsTitle));
        final panel = tester.getRect(find.text(arabic.moderationPanelTitle));
        if (width >= 1024) {
          // The trip details and the moderation panel sit side by side; in Arabic the details are on the right.
          expect(facts.left, greaterThan(panel.left));
        } else {
          expect(facts.top, greaterThan(panel.bottom));
        }

        await tap(tester, find.byType(LanguageButton));
        expect(tester.takeException(), isNull);
        expect(find.text(english.moderationTitle), findsOneWidget);
      });
    }

    testWidgets('the reason dialog fits a 320 px screen', (tester) async {
      await openOwner(tester, size: const Size(320, 9000));
      await tap(tester, inCard(arabic.documentOwnerId, arabic.actionReject));
      // A small phone screen with the dialog open.
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextFormField), 'الصورة غير واضحة');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(arabic.rejectionDialogHint), findsOneWidget);
    });
  });
}
