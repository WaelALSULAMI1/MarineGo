import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:marinego/screens/admin_dashboard_screen.dart';
import 'package:marinego/screens/admin_listing_screen.dart';
import 'package:marinego/services/auth_controller.dart';
import 'package:marinego/services/document_files.dart';
import 'package:marinego/widgets/count_tile.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/listing_status_badge.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

Future<FakeBackend> start(
  WidgetTester tester, {
  String role = 'administrator',
  List<Map<String, dynamic>> queue = const [],
  Map<int, Map<String, dynamic>> listings = const {},
  Size size = const Size(800, 5000),
}) async {
  final backend = FakeBackend(profile: profileJson(role: role))
    ..reviewQueue.addAll(queue)
    ..reviewListings.addAll(listings);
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

/// Opens the review dashboard and the only listing in the queue.
Future<FakeBackend> openReview(
  WidgetTester tester, {
  Map<String, dynamic>? listing,
  Size size = const Size(800, 5000),
}) async {
  final details = listing ?? adminListingJson();
  final backend = await start(
    tester,
    queue: [queueItemJson(id: details['id'] as int)],
    listings: {details['id'] as int: details},
    size: size,
  );
  await openDashboard(tester);
  await tap(tester, find.byType(QueueCard));
  return backend;
}

List<Map<String, dynamic>> documentsWith(Map<String, Map<String, dynamic>> changes) => [
      for (final type in allDocumentTypes) changes[type] ?? adminDocumentJson(type: type),
    ];

List<Map<String, dynamic>> allApproved() => [
      for (final type in allDocumentTypes) adminDocumentJson(type: type, status: 'approved'),
    ];

void main() {
  group('navigation', () {
    testWidgets('only administrators get the review dashboard button', (tester) async {
      for (final role in ['customer', 'boat_owner']) {
        await start(tester, role: role);
        expect(find.byTooltip(arabic.adminDashboardTitle), findsNothing, reason: role);
      }
      await start(tester);
      expect(find.byTooltip(arabic.adminDashboardTitle), findsOneWidget);
      expect(find.byTooltip(arabic.ownerDashboardTitle), findsNothing);
    });

    testWidgets('an administrator who signs in is taken to the review dashboard', (tester) async {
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
      expect(find.text(arabic.welcomeGreeting('Sara')), findsOneWidget);
    });

    testWidgets('the account screen opens the review dashboard', (tester) async {
      await start(tester);
      await tap(tester, find.byTooltip(arabic.account));

      await tap(tester, find.text(arabic.openReviewDashboard));

      expect(find.byType(AdminDashboardScreen), findsOneWidget);
    });

    testWidgets('other roles opening an admin screen see why they cannot use it', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner'));
      final auth = AuthController(authService: FakeAuthService(signedIn: true), apiClient: backend.client);
      await tester.pumpWidget(localizedTestApp(AdminDashboardScreen(auth: auth, onToggleLanguage: () {})));
      await tester.pumpAndSettle();

      expect(find.text(arabic.adminOnlyTitle), findsOneWidget);
      expect(backend.reviewRequests, isEmpty);
    });
  });

  group('dashboard', () {
    testWidgets('shows the administrator, the counts and the pending queue from the server', (tester) async {
      final backend = await start(tester, queue: [
        queueItemJson(id: 1, title: 'رحلة بانتظار المراجعة'),
        queueItemJson(id: 2, title: 'رحلة معتمدة', status: 'approved'),
      ]);

      await openDashboard(tester);

      expect(find.text(arabic.welcomeGreeting('Sara')), findsOneWidget);
      expect(find.text(arabic.adminRoleLine('sara@example.com')), findsOneWidget);
      expect(find.text(arabic.reviewDisclaimer), findsOneWidget);
      for (final (label, count) in [
        (arabic.adminCountPending, '4'),
        (arabic.adminCountApproved, '6'),
        (arabic.adminCountRejected, '2'),
        (arabic.adminCountDocuments, '5'),
      ]) {
        expect(find.descendant(of: find.widgetWithText(CountTile, label), matching: find.text(count)), findsOneWidget);
      }
      expect(backend.reviewRequests, ['GET /admin/listings?status=pending_review']);
      expect(find.byType(QueueCard), findsOneWidget);
      expect(find.text('رحلة بانتظار المراجعة'), findsOneWidget);
      expect(find.text('قوارب البحر الأحمر · Omar Owner'), findsOneWidget);
      expect(find.text(arabic.queueDocumentCounts(1, 3, 0, 0)), findsOneWidget);
    });

    testWidgets('filters by listing status and document state', (tester) async {
      final backend = await start(tester, queue: [
        queueItemJson(id: 1),
        queueItemJson(id: 2, status: 'rejected', rejected: 1),
      ]);
      await openDashboard(tester);

      await tap(tester, find.widgetWithText(ChoiceChip, arabic.categoryAll).first);
      expect(find.byType(QueueCard), findsNWidgets(2));
      await tap(tester, find.widgetWithText(ChoiceChip, arabic.filterRejectedDocuments));

      expect(backend.reviewRequests.last, 'GET /admin/listings?documents=rejected');
    });

    testWidgets('shows an empty queue', (tester) async {
      await start(tester);
      await openDashboard(tester);

      expect(find.text(arabic.queueEmpty), findsOneWidget);
      expect(find.text(arabic.queueEmptyHint), findsOneWidget);
    });

    testWidgets('shows a loading state, then an error with retry', (tester) async {
      final backend = await start(tester, queue: [queueItemJson()]);
      backend.queueStatus = 503;
      backend.responseGate = Completer<void>();
      await tester.tap(find.byTooltip(arabic.adminDashboardTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(arabic.loadingQueue), findsOneWidget);
      backend.responseGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(arabic.queueLoadFailed), findsOneWidget);

      backend.queueStatus = null;
      await tap(tester, find.text(arabic.retry));
      expect(find.byType(QueueCard), findsOneWidget);
    });

    testWidgets('an expired session signs the administrator out with a notice', (tester) async {
      final backend = await start(tester);
      backend.queueStatus = 401;

      await openDashboard(tester);

      expect(find.text(arabic.sessionExpiredNotice), findsOneWidget);
      expect(find.byType(QueueCard), findsNothing);
    });
  });

  group('listing review', () {
    testWidgets('shows the trip, operator, documents and their checks', (tester) async {
      await openReview(tester);

      expect(find.byType(AdminListingScreen), findsOneWidget);
      expect(find.text(arabic.operatorTitle), findsOneWidget);
      expect(find.text('Omar Owner'), findsOneWidget);
      expect(find.text('+966500000000'), findsOneWidget);
      expect(find.text(arabic.passengers(10)), findsOneWidget);
      expect(find.text(arabic.boatDetailsTitle), findsOneWidget);
      for (final label in [
        arabic.documentOwnerId,
        arabic.documentCaptainLicense,
        arabic.documentBoatLicense,
        arabic.documentBoatRegistration,
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text(arabic.adminDocPending), findsNWidgets(4));
      expect(find.text(arabic.formatChecksPassed), findsNWidgets(4));
      expect(find.text(arabic.checkTypeMatches), findsNWidgets(4));
      expect(find.text(arabic.blockerDocumentsNotApproved), findsOneWidget);
      expect(button(tester, arabic.approveListing).onPressed, isNull);
      expect(button(tester, arabic.rejectListing).onPressed, isNotNull);
      expect(find.text(arabic.historyEmpty), findsOneWidget);
      // Wording never claims an official verification.
      expect(find.textContaining('حكومي'), findsOneWidget);
      expect(find.text(arabic.reviewDisclaimer), findsOneWidget);
    });

    testWidgets('approving a document is confirmed and sends the version on screen', (tester) async {
      final backend = await openReview(tester);

      await tap(tester, find.text(arabic.actionApprove).first);
      expect(find.text(arabic.confirmDocumentApproveTitle), findsOneWidget);
      await tap(tester, inDialog(arabic.actionApprove));

      expect(backend.reviewBodies.single, {'decision': 'approved', 'note': null, 'expected_version': 1});
      expect(backend.reviewRequests, contains('POST /admin/listings/1/documents/owner_id/review'));
      expect(find.text(arabic.documentApprovedMessage), findsOneWidget);
      expect(find.text(arabic.adminDocApproved), findsOneWidget);
    });

    testWidgets('cancelling a confirmation sends nothing', (tester) async {
      final backend = await openReview(tester);

      await tap(tester, find.text(arabic.actionApprove).first);
      await tap(tester, inDialog(arabic.cancel));

      expect(backend.reviewBodies, isEmpty);
    });

    testWidgets('rejecting a document requires a note, which is then shown', (tester) async {
      final backend = await openReview(tester);

      await tap(tester, find.text(arabic.actionReject).first);
      await tap(tester, inDialog(arabic.actionReject));
      expect(find.text(arabic.rejectionNoteRequired), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '12345');
      await tap(tester, inDialog(arabic.actionReject));
      expect(find.text(arabic.rejectionNoteRequired), findsOneWidget);
      expect(backend.reviewBodies, isEmpty);

      await tester.enterText(find.byType(TextFormField), '  الصورة غير واضحة  ');
      await tap(tester, inDialog(arabic.actionReject));

      expect(backend.reviewBodies.single, {'decision': 'rejected', 'note': 'الصورة غير واضحة', 'expected_version': 1});
      expect(find.text(arabic.adminDocRejected), findsOneWidget);
      expect(find.text(arabic.documentReviewNote('الصورة غير واضحة')), findsOneWidget);
    });

    testWidgets('the listing can be approved once every document is approved', (tester) async {
      final backend = await openReview(tester, listing: adminListingJson(documents: allApproved()));

      expect(button(tester, arabic.approveListing).onPressed, isNotNull);
      await tap(tester, find.text(arabic.approveListing));
      await tap(tester, inDialog(arabic.approveListing));

      expect(backend.reviewBodies.single, {'expected_version': 3});
      expect(backend.reviewRequests, contains('POST /admin/listings/1/approve'));
      expect(find.text(arabic.listingApprovedMessage), findsOneWidget);
      expect(find.descendant(of: find.byType(ListingStatusBadge), matching: find.text(arabic.statusApproved)),
          findsOneWidget);
      expect(find.text(arabic.reviewNotAvailable), findsOneWidget);
      expect(find.text(arabic.approveListing), findsNothing);
    });

    testWidgets('rejecting the listing requires a reason, shown as the latest decision', (tester) async {
      final backend = await openReview(tester);

      await tap(tester, find.text(arabic.rejectListing));
      await tap(tester, inDialog(arabic.actionReject));
      expect(find.text(arabic.rejectionNoteRequired), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'السعر غير واقعي لهذه الرحلة');
      await tap(tester, inDialog(arabic.actionReject));

      expect(backend.reviewBodies.single, {'reason': 'السعر غير واقعي لهذه الرحلة', 'expected_version': 3});
      expect(find.text(arabic.listingRejectedMessage), findsOneWidget);
      expect(find.text(arabic.lastReviewTitle), findsOneWidget);
      expect(find.text('السعر غير واقعي لهذه الرحلة'), findsOneWidget);
    });

    testWidgets('a decision refused because the item changed reloads it and explains why', (tester) async {
      final backend = await openReview(tester);
      backend.decisionStatus = 409;
      backend.decisionDetail = 'The document changed since you opened it; reload it and review it again';
      final loadsBefore = backend.reviewRequests.where((request) => request == 'GET /admin/listings/1').length;

      await tap(tester, find.text(arabic.actionApprove).first);
      await tap(tester, inDialog(arabic.actionApprove));

      expect(find.text(arabic.reviewChanged), findsOneWidget);
      expect(backend.reviewRequests.where((request) => request == 'GET /admin/listings/1').length, loadsBefore + 1);
    });

    testWidgets('expired and missing documents are flagged and cannot be approved', (tester) async {
      await openReview(
        tester,
        listing: adminListingJson(
          documents: documentsWith({
            'captain_license': adminDocumentJson(
              type: 'captain_license',
              expiryState: 'expired',
              expiryDate: '2026-01-31',
              formatChecks: 'failed',
            ),
            'boat_license': adminDocumentJson(type: 'boat_license', status: null),
            'boat_registration': adminDocumentJson(
              type: 'boat_registration',
              expiryState: 'not_provided',
              expiryDate: null,
              formatChecks: 'warning',
            ),
          }),
        ),
      );

      final expired = DateFormat.yMMMd('ar').format(DateTime(2026, 1, 31));
      expect(find.text(arabic.expiryExpired(expired)), findsOneWidget);
      expect(find.text(arabic.formatChecksFailed), findsNWidgets(2));
      expect(find.text(arabic.checkFileMissing), findsOneWidget);
      expect(find.text(arabic.documentNotUploaded), findsOneWidget);
      expect(find.text(arabic.expiryNotProvided), findsOneWidget);
      expect(find.text(arabic.formatChecksWarning), findsOneWidget);
      // Approve is offered only for the two documents that pass the checks.
      expect(find.text(arabic.actionApprove), findsNWidgets(2));
      expect(find.text(arabic.blockerDocumentsMissing), findsOneWidget);
      expect(find.text(arabic.blockerDocumentsFailedChecks), findsOneWidget);
    });

    testWidgets('image documents can be previewed and every document downloaded', (tester) async {
      final saved = <String>[];
      final originalSave = DocumentFiles.save;
      DocumentFiles.save = (name, bytes, mimeType) async {
        saved.add('$name $mimeType');
        return true;
      };
      addTearDown(() => DocumentFiles.save = originalSave);
      final backend = await openReview(
        tester,
        listing: adminListingJson(
          documents: documentsWith({
            'owner_id': adminDocumentJson(contentType: 'image/png', fileName: 'id.png'),
          }),
        ),
      );
      backend.reviewFiles['1/owner_id'] = Uint8List.fromList(png);
      backend.reviewFiles['1/captain_license'] = Uint8List.fromList('%PDF-1.7 %%EOF'.codeUnits);

      expect(find.text(arabic.documentView), findsOneWidget);
      await tap(tester, find.text(arabic.documentView));
      expect(find.byType(Image), findsOneWidget);
      await tap(tester, find.text(MaterialLocalizations.of(tester.element(find.byType(Dialog))).closeButtonLabel));
      await tap(tester, find.text(arabic.documentDownload).at(1));

      expect(backend.reviewRequests, contains('GET /admin/listings/1/documents/owner_id/file'));
      expect(saved, ['scan.pdf application/pdf']);
      expect(find.text(arabic.documentSaved), findsOneWidget);
    });

    testWidgets('a decision cannot be sent twice while it is running', (tester) async {
      final backend = await openReview(tester, listing: adminListingJson(documents: allApproved()));
      backend.responseGate = Completer<void>();

      await tap(tester, find.text(arabic.approveListing));
      await tester.tap(inDialog(arabic.approveListing));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(button(tester, arabic.approveListing).onPressed, isNull);
      expect(button(tester, arabic.rejectListing).onPressed, isNull);
      await tester.tap(find.text(arabic.approveListing), warnIfMissed: false);
      backend.responseGate!.complete();
      await tester.pumpAndSettle();
      expect(backend.reviewBodies, hasLength(1));
    });

    testWidgets('works at 320 px wide in Arabic and English', (tester) async {
      await openReview(tester, size: const Size(320, 9000));
      expect(tester.takeException(), isNull);

      await tap(tester, find.byType(LanguageButton));

      expect(tester.takeException(), isNull);
      expect(find.text(english.adminDocPending), findsNWidgets(4));
      expect(find.text(english.approveListing), findsOneWidget);
      expect(Directionality.of(tester.element(find.byType(AdminListingScreen))), TextDirection.ltr);
    });

    testWidgets('the dashboard works at 320 px wide', (tester) async {
      await start(tester, queue: [queueItemJson()], size: const Size(320, 4000));
      await openDashboard(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(QueueCard), findsOneWidget);
      expect(Directionality.of(tester.element(find.byType(QueueCard))), TextDirection.rtl);
    });
  });

  group('owner feedback', () {
    Future<FakeBackend> openOwnerListing(WidgetTester tester, Map<String, dynamic> listing) async {
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner'))..ownerListings.add(listing);
      backend.listingDocuments[1] = {
        'boat_license': {
          ...documentJson(type: 'boat_license', status: 'rejected'),
          'review_note': 'صورة الرخصة غير واضحة',
        },
      };
      await pumpApp(tester, size: const Size(800, 4000), apiClient: backend.client,
          authService: FakeAuthService(signedIn: true));
      await tap(tester, find.byTooltip(arabic.ownerDashboardTitle));
      await tap(tester, find.text(listing['title'] as String));
      return backend;
    }

    Map<String, dynamic> reviewed(String status) => {
          ...ownerListingJson(status: status, missingDocuments: ['boat_license']),
          'review_decision': 'rejected',
          'review_note': 'يرجى رفع رخصة قارب واضحة',
          'reviewed_at': '2026-11-24T10:00:00Z',
        };

    testWidgets('a rejected listing shows the reason and the document note', (tester) async {
      await openOwnerListing(tester, reviewed('rejected'));

      expect(find.text(arabic.rejectionReasonTitle), findsOneWidget);
      expect(find.text('يرجى رفع رخصة قارب واضحة'), findsOneWidget);
      expect(find.text(arabic.documentReviewNote('صورة الرخصة غير واضحة')), findsOneWidget);
      expect(find.text(arabic.actionEdit), findsOneWidget);
    });

    testWidgets('after editing, the reason is shown as earlier feedback; once resubmitted it is hidden',
        (tester) async {
      await openOwnerListing(tester, reviewed('draft'));
      final date = DateFormat.yMMMd('ar').format(DateTime.parse('2026-11-24T10:00:00Z').toLocal());
      expect(find.text(arabic.previousReviewFeedback(date)), findsOneWidget);
      expect(find.text('يرجى رفع رخصة قارب واضحة'), findsOneWidget);
    });

    testWidgets('a listing waiting for a new review does not show the old reason', (tester) async {
      await openOwnerListing(tester, reviewed('pending_review'));

      expect(find.text(arabic.rejectionReasonTitle), findsNothing);
      expect(find.text('يرجى رفع رخصة قارب واضحة'), findsNothing);
    });
  });
}
