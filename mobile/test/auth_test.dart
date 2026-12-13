import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/models/user_profile.dart';
import 'package:marinego/screens/account_screen.dart';
import 'package:marinego/screens/auth_forms.dart';
import 'package:marinego/screens/home_screen.dart';
import 'package:marinego/services/auth_controller.dart';
import 'package:marinego/services/auth_service.dart';
import 'package:marinego/services/demo_accounts.dart';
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

TextDirection directionOf(WidgetTester tester, Type screen) {
  return Directionality.of(tester.element(find.byType(screen)));
}

/// Guests have a labelled "Sign in" button in the top bar; signed-in users have the account icon.
Future<void> openAccount(WidgetTester tester) async {
  final signInButton = find.text(arabic.signIn);
  await tester.tap(signInButton.evaluate().isEmpty ? find.byTooltip(arabic.account) : signInButton);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

/// Works for TextButton.icon and FilledButton.tonalIcon too, which are private subclasses.
ButtonStyleButton buttonWithText(WidgetTester tester, String label) {
  return tester.widget<ButtonStyleButton>(
    find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton)),
  );
}

Future<void> sendLifecycleState(WidgetTester tester, AppLifecycleState state) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/lifecycle',
    const StringCodec().encodeMessage(state.toString()),
    (_) {},
  );
}

Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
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

Future<void> chooseBoatOwner(WidgetTester tester) async {
  await tester.tap(find.text(arabic.roleBoatOwner));
  await tester.pumpAndSettle();
}

Future<void> fillRegistration(
  WidgetTester tester, {
  String fullName = 'Sara Test',
  String emailInput = email,
  String passwordInput = password,
  String? confirmation,
  bool boatOwner = false,
  String? businessName,
}) async {
  await tester.enterText(field(arabic.fullNameLabel), fullName);
  await tester.enterText(field(arabic.emailLabel), emailInput);
  await tester.enterText(field(arabic.passwordLabel), passwordInput);
  await tester.enterText(field(arabic.confirmPasswordLabel), confirmation ?? passwordInput);
  if (boatOwner) {
    await chooseBoatOwner(tester);
    if (businessName != null) {
      await tester.enterText(field(arabic.businessNameLabel), businessName);
    }
  }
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
      expect(find.text(arabic.myBookings), findsOneWidget);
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
      await goBack(tester);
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

    testWidgets('an account without a profile is asked to complete it, with no details prefilled', (tester) async {
      final backend = FakeBackend();
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      await openAccount(tester);

      expect(find.text(arabic.profileSetupTitle), findsOneWidget);
      expect(find.text(arabic.profileSetupHint), findsOneWidget);
      expect(find.text(arabic.profileSaveFailedNotice), findsNothing);
      expect(fieldText(tester, arabic.fullNameLabel), isEmpty);
      expect(find.text(arabic.roleAdministrator), findsNothing);

      await tester.enterText(field(arabic.fullNameLabel), 'Sara Test');
      await tapFilled(tester, arabic.saveProfile);

      expect(backend.createdProfiles.single, {'full_name': 'Sara Test', 'role': 'customer'});
      expect(find.text(arabic.myBookings), findsOneWidget);
    });

    testWidgets('while Firebase restores the session the user is never shown as signed out', (tester) async {
      final auth = FakeAuthService(signedIn: true)..restoring = Completer<void>();
      final backend = FakeBackend(profile: profileJson());
      await pumpApp(tester, apiClient: backend.client, authService: auth);

      expect(find.text(arabic.signIn), findsNothing);
      expect(find.byIcon(Icons.account_circle), findsOneWidget);
      await tester.tap(find.byTooltip(arabic.account));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(arabic.loadingAccount), findsOneWidget);
      expect(find.text(arabic.signInTitle), findsNothing);

      auth.restoring!.complete();
      await tester.pumpAndSettle();

      expect(find.text('Sara Test'), findsOneWidget);
      await goBack(tester);
      expect(find.text(arabic.welcomeGreeting('Sara')), findsOneWidget);
    });

    testWidgets('a disabled or deleted account cannot restore its session', (tester) async {
      final backend = FakeBackend(profile: profileJson());
      await pumpApp(
        tester,
        apiClient: backend.client,
        authService: FakeAuthService(signedIn: true)..idTokenFailure = AuthFailure.accountDisabled,
      );

      expect(find.textContaining('👋'), findsNothing);
      await openAccount(tester);
      expect(find.text(arabic.signInTitle), findsOneWidget);
      expect(find.text(arabic.sessionExpiredNotice), findsOneWidget);
    });

    testWidgets('a server that cannot be reached while restoring can be retried without signing in again',
        (tester) async {
      final backend = FakeBackend(profile: profileJson())..offline = true;
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      await openAccount(tester);
      expect(find.text(arabic.profileLoadFailed), findsOneWidget);
      expect(find.text(arabic.signInTitle), findsNothing);

      backend.offline = false;
      await tester.tap(find.text(arabic.retry));
      await tester.pumpAndSettle();

      expect(find.text('Sara Test'), findsOneWidget);
    });

    testWidgets('a network failure while asking Firebase for a token keeps the session, and can be retried',
        (tester) async {
      final auth = FakeAuthService(signedIn: true)..idTokenFailure = AuthFailure.network;
      await pumpApp(tester, apiClient: FakeBackend(profile: profileJson()).client, authService: auth);
      await openAccount(tester);
      expect(find.text(arabic.profileLoadFailed), findsOneWidget);
      expect(find.text(arabic.sessionExpiredNotice), findsNothing);
      expect(find.text(arabic.signInTitle), findsNothing);

      auth.idTokenFailure = null;
      await tapText(tester, arabic.retry);

      expect(find.text('Sara Test'), findsOneWidget);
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

    testWidgets('asks only for email and password', (tester) async {
      await start(tester);

      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(field(arabic.fullNameLabel), findsNothing);
    });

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

  group('quick demo sign-in', () {
    const accounts = [
      DemoAccount(UserRole.customer, 'customer@example.com', 'Customer2026'),
      DemoAccount(UserRole.boatOwner, 'owner@example.com', 'Owner2026'),
      DemoAccount(UserRole.administrator, '', ''), // not filled in locally
    ];

    Future<AuthController> pumpForm(WidgetTester tester, FakeAuthService service, FakeBackend backend,
        {Locale locale = const Locale('ar')}) async {
      final auth = AuthController(authService: service, apiClient: backend.client);
      await tester.pumpWidget(localizedTestApp(
        locale: locale,
        ListenableBuilder(
          listenable: auth,
          builder: (context, _) => SignInForm(auth: auth, onCreateAccount: () {}, quickAccounts: accounts),
        ),
      ));
      await tester.pumpAndSettle();
      return auth;
    }

    testWidgets('is off unless it was configured for this build', (tester) async {
      await pumpApp(tester, apiClient: FakeBackend().client);
      await openAccount(tester);

      expect(demoAccounts, isEmpty);
      expect(find.text(arabic.demoSignInTitle), findsNothing);
    });

    testWidgets('offers the configured accounts and signs in only when one is chosen', (tester) async {
      final service = FakeAuthService();
      await pumpForm(tester, service, FakeBackend(), locale: const Locale('en'));

      expect(find.text(english.demoSignInTitle), findsOneWidget);
      expect(find.text(english.roleCustomer), findsOneWidget);
      expect(find.text(english.roleBoatOwner), findsOneWidget);
      expect(find.text(english.roleAdministrator), findsNothing);
      expect(service.signInAttempts, isEmpty);
    });

    testWidgets('signs in through Firebase, takes the role from the server, and allows switching', (tester) async {
      final service = FakeAuthService(accounts: {for (final account in accounts) account.email: account.password});
      // The server decides the role, whatever the button said.
      final backend = FakeBackend(profile: profileJson());
      final auth = await pumpForm(tester, service, backend);

      await tapText(tester, arabic.roleBoatOwner);
      expect(service.signInAttempts, [('owner@example.com', 'Owner2026')]);
      expect(auth.profile!.role, UserRole.customer);

      await auth.signOut();
      await tester.pumpAndSettle();
      await tapText(tester, arabic.roleCustomer);
      expect(service.signInAttempts.last, ('customer@example.com', 'Customer2026'));
      expect(auth.status, SessionStatus.signedIn);
    });

    testWidgets('shows the usual error, and repeated taps send one request', (tester) async {
      final service = FakeAuthService()..pending = Completer<void>();
      await pumpForm(tester, service, FakeBackend());

      await tester.tap(find.text(arabic.roleCustomer));
      await tester.pump();
      await tester.tap(find.text(arabic.roleBoatOwner), warnIfMissed: false);
      service.pending!.complete();
      await tester.pumpAndSettle();

      expect(service.signInAttempts, hasLength(1));
      expect(find.text(arabic.authErrorInvalidCredentials), findsOneWidget);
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

    testWidgets('asks for name, email, password, confirmation and account type on one form', (tester) async {
      await start(tester);

      expect(field(arabic.fullNameLabel), findsOneWidget);
      expect(field(arabic.emailLabel), findsOneWidget);
      expect(field(arabic.passwordLabel), findsOneWidget);
      expect(field(arabic.confirmPasswordLabel), findsOneWidget);
      expect(find.text(arabic.roleCustomer), findsOneWidget);
      expect(find.text(arabic.roleBoatOwner), findsOneWidget);
      expect(find.text(arabic.roleAdministrator), findsNothing);
      expect(field(arabic.businessNameLabel), findsNothing);
    });

    testWidgets('empty fields show required errors and nothing is sent', (tester) async {
      await start(tester);

      await tapFilled(tester, arabic.createAccount);

      expect(find.text(arabic.errorRequired), findsNWidgets(4));
      expect(auth.registerAttempts, isEmpty);
      expect(backend.createdProfiles, isEmpty);
    });

    for (final (label, input, message) in [
      ('spaces only', '   ', arabic.errorRequired),
      ('digits only', '12345', arabic.errorNameNeedsLetters),
      ('symbols', 'Sara@Sea', arabic.errorInvalidName),
      ('one letter', 'S', arabic.errorMinLength(2)),
      ('151 letters', 'a' * 151, arabic.errorMaxLength(150)),
    ]) {
      testWidgets('a full name of $label is rejected before contacting Firebase', (tester) async {
        await start(tester);

        await fillRegistration(tester, fullName: input);

        expect(find.text(message), findsOneWidget);
        expect(auth.registerAttempts, isEmpty);
        expect(backend.createdProfiles, isEmpty);
      });
    }

    testWidgets('weak and mismatched passwords and an invalid email are rejected before contacting Firebase',
        (tester) async {
      await start(tester);

      await fillRegistration(tester, passwordInput: 'abc1', confirmation: 'abc2');
      expect(find.text(arabic.errorMinLength(8)), findsOneWidget);
      expect(find.text(arabic.errorPasswordMismatch), findsOneWidget);

      await fillRegistration(tester, passwordInput: '12345678');
      expect(find.text(arabic.errorPasswordNeedsLetterAndNumber), findsOneWidget);

      await fillRegistration(tester, emailInput: '12345');
      expect(find.text(arabic.errorInvalidEmail), findsOneWidget);

      expect(auth.registerAttempts, isEmpty);
    });

    testWidgets('an email that is already registered shows a message and keeps the input', (tester) async {
      auth.accounts[email] = password;
      await start(tester);

      await fillRegistration(tester);

      expect(find.text(arabic.authErrorEmailInUse), findsOneWidget);
      expect(fieldText(tester, arabic.emailLabel), email);
      expect(fieldText(tester, arabic.fullNameLabel), 'Sara Test');
      expect(find.text(arabic.profileSetupTitle), findsNothing);
      expect(backend.createdProfiles, isEmpty);
    });

    testWidgets('a network failure keeps the user on the form', (tester) async {
      await start(tester);
      auth.nextFailure = AuthFailure.network;

      await fillRegistration(tester);

      expect(find.text(arabic.authErrorNetwork), findsOneWidget);
      expect(auth.accounts, isEmpty);
      expect(backend.createdProfiles, isEmpty);
    });

    testWidgets('a customer is registered and signed in from one form', (tester) async {
      await start(tester);

      await fillRegistration(tester, fullName: '  Sara   Test ', emailInput: ' Sara@Example.com ');

      expect(auth.registerAttempts.single, (email, password));
      expect(backend.createdProfiles.single, {'full_name': 'Sara Test', 'role': 'customer'});
      expect(find.text(arabic.profileSetupTitle), findsNothing);
      expect(find.text('Sara Test'), findsOneWidget);
      expect(find.text(arabic.roleCustomer), findsOneWidget);
      expect(find.text(arabic.myBookings), findsOneWidget);
    });

    testWidgets('an Arabic name is accepted and stored as typed', (tester) async {
      await start(tester);

      await fillRegistration(tester, fullName: 'محمد عبدالله');

      expect(backend.createdProfiles.single['full_name'], 'محمد عبدالله');
      expect(find.text('محمد عبدالله'), findsOneWidget);
    });

    testWidgets('a boat owner must also give a business name and is not verified yet', (tester) async {
      await start(tester);

      await fillRegistration(tester, boatOwner: true);
      expect(find.text(arabic.errorRequired), findsOneWidget);
      expect(auth.registerAttempts, isEmpty);

      await tester.enterText(field(arabic.businessNameLabel), ' Red Sea  Boats ');
      await tapFilled(tester, arabic.createAccount);

      expect(backend.createdProfiles.single, {
        'full_name': 'Sara Test',
        'role': 'boat_owner',
        'business_name': 'Red Sea Boats',
      });
      // A new boat owner continues straight to the owner dashboard.
      expect(find.text(arabic.ownerDashboardTitle), findsOneWidget);
      expect(find.text('Red Sea Boats'), findsOneWidget);
      expect(find.text(arabic.operatorNotVerified), findsOneWidget);
      expect(find.text(arabic.operatorVerified), findsNothing);
      expect(find.text(arabic.noListingsYet), findsOneWidget);
    });

    testWidgets('switching back to customer drops the business name', (tester) async {
      await start(tester);
      await chooseBoatOwner(tester);
      await tester.enterText(field(arabic.businessNameLabel), 'Red Sea Boats');
      await tester.tap(find.text(arabic.roleCustomer));
      await tester.pumpAndSettle();
      expect(field(arabic.businessNameLabel), findsNothing);

      await fillRegistration(tester);

      expect(backend.createdProfiles.single, {'full_name': 'Sara Test', 'role': 'customer'});
    });

    testWidgets('repeated taps while registering create one account and one profile', (tester) async {
      auth.pending = Completer<void>();
      await start(tester);
      await tester.enterText(field(arabic.fullNameLabel), 'Sara Test');
      await tester.enterText(field(arabic.emailLabel), email);
      await tester.enterText(field(arabic.passwordLabel), password);
      await tester.enterText(field(arabic.confirmPasswordLabel), password);

      await tester.tap(find.widgetWithText(FilledButton, arabic.createAccount));
      await tester.pump();
      final button = find.byType(FilledButton);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();

      auth.pending!.complete();
      await tester.pumpAndSettle();

      expect(auth.registerAttempts, hasLength(1));
      expect(backend.createdProfiles, hasLength(1));
      expect(find.text('Sara Test'), findsOneWidget);
    });

    testWidgets('when the profile cannot be saved, the typed details are kept for a retry', (tester) async {
      backend.createStatus = 503;
      await start(tester);

      await fillRegistration(tester, boatOwner: true, businessName: 'Red Sea Boats');

      expect(auth.accounts.keys, [email]);
      expect(find.text(arabic.profileSetupTitle), findsOneWidget);
      expect(find.text(arabic.profileSaveFailedNotice), findsOneWidget);
      expect(find.text(arabic.authErrorUnavailable), findsOneWidget);
      expect(fieldText(tester, arabic.fullNameLabel), 'Sara Test');
      expect(fieldText(tester, arabic.businessNameLabel), 'Red Sea Boats');
      expect(field(arabic.passwordLabel), findsNothing);
      expect(backend.createdProfiles, isEmpty);

      backend.createStatus = null;
      await tapFilled(tester, arabic.saveProfile);

      expect(backend.createdProfiles.single, {
        'full_name': 'Sara Test',
        'role': 'boat_owner',
        'business_name': 'Red Sea Boats',
      });
      expect(find.text(arabic.ownerDashboardTitle), findsOneWidget);
    });

    testWidgets('a profile stored by an earlier attempt is loaded instead of reported as an error', (tester) async {
      // The first request timed out in the app after the server had already stored the profile.
      backend
        ..createStatus = 409
        ..profile = profileJson();
      await start(tester);

      await fillRegistration(tester);

      expect(find.text(arabic.profileSetupTitle), findsNothing);
      expect(find.text(arabic.authErrorProfileExists), findsNothing);
      expect(find.text('Sara Test'), findsOneWidget);
    });

    testWidgets('a session rejected while saving the profile returns to sign-in with a notice', (tester) async {
      backend.createStatus = 401;
      await start(tester);

      await fillRegistration(tester);

      expect(find.text(arabic.sessionExpiredNotice), findsOneWidget);
      expect(find.text(arabic.signInTitle), findsOneWidget);
    });

    testWidgets('validation messages follow the selected language', (tester) async {
      await start(tester);
      await tapFilled(tester, arabic.createAccount);
      expect(find.text(arabic.errorRequired), findsNWidgets(4));
      expect(directionOf(tester, AccountScreen), TextDirection.rtl);

      await tester.tap(find.byType(LanguageButton));
      await tester.pumpAndSettle();

      expect(find.text(english.errorRequired), findsNWidgets(4));
      expect(find.text(arabic.errorRequired), findsNothing);
      expect(find.text(english.createAccountTitle), findsOneWidget);
      expect(directionOf(tester, AccountScreen), TextDirection.ltr);

      await tester.enterText(field(english.fullNameLabel), '12345');
      await tester.enterText(field(english.emailLabel), '12345');
      await tester.pumpAndSettle();
      expect(find.text(english.errorNameNeedsLetters), findsOneWidget);
      expect(find.text(english.errorInvalidEmail), findsOneWidget);
    });
  });

  group('home greeting', () {
    testWidgets('visitors who are not signed in see no greeting', (tester) async {
      await pumpApp(tester, apiClient: FakeBackend().client);

      expect(find.textContaining('👋'), findsNothing);
      expect(find.text(arabic.homeTagline), findsOneWidget);
    });

    testWidgets('a restored session greets the user by first name in the selected language', (tester) async {
      final backend = FakeBackend(profile: profileJson(fullName: 'محمد عبدالله الغامدي'));
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));

      expect(find.text('أهلاً، محمد 👋'), findsOneWidget);
      expect(find.text('محمد عبدالله الغامدي'), findsNothing);
      expect(directionOf(tester, HomeScreen), TextDirection.rtl);
      expect(find.byType(TripCard), findsNWidgets(sampleTrips.length));

      await tester.tap(find.byType(LanguageButton));
      await tester.pumpAndSettle();

      expect(find.text('Welcome, محمد 👋'), findsOneWidget);
      expect(find.text('أهلاً، محمد 👋'), findsNothing);
      expect(directionOf(tester, HomeScreen), TextDirection.ltr);
      expect(find.byType(TripCard), findsNWidgets(sampleTrips.length));
    });

    testWidgets('the greeting appears after signing in and disappears as soon as the user signs out',
        (tester) async {
      final auth = FakeAuthService(accounts: {email: password});
      final backend = FakeBackend(profile: profileJson());
      await pumpApp(tester, apiClient: backend.client, authService: auth);
      expect(find.textContaining('👋'), findsNothing);

      await openAccount(tester);
      await signIn(tester, email, password);
      await goBack(tester);
      expect(find.text(arabic.welcomeGreeting('Sara')), findsOneWidget);

      await openAccount(tester);
      await tester.tap(find.text(arabic.signOut));
      await tester.pumpAndSettle();
      await goBack(tester);

      expect(find.textContaining('👋'), findsNothing);
      expect(find.byIcon(Icons.login), findsOneWidget);
      expect(find.byType(TripCard), findsNWidgets(sampleTrips.length));
    });

    testWidgets('a new account is greeted right after registration', (tester) async {
      final backend = FakeBackend();
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService());
      await openRegistration(tester);

      await fillRegistration(tester, fullName: 'Sara Al-Test');
      await goBack(tester);

      expect(find.text(arabic.welcomeGreeting('Sara')), findsOneWidget);
    });

    testWidgets('an expired session shows no greeting', (tester) async {
      final backend = FakeBackend(profile: profileJson())..profileStatus = 401;
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));

      expect(find.textContaining('👋'), findsNothing);
    });

    test('the greeting uses the first name and leaves the stored full name unchanged', () {
      final profile = UserProfile.fromJson(profileJson(fullName: '  Sara   Al-Test  '));

      expect(profile.firstName, 'Sara');
      expect(profile.fullName, '  Sara   Al-Test  ');
      expect(UserProfile.fromJson(profileJson(fullName: 'Cher')).firstName, 'Cher');
      expect(english.welcomeGreeting('Mohammed'), 'Welcome, Mohammed 👋');
      expect(arabic.welcomeGreeting('محمد'), 'أهلاً، محمد 👋');
    });
  });

  group('email verification', () {
    late FakeAuthService auth;
    late FakeBackend backend;

    setUp(() {
      auth = FakeAuthService(signedIn: true);
      backend = FakeBackend(profile: profileJson());
    });

    Future<void> start(WidgetTester tester) async {
      await pumpApp(tester, apiClient: backend.client, authService: auth);
      await openAccount(tester);
    }

    testWidgets('stays unverified until Firebase confirms it, then shows verified after a refresh', (tester) async {
      await start(tester);
      expect(auth.reloadCalls, 1); // checked once when the screen opens
      expect(find.text(arabic.emailNotVerified), findsOneWidget);
      expect(find.text(arabic.emailVerified), findsNothing);

      await tapText(tester, arabic.refreshVerificationStatus);
      expect(auth.reloadCalls, 2);
      expect(find.text(arabic.emailStillNotVerified), findsOneWidget);
      expect(find.text(arabic.emailNotVerified), findsOneWidget);

      auth.emailVerifiedOnServer = true;
      await tapText(tester, arabic.refreshVerificationStatus);

      expect(find.text(arabic.emailVerified), findsOneWidget);
      expect(find.text(arabic.emailNotVerified), findsNothing);
      expect(find.text(arabic.emailStillNotVerified), findsNothing);
      expect(find.text(arabic.refreshVerificationStatus), findsNothing);
    });

    test('a verified email is only reported after a reload and a fresh token', () async {
      final service = FakeAuthService(signedIn: true)..emailVerifiedOnServer = true;
      final controller = AuthController(authService: service, apiClient: FakeBackend(profile: profileJson()).client);
      await pumpEventQueue();
      expect(controller.profile!.emailVerified, isFalse); // the saved token still says unverified

      expect(await controller.refreshEmailVerification(), isNull);

      expect(service.reloadCalls, 1);
      expect(controller.profile!.emailVerified, isTrue);
    });

    testWidgets('coming back to the app after opening the link updates the status', (tester) async {
      await start(tester);
      auth.emailVerifiedOnServer = true;

      await sendLifecycleState(tester, AppLifecycleState.paused);
      await sendLifecycleState(tester, AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(auth.reloadCalls, 2);
      expect(find.text(arabic.emailVerified), findsOneWidget);
    });

    testWidgets('a verified account is not rechecked and has no verification buttons', (tester) async {
      backend.profile = profileJson(emailVerified: true);
      await start(tester);

      expect(auth.reloadCalls, 0);
      expect(find.text(arabic.refreshVerificationStatus), findsNothing);
      expect(find.text(arabic.resendVerificationEmail), findsNothing);
    });

    testWidgets('resending gives feedback and is limited to one email per minute', (tester) async {
      await start(tester);

      await tapText(tester, arabic.resendVerificationEmail);

      expect(auth.verificationEmailsSent, 1);
      expect(find.text(arabic.verificationEmailSent('sara@example.com')), findsOneWidget);
      expect(buttonWithText(tester, arabic.resendVerificationEmail).onPressed, isNull);
      await tapText(tester, arabic.resendVerificationEmail);
      expect(auth.verificationEmailsSent, 1);

      await tester.pump(AuthController.resendCooldown);
      await tester.pumpAndSettle();
      expect(buttonWithText(tester, arabic.resendVerificationEmail).onPressed, isNotNull);
      await tapText(tester, arabic.resendVerificationEmail);
      expect(auth.verificationEmailsSent, 2);
      await tester.pump(AuthController.resendCooldown);
    });

    testWidgets('errors are shown and the profile stays on screen', (tester) async {
      await start(tester);

      auth.nextFailure = AuthFailure.network;
      await tapText(tester, arabic.refreshVerificationStatus);
      expect(find.text(arabic.authErrorNetwork), findsOneWidget);
      expect(find.text('Sara Test'), findsOneWidget);
      expect(find.text(arabic.emailNotVerified), findsOneWidget);

      auth.nextFailure = AuthFailure.tooManyAttempts;
      await tapText(tester, arabic.resendVerificationEmail);
      expect(find.text(arabic.authErrorTooManyAttempts), findsOneWidget);
      expect(find.text(arabic.authErrorNetwork), findsNothing);
      expect(auth.verificationEmailsSent, 0);
    });

    testWidgets('an account deleted in Firebase is signed out when the status is refreshed', (tester) async {
      await start(tester);

      auth.nextFailure = AuthFailure.invalidCredentials; // what Firebase's user-not-found maps to
      await tapText(tester, arabic.refreshVerificationStatus);

      expect(find.text(arabic.signInTitle), findsOneWidget);
      expect(find.text(arabic.sessionExpiredNotice), findsOneWidget);
      expect(find.text('Sara Test'), findsNothing);
    });

    testWidgets('signing out clears the verification feedback and the resend cooldown', (tester) async {
      auth.accounts[email] = password;
      await start(tester);
      await tapText(tester, arabic.resendVerificationEmail);
      expect(auth.verificationEmailsSent, 1);

      await tapText(tester, arabic.signOut);
      expect(find.text(arabic.verificationEmailSent(email)), findsNothing);
      expect(find.text(arabic.signInTitle), findsOneWidget);

      await signIn(tester, email, password);
      expect(buttonWithText(tester, arabic.resendVerificationEmail).onPressed, isNotNull);
    });
  });

  group('roles', () {
    testWidgets('a boat owner sees the owner area but not administration', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner'));
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      await openAccount(tester);

      expect(find.text(arabic.roleBoatOwner), findsOneWidget);
      expect(find.text(arabic.ownerAreaTitle), findsOneWidget);
      expect(find.text(arabic.listingsPublished), findsOneWidget);
      expect(find.text(arabic.adminAreaTitle), findsNothing);
    });

    testWidgets('an administrator sees the review counts from the server', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'administrator', emailVerified: true));
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      await openAccount(tester);

      expect(find.text(arabic.adminAreaTitle), findsOneWidget);
      expect(find.text(arabic.adminCountPending), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text(arabic.emailVerified), findsOneWidget);
      expect(find.text(arabic.ownerAreaTitle), findsNothing);
    });

    testWidgets('a section the server refuses shows an error instead of data', (tester) async {
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner', emailVerified: true));
      await pumpApp(tester, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
      backend.profile = profileJson();
      await openAccount(tester);

      expect(find.text(arabic.sectionLoadFailed), findsOneWidget);

      backend.profile = profileJson(role: 'boat_owner', emailVerified: true);
      await tapText(tester, arabic.retry);
      expect(find.text(arabic.sectionLoadFailed), findsNothing);
      expect(find.text(arabic.listingsPublished), findsOneWidget);
    });
  });
}
