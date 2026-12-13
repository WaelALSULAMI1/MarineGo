// Issue #13: in-app notifications, and sharing and opening public trip links.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marinego/screens/booking_details_screen.dart';
import 'package:marinego/screens/notifications_screen.dart';
import 'package:marinego/screens/trip_details_screen.dart';
import 'package:marinego/services/api_client.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/trip_card.dart';
import 'package:material_ui/material_ui.dart';

import 'passenger_test.dart' show tap;
import 'test_helpers.dart';

const ownerReason = 'عطل في المحرك - Engine fault';

Map<String, dynamic> notificationJson(int id, String type,
        {int? bookingId = 900, bool read = false, String? reason, bool? refunded}) =>
    {
      'id': id,
      'type': type,
      'message': reason ?? 'Booking #$bookingId for Sunset trip on 2035-11-20 was cancelled.',
      'booking_id': bookingId,
      'sent_at': '2035-11-20T09:00:00Z',
      'read': read,
      'reason': reason,
      'refunded': refunded,
    };

/// The fake backend plus `/me/notifications` as the server answers it, recording every notification request.
class Inbox {
  Inbox(this.notifications);

  final List<Map<String, dynamic>> notifications;
  final requests = <String>[];
  bool fails = false;
  bool actionsFail = false;  // only marking as read fails

  Map<String, dynamic> get json => {
        'unread_count': notifications.where((item) => item['read'] != true).length,
        'notifications': notifications,
      };

  ApiClient client(FakeBackend backend, {String publicAppUrl = ''}) => ApiClient(
        baseUrl: testBaseUrl,
        publicAppUrl: publicAppUrl,
        httpClient: MockClient((request) async {
          final path = request.url.path;
          if (!path.startsWith('/me/notifications')) {
            return backend.handle(request);
          }
          requests.add('${request.method} $path');
          if (fails || (actionsFail && request.method == 'POST')) {
            return jsonResponse({'detail': 'error'}, 503);
          }
          for (final item in notifications) {
            if (path == '/me/notifications/read-all' || path == '/me/notifications/${item['id']}/read') {
              item['read'] = true;
            }
          }
          return jsonResponse(json);
        }),
      );
}

Future<Inbox> start(
  WidgetTester tester,
  List<Map<String, dynamic>> notifications, {
  String role = 'customer',
  bool inEnglish = false,
}) async {
  final backend = FakeBackend(profile: profileJson(role: role), trips: [bookableTripJson()])
    ..bookings.add(bookingJson());
  final inbox = Inbox(notifications);
  await pumpApp(tester, size: const Size(800, 3000), apiClient: inbox.client(backend),
      authService: FakeAuthService(signedIn: true));
  if (inEnglish) {
    await tap(tester, find.byType(LanguageButton));
  }
  return inbox;
}

Finder get bellBadge => find.descendant(of: find.byType(NotificationBell), matching: find.byType(Badge));

Finder badgeWith(String count) => find.descendant(of: bellBadge, matching: find.text(count));

Finder unreadIcons(String label) => find.byWidgetPredicate((widget) => widget is Icon && widget.semanticLabel == label);

void main() {
  group('notifications', () {
    for (final (l10n, inEnglish) in [(arabic, false), (english, true)]) {
      testWidgets('the bell counts unread notifications and the list shows them (${l10n.localeName})', (tester) async {
        await start(tester, [
          notificationJson(2, 'booking_confirmation'),
          notificationJson(1, 'booking_cancelled', read: true, reason: ownerReason, refunded: true),
          notificationJson(3, 'booking_cancelled', bookingId: 901, read: true, reason: 'Bad weather', refunded: false),
        ], inEnglish: inEnglish);
        expect(badgeWith('1'), findsOneWidget);

        await tap(tester, find.byTooltip(l10n.notificationsTitle));

        expect(find.byType(NotificationsScreen), findsOneWidget);
        expect(find.text(l10n.notificationBookingConfirmed(900)), findsOneWidget);
        expect(find.text(l10n.notificationBookingCancelled(900)), findsOneWidget);
        // The owner's reason exactly as written, in the app's own wording, and no English text from the server.
        expect(find.textContaining(l10n.notificationOwnerReason(ownerReason)), findsOneWidget);
        expect(find.textContaining(l10n.paymentRefundedHint), findsOneWidget);
        expect(find.textContaining(l10n.notificationOwnerReason('Bad weather')), findsOneWidget);
        expect(find.textContaining(l10n.paymentCancelledHint), findsOneWidget);
        expect(find.textContaining('was cancelled.'), findsNothing);
        expect(unreadIcons(l10n.unreadLabel), findsOneWidget);
        final title = tester.widget<Text>(find.text(l10n.notificationBookingConfirmed(900)));
        expect(title.style?.fontWeight, FontWeight.w700);
        expect(Directionality.of(tester.element(find.byType(NotificationsScreen))),
            inEnglish ? TextDirection.ltr : TextDirection.rtl);
      });
    }

    testWidgets("opening a customer's booking notification marks it read and opens the booking", (tester) async {
      final inbox = await start(tester, [notificationJson(5, 'booking_confirmation')]);
      await tap(tester, find.byTooltip(arabic.notificationsTitle));

      await tap(tester, find.text(arabic.notificationBookingConfirmed(900)));

      expect(inbox.requests, contains('POST /me/notifications/5/read'));
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.byType(BackButton));
      expect(badgeWith('1'), findsNothing);
    });

    testWidgets("an owner's booking notification is only marked read", (tester) async {
      final inbox = await start(tester, [notificationJson(7, 'new_booking')], role: 'boat_owner');
      await tap(tester, find.byTooltip(arabic.notificationsTitle));

      await tap(tester, find.text(arabic.notificationNewBooking(900)));

      expect(inbox.requests.last, 'POST /me/notifications/7/read');
      expect(find.byType(NotificationsScreen), findsOneWidget);
    });

    testWidgets('mark all as read', (tester) async {
      final inbox = await start(tester, [notificationJson(1, 'new_booking'), notificationJson(2, 'rating_request')]);
      expect(badgeWith('2'), findsOneWidget);
      await tap(tester, find.byTooltip(arabic.notificationsTitle));

      await tap(tester, find.text(arabic.markAllRead));

      expect(inbox.requests.last, 'POST /me/notifications/read-all');
      expect(find.text(arabic.markAllRead), findsNothing);
      expect(unreadIcons(arabic.unreadLabel), findsNothing);
    });

    testWidgets('a failed mark as read keeps the list, does not open the booking and can be retried', (tester) async {
      final inbox = await start(tester, [notificationJson(5, 'booking_confirmation')], inEnglish: true);
      await tap(tester, find.byTooltip(english.notificationsTitle));
      inbox.actionsFail = true;

      await tap(tester, find.text(english.notificationBookingConfirmed(900)));

      expect(find.text(english.notificationActionFailed), findsOneWidget);
      expect(find.byType(BookingDetailsScreen), findsNothing);
      expect(unreadIcons(english.unreadLabel), findsOneWidget);
      await tap(tester, find.byType(BackButton));
      expect(badgeWith('1'), findsOneWidget);

      inbox.actionsFail = false;
      await tap(tester, find.byTooltip(english.notificationsTitle));
      await tap(tester, find.text(english.notificationBookingConfirmed(900)));
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
      expect(inbox.requests.where((request) => request == 'POST /me/notifications/5/read'), hasLength(2));
    });

    testWidgets('a failed mark all as read keeps the unread count and can be retried', (tester) async {
      final inbox = await start(tester, [notificationJson(1, 'new_booking'), notificationJson(2, 'rating_request')]);
      await tap(tester, find.byTooltip(arabic.notificationsTitle));
      inbox.actionsFail = true;

      await tap(tester, find.text(arabic.markAllRead));

      expect(find.text(arabic.notificationActionFailed), findsOneWidget);
      expect(find.byType(NotificationsScreen), findsOneWidget);
      expect(unreadIcons(arabic.unreadLabel), findsNWidgets(2));
      inbox.actionsFail = false;
      await tap(tester, find.text(arabic.markAllRead));
      expect(unreadIcons(arabic.unreadLabel), findsNothing);
      await tap(tester, find.byType(BackButton));
      expect(badgeWith('2'), findsNothing);
    });

    testWidgets('no notifications, and a failed load that can be retried', (tester) async {
      final inbox = await start(tester, []);
      expect(bellBadge, findsOneWidget);
      expect(badgeWith('0'), findsNothing);
      inbox.fails = true;
      await tap(tester, find.byTooltip(arabic.notificationsTitle));
      expect(find.text(arabic.notificationsLoadFailed), findsOneWidget);

      inbox.fails = false;
      await tap(tester, find.text(arabic.retry));
      expect(find.text(arabic.notificationsEmpty), findsOneWidget);
    });

    testWidgets('guests have no bell', (tester) async {
      await pumpApp(tester, authService: FakeAuthService());
      expect(find.byType(NotificationBell), findsNothing);
    });
  });

  group('shared trip links', () {
    test('only /trips/<id> routes are trip links', () {
      expect(sharedTripId('/trips/10'), 10);
      for (final route in ['/', '/trips', '/trips/', '/trips/abc', '/trips/10/x', '/trips/-1', '/bookings/10']) {
        expect(sharedTripId(route), isNull, reason: route);
      }
    });

    testWidgets('sharing copies a public link with only the trip ID', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      final backend = FakeBackend(profile: profileJson(), trips: [bookableTripJson()]);
      await pumpApp(tester, size: const Size(800, 3000), authService: FakeAuthService(signedIn: true),
          apiClient: Inbox([]).client(backend, publicAppUrl: 'https://marinego.example'));
      await tap(tester, find.byType(TripCard));

      await tap(tester, find.byTooltip(arabic.shareTrip));

      expect(copied, 'https://marinego.example/#/trips/10');
      expect(find.text(arabic.tripLinkCopied), findsOneWidget);
    });

    testWidgets('without a public address there is no share action', (tester) async {
      await pumpApp(tester, size: const Size(800, 3000), apiClient: FakeBackend(trips: [bookableTripJson()]).client);
      await tap(tester, find.byType(TripCard));
      expect(find.byTooltip(arabic.shareTrip), findsNothing);
    });

    for (final (tripId, opens) in [(10, true), (404, false)]) {
      testWidgets('opening a link to trip $tripId', (tester) async {
        tester.binding.platformDispatcher.defaultRouteNameTestValue = '/trips/$tripId';
        addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
        await pumpApp(tester, size: const Size(800, 3000), apiClient: FakeBackend(trips: [bookableTripJson()]).client);

        expect(find.byType(TripDetailsScreen), opens ? findsOneWidget : findsNothing);
        expect(find.text(arabic.sharedTripUnavailable), opens ? findsNothing : findsOneWidget);
        await tap(tester, find.byType(BackButton));
        expect(find.byType(TripCard), findsOneWidget);  // back leads to the trip list
      });
    }

    testWidgets('a link that could not be loaded is not called unavailable, and can be retried', (tester) async {
      tester.binding.platformDispatcher.defaultRouteNameTestValue = '/trips/10';
      addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
      var failing = true;
      final trips = [bookableTripJson()];
      await pumpApp(tester, size: const Size(800, 3000),
          apiClient: ApiClient(
            baseUrl: testBaseUrl,
            httpClient: MockClient((request) async => failing && request.url.path == '/trips/10'
                ? throw http.ClientException('Connection refused')
                : tripRoutes(request, trips: trips)),
          ));
      expect(find.text(arabic.sharedTripUnavailable), findsNothing);
      expect(find.text(arabic.tripLoadFailed), findsOneWidget);

      failing = false;
      await tap(tester, find.text(arabic.retry));
      expect(find.byType(TripDetailsScreen), findsOneWidget);
    });
  });
}
