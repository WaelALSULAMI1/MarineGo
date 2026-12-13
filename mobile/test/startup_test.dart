import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:marinego/main.dart';
import 'package:marinego/screens/home_screen.dart';
import 'package:marinego/screens/splash_screen.dart';
import 'package:marinego/services/auth_service.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  Future<void> start(WidgetTester tester, FakeBackend backend, Future<AuthService?> Function() setUpAuth) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // runApp draws at once, at the time of the last frame: without this one, that is the previous test's.
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(startApp(apiClient: backend.client, setUpAuth: () async => await setUpAuth()));
    await tester.pump();
  }

  testWidgets('the splash stays until Firebase and the saved session are ready, then home greets the user',
      (tester) async {
    final firebase = Completer<AuthService?>();
    final backend = FakeBackend(profile: profileJson())..responseGate = Completer<void>();
    await start(tester, backend, () => firebase.future);
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byIcon(Icons.sailing), findsOneWidget);

    firebase.complete(FakeAuthService(signedIn: true));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SplashScreen), findsOneWidget); // the profile is still loading

    backend.responseGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text(arabic.welcomeGreeting('Sara')), findsOneWidget);
    expect(DateFormat.yMMMd('ar').format(DateTime(2026, 12, 14)), contains('2026')); // one set of digits
  });

  testWidgets('a visitor continues to the trips as signed out, without an added delay', (tester) async {
    await start(tester, FakeBackend(), () async => FakeAuthService());
    await tester.pump();
    await tester.pump();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text(arabic.signIn), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('a Firebase that never answers does not keep the splash forever', (tester) async {
    await start(tester, FakeBackend(), () => Completer<AuthService?>().future);
    await tester.pump(const Duration(seconds: 14));
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a session that is slow to load finishes inside the app', (tester) async {
    final restoring = Completer<void>();
    final backend = FakeBackend(profile: profileJson());
    await start(tester, backend, () async => FakeAuthService(signedIn: true)..restoring = restoring);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text(arabic.signIn), findsNothing); // not shown as signed out meanwhile

    restoring.complete();
    await tester.pumpAndSettle();
    expect(find.text(arabic.welcomeGreeting('Sara')), findsOneWidget);
  });

  for (final size in [const Size(320, 480), const Size(1440, 900)]) {
    testWidgets('the splash fits $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const SplashScreen());

      expect(tester.takeException(), isNull);
      expect(tester.getCenter(find.byIcon(Icons.sailing)).dx, size.width / 2);
    });
  }
}
