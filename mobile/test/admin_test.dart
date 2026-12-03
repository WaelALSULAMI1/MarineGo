import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:marinego/models/admin_review.dart';
import 'package:marinego/screens/account_screen.dart';
import 'package:marinego/screens/admin_dashboard_screen.dart';
import 'package:marinego/screens/admin_listing_screen.dart';
import 'package:marinego/screens/home_screen.dart';
import 'package:marinego/services/auth_controller.dart';
import 'package:marinego/services/document_files.dart';
import 'package:marinego/widgets/admin_ui.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/listing_status_badge.dart';
import 'package:marinego/widgets/status_donut.dart';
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
      expect(find.text(arabic.adminWelcome('Sara')), findsOneWidget);
    });

    testWidgets('the dashboard links to the account and back to public browsing', (tester) async {
      await start(tester);
      await openDashboard(tester);

      await tap(tester, find.byTooltip(arabic.account));
      expect(find.byType(AccountScreen), findsOneWidget);
      // The account page is where the administrator's email is shown.
      expect(find.text('sara@example.com'), findsOneWidget);

      Navigator.of(tester.element(find.byType(AccountScreen))).pop();
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip(arabic.navBrowseTrips));
      expect(find.byType(AdminDashboardScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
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
    testWidgets('shows the administrator, the chart, the counts and the pending queue', (tester) async {
      final semantics = tester.ensureSemantics();
      final backend = await start(tester, queue: [
        queueItemJson(id: 1, title: 'رحلة بانتظار المراجعة'),
        queueItemJson(id: 2, title: 'رحلة معتمدة', status: 'approved'),
      ]);

      await openDashboard(tester);

      expect(find.text(arabic.adminWelcome('Sara')), findsOneWidget);
      expect(find.text(arabic.adminSubtitleDefault), findsOneWidget);
      // The email stays on the account page; the technical note stays on the review page.
      expect(find.textContaining('sara@example.com'), findsNothing);
      expect(find.text(arabic.reviewDisclaimer), findsNothing);
      // The pending count is shown once in the welcome panel, with the request "Start review" opens.
      expect(find.bySemanticsLabel(RegExp(RegExp.escape('${arabic.adminCountPending}: 4'))), findsOneWidget);
      expect(find.text(arabic.nextRequest('رحلة بانتظار المراجعة')), findsOneWidget);
      expect(find.text(arabic.startReviewing), findsOneWidget);
      // The chart uses the summary counts, which exclude showcase trips.
      expect(find.bySemanticsLabel(arabic.chartSemantics(4, 6, 2, 12)), findsOneWidget);
      for (final (label, value, percent) in [
        (arabic.statusPendingReview, 4, 33),
        (arabic.statusApproved, 6, 50),
        (arabic.statusRejected, 2, 17),
      ]) {
        expect(find.bySemanticsLabel('$label: $value, ${arabic.chartPercent(percent)}'), findsOneWidget);
      }
      for (final (label, count) in [
        (arabic.adminCountDocuments, 5),
        (arabic.adminBoatOwners, 3),
        (arabic.adminCustomers, 7),
      ]) {
        expect(tester.widget<MetricCard>(find.widgetWithText(MetricCard, label)).count, count, reason: label);
      }
      expect(backend.reviewRequests, ['GET /admin/listings?status=pending_review']);
      expect(find.byType(QueueCard), findsOneWidget);
      expect(find.text(arabic.queueResultCount(1)), findsOneWidget);
      expect(find.text('رحلة بانتظار المراجعة'), findsOneWidget);
      expect(find.text('قوارب البحر الأحمر'), findsOneWidget);
      expect(find.text('Omar Owner'), findsOneWidget);
      expect(find.text('مرسى البحر الأحمر، أبحر الشمالية، جدة'), findsOneWidget);
      expect(find.text(arabic.queueDocsApproved(1, 4)), findsOneWidget);
      expect(find.text(arabic.queueDocsPending(3)), findsOneWidget);
      expect(find.text(arabic.reviewRequest), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('each queue card has a visible action that opens the review', (tester) async {
      await start(tester, queue: [queueItemJson()], listings: {1: adminListingJson()});
      await openDashboard(tester);

      await tap(tester, find.widgetWithText(FilledButton, arabic.reviewRequest));

      expect(find.byType(AdminListingScreen), findsOneWidget);
    });

    testWidgets('decided requests offer to view the details instead', (tester) async {
      await start(tester, queue: [queueItemJson(status: 'approved', approved: 4, pending: 0)]);
      await openDashboard(tester);
      await tap(tester, find.widgetWithText(ChoiceChip, arabic.categoryAll).first);

      expect(find.text(arabic.reviewRequest), findsNothing);
      expect(find.text(arabic.viewRequest), findsOneWidget);
      expect(find.text(arabic.queueDocsApproved(4, 4)), findsOneWidget);
    });
  });

  group('start review', () {
    final mixedQueue = [
      queueItemJson(id: 1, title: 'رحلة حديثة', submittedAt: '2026-11-25T08:00:00Z'),
      queueItemJson(id: 2, title: 'رحلة معتمدة', status: 'approved'),
      queueItemJson(id: 3, title: 'أقدم رحلة', submittedAt: '2026-11-20T08:00:00Z'),
      queueItemJson(id: 4, title: 'رحلة متوسطة', submittedAt: '2026-11-22T08:00:00Z'),
    ];

    test('picks the request waiting longest', () {
      final items = [for (final json in mixedQueue) QueueItem.fromJson(json)];
      expect(oldestPending(items)!.id, 3);
      expect(oldestPending([items[1]]), isNull);
    });

    testWidgets('opens the oldest waiting request, then refreshes the dashboard', (tester) async {
      final backend = await start(
        tester,
        queue: mixedQueue,
        listings: {for (final id in [1, 3, 4]) id: adminListingJson(id: id)},
      );
      await openDashboard(tester);
      expect(find.text(arabic.nextRequest('أقدم رحلة')), findsOneWidget);

      await tap(tester, find.text(arabic.startReviewing));

      expect(find.byType(AdminListingScreen), findsOneWidget);
      expect(tester.widget<AdminListingScreen>(find.byType(AdminListingScreen)).listingId, 3);
      expect(backend.reviewRequests.last, 'GET /admin/listings/3');

      final before = backend.reviewRequests.length;
      Navigator.of(tester.element(find.byType(AdminListingScreen))).pop();
      await tester.pumpAndSettle();
      expect(backend.reviewRequests.skip(before), contains('GET /admin/listings?status=pending_review'));
    });

    testWidgets('ignores the queue filters and still opens the oldest waiting request', (tester) async {
      await start(tester, queue: mixedQueue, listings: {3: adminListingJson(id: 3)});
      await openDashboard(tester);
      await tap(tester, find.widgetWithText(ChoiceChip, arabic.statusApproved));
      expect(find.byType(QueueCard), findsOneWidget);

      await tap(tester, find.text(arabic.startReviewing));

      expect(tester.widget<AdminListingScreen>(find.byType(AdminListingScreen)).listingId, 3);
    });

    testWidgets('is replaced by a clear message when nothing is waiting', (tester) async {
      await start(tester, queue: [queueItemJson(id: 2, status: 'approved')]);
      await openDashboard(tester);

      expect(find.text(arabic.startReviewing), findsNothing);
      expect(find.text(arabic.heroAllClear), findsOneWidget);
    });

    testWidgets('shows loading, then a retry when the waiting requests cannot be loaded', (tester) async {
      final backend = await start(tester, queue: mixedQueue);
      backend.queueStatus = 503;
      backend.responseGate = Completer<void>();
      await tester.tap(find.byTooltip(arabic.adminDashboardTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final loadingButton = find.ancestor(
        of: find.text(arabic.loadingQueue),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      expect(loadingButton, findsOneWidget);
      expect(tester.widget<FilledButton>(loadingButton).onPressed, isNull);

      backend.responseGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(arabic.pendingLoadFailed), findsOneWidget);

      backend.queueStatus = null;
      await tap(tester, find.widgetWithText(OutlinedButton, arabic.retry).first);
      expect(find.text(arabic.startReviewing), findsOneWidget);
    });

    testWidgets('a request that was withdrawn meanwhile shows why it cannot be opened', (tester) async {
      // Listed as waiting, but gone by the time it is opened.
      final backend = await start(tester, queue: [queueItemJson(id: 9)]);
      await openDashboard(tester);

      await tap(tester, find.text(arabic.startReviewing));

      expect(find.byType(AdminListingScreen), findsOneWidget);
      expect(find.text(arabic.reviewLoadFailed), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Retry loads it again, for example after a temporary failure.
      backend.reviewListings[9] = adminListingJson(id: 9);
      await tap(tester, find.text(arabic.retry));
      expect(find.text(arabic.reviewLoadFailed), findsNothing);
      expect(find.text(arabic.decisionTitle), findsOneWidget);
    });
  });

  group('status chart', () {
    // Legend entries are buttons labelled "status: count, share".
    Finder legend(String label) => find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}: '));

    testWidgets('selecting a status filters the queue; selecting it again shows every status', (tester) async {
      final semantics = tester.ensureSemantics();
      final backend = await start(tester, queue: [queueItemJson()]);
      await openDashboard(tester);

      await tap(tester, legend(arabic.statusRejected));
      expect(backend.reviewRequests.last, 'GET /admin/listings?status=rejected');
      // The status filter below shows the same selection.
      expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, arabic.statusRejected)).selected, isTrue);

      await tap(tester, legend(arabic.statusRejected));
      expect(backend.reviewRequests.last, 'GET /admin/listings');
      expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, arabic.categoryAll).first).selected, isTrue);
      semantics.dispose();
    });

    testWidgets('the show-all control clears the status selection', (tester) async {
      final backend = await start(tester, queue: [queueItemJson()]);
      await openDashboard(tester);

      // Waiting requests are shown at first, so the chart offers to show all.
      await tap(tester, find.text(arabic.chartShowAll));

      expect(backend.reviewRequests.last, 'GET /admin/listings');
      expect(find.text(arabic.chartShowAll), findsNothing);
    });

    testWidgets('tapping a slice of the donut filters by that status', (tester) async {
      final backend = await start(tester, queue: [queueItemJson()]);
      await openDashboard(tester);
      final donut = find.byWidgetPredicate((widget) => widget is StatusDonut);
      final rect = tester.getRect(donut);
      // 4 waiting, 6 approved, 2 rejected: the approved slice covers 120°–300° clockwise from 12 o'clock.
      final radius = (rect.width - rect.width * 0.13) / 2;
      final angle = 210 * math.pi / 180;
      await tester.tapAt(rect.center + Offset(math.sin(angle), -math.cos(angle)) * radius);
      await tester.pumpAndSettle();

      expect(backend.reviewRequests.last, 'GET /admin/listings?status=approved');

      // The hole in the middle is not a slice.
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      expect(backend.reviewRequests.last, 'GET /admin/listings?status=approved');
    });

    testWidgets('handles a platform with no submitted listings yet', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'administrator'))
        ..adminSummary = {
          'users_by_role': {'customer': 0, 'boat_owner': 0, 'administrator': 1},
          'listings_pending_review': 0,
          'listings_approved': 0,
          'listings_rejected': 0,
          'documents_pending_review': 0,
        };
      await pumpApp(tester, size: const Size(390, 5000), apiClient: backend.client,
          authService: FakeAuthService(signedIn: true));
      await openDashboard(tester);

      expect(tester.takeException(), isNull);
      expect(find.text(arabic.chartEmpty), findsOneWidget);
      expect(find.text(arabic.chartPercent(0)), findsNWidgets(3));
      expect(find.text(arabic.heroAllClear), findsOneWidget);
    });

    testWidgets('shows a retry when the overview cannot be loaded', (tester) async {
      final backend = await start(tester, queue: [queueItemJson()]);
      backend.summaryStatus = 503;
      await openDashboard(tester);

      expect(find.text(arabic.summaryLoadFailed), findsOneWidget);
      expect(find.byType(QueueCard), findsOneWidget);
      backend.summaryStatus = null;
      await tap(tester, find.widgetWithText(TextButton, arabic.retry));

      expect(find.text(arabic.summaryLoadFailed), findsNothing);
      expect(find.text(arabic.chartTitle), findsOneWidget);
    });
  });

  group('filters', () {
    final queue = [
      queueItemJson(id: 1, title: 'انتظار مكتمل الرفع'),
      queueItemJson(id: 2, title: 'انتظار مع رفض', approved: 2, pending: 1, rejected: 1),
      queueItemJson(id: 3, title: 'انتظار ناقص', approved: 1, pending: 2, missing: 1),
      queueItemJson(id: 4, title: 'معتمد', status: 'approved', approved: 4, pending: 0),
      queueItemJson(id: 5, title: 'مرفوض', status: 'rejected', approved: 3, pending: 0, rejected: 1),
    ];

    Future<void> chip(WidgetTester tester, String label, {int index = 0}) =>
        tap(tester, find.widgetWithText(ChoiceChip, label).at(index));

    List<String> shownTitles(WidgetTester tester) => [
          for (final card in tester.widgetList<QueueCard>(find.byType(QueueCard))) card.item.title,
        ];

    testWidgets('status and document filters combine and update the queue immediately', (tester) async {
      final backend = await start(tester, queue: queue);
      await openDashboard(tester);
      expect(shownTitles(tester), ['انتظار مكتمل الرفع', 'انتظار مع رفض', 'انتظار ناقص']);

      await chip(tester, arabic.filterIncomplete);
      expect(backend.reviewRequests.last, 'GET /admin/listings?status=pending_review&documents=incomplete');
      expect(shownTitles(tester), ['انتظار ناقص']);

      await chip(tester, arabic.categoryAll);
      await chip(tester, arabic.filterRejectedDocuments);
      expect(backend.reviewRequests.last, 'GET /admin/listings?documents=rejected');
      expect(shownTitles(tester), unorderedEquals(['انتظار مع رفض', 'مرفوض']));

      await chip(tester, arabic.statusRejected);
      expect(shownTitles(tester), ['مرفوض']);

      await chip(tester, arabic.filterAllApproved);
      await chip(tester, arabic.statusApproved);
      expect(shownTitles(tester), ['معتمد']);
    });

    testWidgets('the clear button resets both groups and only shows while filtering', (tester) async {
      final backend = await start(tester, queue: queue);
      await openDashboard(tester);
      await chip(tester, arabic.filterIncomplete);

      await tap(tester, find.widgetWithText(TextButton, arabic.clearFilters));

      expect(backend.reviewRequests.last, 'GET /admin/listings');
      expect(find.byType(QueueCard), findsNWidgets(5));
      expect(find.widgetWithText(TextButton, arabic.clearFilters), findsNothing);
    });

    testWidgets('the documents count selects and clears its filter', (tester) async {
      final backend = await start(tester, queue: queue);
      await openDashboard(tester);
      final card = find.widgetWithText(MetricCard, arabic.adminCountDocuments);

      await tap(tester, card);
      expect(backend.reviewRequests.last, 'GET /admin/listings?status=pending_review&documents=awaiting_review');
      expect(tester.widget<MetricCard>(card).selected, isTrue);

      await tap(tester, card);
      expect(backend.reviewRequests.last, 'GET /admin/listings?status=pending_review');
      expect(tester.widget<MetricCard>(card).selected, isFalse);
      // Account counts are information only, not buttons.
      expect(tester.widget<MetricCard>(find.widgetWithText(MetricCard, arabic.adminCustomers)).onTap, isNull);
    });

    testWidgets('an empty pending queue says everything is reviewed', (tester) async {
      await start(tester);
      await openDashboard(tester);

      expect(find.text(arabic.queueAllCaughtUp), findsOneWidget);
      expect(find.text(arabic.queueAllCaughtUpHint), findsOneWidget);
    });

    testWidgets('an empty filtered queue offers to clear the filters', (tester) async {
      final backend = await start(tester);
      await openDashboard(tester);
      await chip(tester, arabic.filterRejectedDocuments);

      expect(find.text(arabic.queueEmpty), findsOneWidget);
      await tap(tester, find.widgetWithText(OutlinedButton, arabic.clearFilters));

      expect(backend.reviewRequests.last, 'GET /admin/listings');
    });

    testWidgets('shows a loading state, then an error with retry', (tester) async {
      final backend = await start(tester, queue: [queueItemJson()]);
      backend.queueStatus = 503;
      backend.responseGate = Completer<void>();
      await tester.tap(find.byTooltip(arabic.adminDashboardTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(arabic.loadingQueue), findsWidgets);
      backend.responseGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(arabic.queueLoadFailed), findsOneWidget);

      backend.queueStatus = null;
      await tap(tester, find.text(arabic.retry).last);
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

  group('responsive layout', () {
    const widths = [320.0, 360.0, 390.0, 430.0, 768.0, 1024.0, 1440.0];

    testWidgets('a single request uses the full width on desktop instead of half of it', (tester) async {
      await start(tester, queue: [queueItemJson()], size: const Size(1440, 3000));
      await openDashboard(tester);

      final card = tester.getRect(find.byType(QueueCard));
      final filters = tester.getRect(find.ancestor(of: find.text(arabic.filtersTitle), matching: find.byType(AdminSurface)));
      expect(card.width, moreOrLessEquals(filters.width, epsilon: 1));
      expect(tester.widget<QueueCard>(find.byType(QueueCard)).horizontal, isTrue);
      // The chart sits beside the counts.
      final chart = tester.getRect(find.byWidgetPredicate((widget) => widget is StatusDonut));
      final documents = tester.getRect(find.widgetWithText(MetricCard, arabic.adminCountDocuments));
      expect(documents.top, lessThan(chart.bottom));
    });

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
      testWidgets('dashboard at $width px in Arabic and English', (tester) async {
        await start(
          tester,
          queue: [queueItemJson(id: 1), queueItemJson(id: 2, title: 'رحلة صيد', missing: 1, pending: 2)],
          size: Size(width, 6000),
        );
        await openDashboard(tester);
        expect(tester.takeException(), isNull);

        // The side navigation replaces the app bar actions from 1024 px.
        expect(find.text(arabic.adminConsoleLabel), width >= 1024 ? findsOneWidget : findsNothing);
        expect(find.byTooltip(arabic.navBrowseTrips), width >= 1024 ? findsNothing : findsOneWidget);

        // Content is centred, never pushed to one side, and cards use the width they are given.
        final card = tester.getRect(find.byType(QueueCard).first);
        final page = tester.getRect(find.byType(ListView).first);
        expect((card.center.dx - page.center.dx).abs(), lessThan(page.width / 2), reason: 'card inside the page');
        expect(card.width, greaterThan(page.width * (width >= 1024 ? 0.35 : 0.8)));
        final cards = find.byType(QueueCard);
        final sameRow = tester.getTopLeft(cards.at(0)).dy == tester.getTopLeft(cards.at(1)).dy;
        // At 1024 px the side navigation leaves too little room, so two per row starts on larger screens.
        expect(sameRow, width >= 1440, reason: 'two cards per row only on wide screens');

        await tap(tester, find.byType(LanguageButton));
        expect(tester.takeException(), isNull);
        expect(find.text(english.adminWelcome('Sara')), findsOneWidget);
        expect(Directionality.of(tester.element(find.byType(QueueCard).first)), TextDirection.ltr);
      });

      testWidgets('review at $width px in Arabic and English', (tester) async {
        await openReview(tester, size: Size(width, 9000));
        expect(tester.takeException(), isNull);

        final documents = tester.getRect(find.text(arabic.requiredDocumentsTitle));
        final decision = tester.getRect(find.text(arabic.decisionTitle));
        if (width >= 1024) {
          // Documents and the decision panel sit side by side; in Arabic the documents are on the right.
          expect(decision.top, lessThan(documents.bottom + 200));
          expect(documents.left, greaterThan(decision.left));
        } else {
          expect(decision.top, greaterThan(documents.bottom));
        }

        await tap(tester, find.byType(LanguageButton));
        expect(tester.takeException(), isNull);
        expect(find.text(english.reviewRequest), findsWidgets);
      });
    }

    testWidgets('the rejection dialog fits a 320 px screen', (tester) async {
      await openReview(tester, size: const Size(320, 9000));
      await tap(tester, find.text(arabic.rejectListing));
      // A small phone screen with the dialog open.
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextFormField), 'قارب غير مطابق');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(arabic.rejectionDialogHint), findsOneWidget);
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
