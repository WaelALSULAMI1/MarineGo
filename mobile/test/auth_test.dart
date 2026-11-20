import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/screens/account_screen.dart';
import 'package:marinego/services/auth_controller.dart';
import 'package:marinego/services/auth_service.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/trip_card.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

const email = 'sara@example.com';
const password = 'Harbour2026';

Finder field(String label) => find.widgetWithText(TextFormField, label);

String fieldText(WidgetTester tester, String label) {
  return tester.widget<TextFormField>(field(label)).controller!.text;
}

Future<void> openAccount(WidgetTester tester) async {
  await tester.tap(find.byType(IconButton).first);
  await tester.pumpAndSettle();
}

Future<void> tapFilled(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(FilledButton, label));
  await tester.pumpAndSettle();
}

Future<void> signIn(WidgetTester tester, String emailInput, String passwordInput) async {
  await tester.enterText(field(arabic.emailLabel), emailInput);
  await tester.enterText(field(arabic.passwordLabel), passwordInput);
  await tapFilled(tester, arabic.signIn);
}

Future<void> openRegistration(WidgetTester tester) async {
  await openAccount(tester);
  await tester.tap(find.text(arabic.noAccountPrompt));
  await tester.pumpAndSettle();
}

Future<void> fillRegistration(WidgetTester tester, String emailInput, String passwordInput, String confirmation) async {
  await tester.enterText(field(arabic.emailLabel), emailInput);
  await tester.enterText(field(arabic.passwordLabel), passwordInput);
  await tester.enterText(field(arabic.confirmPasswordLabel), confirmation);
  await tapFilled(tester, arabic.createAccount);
}

void main() {
  group('session', () {
    testWidgets('visitors who are not signed in can still browse trips', (tester) async {
      await pumpApp(tester, apiClient: FakeBackend().client);

      expect(find.byType(TripCard), findsNWidgets(sampleTrips.length));
      expect(find.byIcon(Icons.login), findsOneWidget);

      await openAccount(tester);
      expect(find.text(arabic.signInTitle), findsOneWidget);
    });

    testWidgets('a saved session is restored and shows the profile', (tester) async {
      final backend = FakeBackend(profile: profileJson());
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));

      expect(find.byIcon(Icons.account_circle), findsOneWidget);
      await openAccount(tester);

      expect(find.text(arabic.signInTitle), findsNothing);
      expect(find.text('Sara Test'), findsOneWidget);
      expect(find.text(arabic.roleCustomer), findsOneWidget);
      expect(find.text(arabic.emailNotVerified), findsOneWidget);
      expect(find.text(arabic.customerAreaHint), findsOneWidget);
      expect(find.text(arabic.ownerAreaTitle), findsNothing);
      expect(find.text(arabic.adminAreaTitle), findsNothing);
    });

    testWidgets('signing out clears the profile and returns to sign-in', (tester) async {
      final backend = FakeBackend(profile: profileJson());
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      await openAccount(tester);

      await tester.tap(find.text(arabic.signOut));
      await tester.pumpAndSettle();

      expect(find.text('Sara Test'), findsNothing);
      expect(find.text(arabic.signInTitle), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.login), findsOneWidget);
    });

    testWidgets('a token rejected by the server ends the session with a notice', (tester) async {
      final backend = FakeBackend(profile: profileJson())..profileStatus = 401;
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      await openAccount(tester);

      expect(find.text(arabic.sessionExpiredNotice), findsOneWidget);
      expect(find.text(arabic.signInTitle), findsOneWidget);
      expect(find.text('Sara Test'), findsNothing);
    });

    testWidgets('a profile that cannot be loaded can be retried', (tester) async {
      final backend = FakeBackend(profile: profileJson())..profileStatus = 503;
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      await openAccount(tester);
      expect(find.text(arabic.profileLoadFailed), findsOneWidget);

      backend.profileStatus = null;
      await tester.tap(find.text(arabic.retry));
      await tester.pumpAndSettle();

      expect(find.text('Sara Test'), findsOneWidget);
    });

    test('a profile that arrives after signing out is ignored', () async {
      final backend = FakeBackend(profile: profileJson())..responseGate = Completer<void>();
      final controller = AuthController(authService: FakeAuthService(signedIn: true), apiClient: backend.client);
      await pumpEventQueue();
      expect(controller.status, SessionStatus.loading);

      await controller.signOut();
      backend.responseGate!.complete();
      await pumpEventQueue();

      expect(controller.status, SessionStatus.signedOut);
      expect(controller.profile, isNull);
    });

    testWidgets('without Firebase configuration sign-in is unavailable but browsing works', (tester) async {
      await pumpApp(tester, authConfigured: false);

      expect(find.byType(TripCard), findsNWidgets(sampleTrips.length));
      await openAccount(tester);
      expect(find.text(arabic.authNotConfigured), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
    });
  });

  group('sign in', () {
    late FakeAuthService auth;
    late FakeBackend backend;

    setUp(() {
      auth = FakeAuthService(accounts: {email: password});
      backend = FakeBackend(profile: profileJson());
    });

    Future<void> start(WidgetTester tester) async {
      await pumpApp(tester, apiClient: backend.client, authService: auth);
      await openAccount(tester);
    }

    testWidgets('empty fields show required errors and Firebase is not called', (tester) async {
      await start(tester);

      await tapFilled(tester, arabic.signIn);

      expect(find.text(arabic.errorRequired), findsNWidgets(2));
      expect(auth.signInAttempts, isEmpty);
    });

    for (final input in ['12345', 'abc', 'abc@', '@example.com', '   ']) {
      testWidgets('"$input" is rejected before contacting Firebase', (tester) async {
        await start(tester);

        await signIn(tester, input, password);

        expect(
          find.text(input.trim().isEmpty ? arabic.errorRequired : arabic.errorInvalidEmail),
          findsOneWidget,
        );
        expect(auth.signInAttempts, isEmpty);
      });
    }

    testWidgets('trims and lower-cases the email but sends the password unchanged', (tester) async {
      auth.accounts[email] = ' $password ';
      await start(tester);

      await signIn(tester, '  Sara@Example.COM ', ' $password ');

      expect(auth.signInAttempts.single, (email, ' $password '));
      expect(find.text('Sara Test'), findsOneWidget);
    });

    testWidgets('a short existing password is not checked against the sign-up policy', (tester) async {
      auth.accounts[email] = 'old1';
      await start(tester);

      await signIn(tester, email, 'old1');

      expect(find.text(arabic.errorMinLength(8)), findsNothing);
      expect(find.text('Sara Test'), findsOneWidget);
    });

    testWidgets('wrong password and unknown email show the same message and stay on sign-in', (tester) async {
      await start(tester);

      await signIn(tester, email, 'Wrong2026');
      expect(find.text(arabic.authErrorInvalidCredentials), findsOneWidget);
      expect(fieldText(tester, arabic.emailLabel), email);
      expect(fieldText(tester, arabic.passwordLabel), isEmpty);
      expect(find.text(arabic.errorRequired), findsNothing);

      await signIn(tester, 'nobody@example.com', password);
      expect(find.text(arabic.authErrorInvalidCredentials), findsOneWidget);
      expect(find.text(arabic.signInTitle), findsOneWidget);
      expect(find.text('Sara Test'), findsNothing);
    });

    for (final (failure, message) in [
      (AuthFailure.network, arabic.authErrorNetwork),
      (AuthFailure.tooManyAttempts, arabic.authErrorTooManyAttempts),
      (AuthFailure.accountDisabled, arabic.authErrorAccountDisabled),
    ]) {
      testWidgets('${failure.name} shows a message and keeps the input', (tester) async {
        await start(tester);
        auth.nextFailure = failure;

        await signIn(tester, email, password);

        expect(find.text(message), findsOneWidget);
        expect(fieldText(tester, arabic.emailLabel), email);
        expect(fieldText(tester, arabic.passwordLabel), password);
        expect(find.byType(CircularProgressIndicator), findsNothing);

        await tapFilled(tester, arabic.signIn);
        expect(find.text('Sara Test'), findsOneWidget);
      });
    }

    testWidgets('repeated taps while signing in send one request', (tester) async {
      auth.pending = Completer<void>();
      await start(tester);
      await tester.enterText(field(arabic.emailLabel), email);
      await tester.enterText(field(arabic.passwordLabel), password);

      await tester.tap(find.widgetWithText(FilledButton, arabic.signIn));
      await tester.pump();
      final button = find.byType(FilledButton);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      expect(find.descendant(of: button, matching: find.byType(CircularProgressIndicator)), findsOneWidget);
      await tester.tap(button, warnIfMissed: false);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      auth.pending!.complete();
      await tester.pumpAndSettle();

      expect(auth.signInAttempts, hasLength(1));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Sara Test'), findsOneWidget);
    });

    testWidgets('the password can be shown and hidden', (tester) async {
      await start(tester);
      bool obscured() => tester.widget<EditableText>(
            find.descendant(of: field(arabic.passwordLabel), matching: find.byType(EditableText)),
          ).obscureText;

      expect(obscured(), isTrue);
      await tester.tap(find.byTooltip(arabic.showPassword));
      await tester.pump();
      expect(obscured(), isFalse);
      await tester.tap(find.byTooltip(arabic.hidePassword));
      await tester.pump();
      expect(obscured(), isTrue);
    });
  });

  group('registration', () {
    late FakeAuthService auth;
    late FakeBackend backend;

    setUp(() {
      auth = FakeAuthService();
      backend = FakeBackend();
    });

    Future<void> start(WidgetTester tester) async {
      await pumpApp(tester, apiClient: backend.client, authService: auth);
      await openRegistration(tester);
    }

    testWidgets('weak and mismatched passwords are rejected before contacting Firebase', (tester) async {
      await start(tester);

      await fillRegistration(tester, email, 'abc1', 'abc2');
      expect(find.text(arabic.errorMinLength(8)), findsOneWidget);
      expect(find.text(arabic.errorPasswordMismatch), findsOneWidget);

      await fillRegistration(tester, email, '12345678', '12345678');
      expect(find.text(arabic.errorPasswordNeedsLetterAndNumber), findsOneWidget);

      await fillRegistration(tester, '12345', password, password);
      expect(find.text(arabic.errorInvalidEmail), findsOneWidget);

      expect(auth.registerAttempts, isEmpty);
    });

    testWidgets('an email that is already registered shows a message and keeps the input', (tester) async {
      auth.accounts[email] = password;
      await start(tester);

      await fillRegistration(tester, email, password, password);

      expect(find.text(arabic.authErrorEmailInUse), findsOneWidget);
      expect(fieldText(tester, arabic.emailLabel), email);
      expect(find.text(arabic.profileSetupTitle), findsNothing);
    });

    testWidgets('a network failure keeps the user on the form', (tester) async {
      await start(tester);
      auth.nextFailure = AuthFailure.network;

      await fillRegistration(tester, email, password, password);

      expect(find.text(arabic.authErrorNetwork), findsOneWidget);
      expect(auth.accounts, isEmpty);
    });

    testWidgets('sign-up continues to profile setup, which offers no administrator role', (tester) async {
      await start(tester);

      await fillRegistration(tester, ' Sara@Example.com ', password, password);

      expect(auth.registerAttempts.single, (email, password));
      expect(find.text(arabic.profileSetupTitle), findsOneWidget);
      expect(find.text(arabic.roleCustomer), findsOneWidget);
      expect(find.text(arabic.roleBoatOwner), findsOneWidget);
      expect(find.text(arabic.roleAdministrator), findsNothing);
    });

    testWidgets('a boat owner must give a business name and then sees the owner area', (tester) async {
      await start(tester);
      await fillRegistration(tester, email, password, password);

      await tester.enterText(field(arabic.fullNameLabel), '  Sara Test ');
      await tester.tap(find.text(arabic.roleBoatOwner));
      await tester.pumpAndSettle();
      await tapFilled(tester, arabic.saveProfile);
      expect(find.text(arabic.errorRequired), findsOneWidget);
      expect(backend.createdProfiles, isEmpty);

      await tester.enterText(field(arabic.businessNameLabel), 'Red Sea Boats');
      await tapFilled(tester, arabic.saveProfile);

      expect(backend.createdProfiles.single, {
        'full_name': 'Sara Test',
        'role': 'boat_owner',
        'business_name': 'Red Sea Boats',
      });
      expect(find.text(arabic.ownerAreaTitle), findsOneWidget);
      expect(find.text(arabic.operatorNotVerified), findsOneWidget);
      expect(find.text(arabic.ownerToolsComingSoon), findsOneWidget);
    });

    testWidgets('a customer profile is saved without a business name', (tester) async {
      await start(tester);
      await fillRegistration(tester, email, password, password);

      await tester.enterText(field(arabic.fullNameLabel), 'Sara Test');
      await tapFilled(tester, arabic.saveProfile);

      expect(backend.createdProfiles.single, {'full_name': 'Sara Test', 'role': 'customer'});
      expect(find.text(arabic.customerAreaHint), findsOneWidget);
    });

    testWidgets('validation messages follow the selected language', (tester) async {
      await start(tester);
      await tapFilled(tester, arabic.createAccount);
      expect(find.text(arabic.errorRequired), findsNWidgets(3));
      expect(Directionality.of(tester.element(find.byType(AccountScreen))), TextDirection.rtl);

      await tester.tap(find.byType(LanguageButton));
      await tester.pumpAndSettle();

      expect(find.text(english.errorRequired), findsNWidgets(3));
      expect(find.text(arabic.errorRequired), findsNothing);
      expect(find.text(english.createAccountTitle), findsOneWidget);
      expect(Directionality.of(tester.element(find.byType(AccountScreen))), TextDirection.ltr);

      await tester.enterText(field(english.emailLabel), '12345');
      await tester.pumpAndSettle();
      expect(find.text(english.errorInvalidEmail), findsOneWidget);
    });
  });

  group('roles', () {
    testWidgets('a boat owner sees the owner area but not administration', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner'));
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      await openAccount(tester);

      expect(find.text(arabic.roleBoatOwner), findsOneWidget);
      expect(find.text(arabic.ownerAreaTitle), findsOneWidget);
      expect(find.text(arabic.listingsPendingReview), findsOneWidget);
      expect(find.text(arabic.adminAreaTitle), findsNothing);
    });

    testWidgets('an administrator sees the review counts from the server', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'administrator', emailVerified: true));
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      await openAccount(tester);

      expect(find.text(arabic.adminAreaTitle), findsOneWidget);
      expect(find.text(arabic.adminDocumentsPending), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text(arabic.emailVerified), findsOneWidget);
      expect(find.text(arabic.ownerAreaTitle), findsNothing);
    });

    testWidgets('a section the server refuses shows an error instead of data', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner'));
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      backend.profile = profileJson();
      await openAccount(tester);

      expect(find.text(arabic.sectionLoadFailed), findsOneWidget);
    });
  });
}
