import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

enum AuthFailure {
  invalidEmail,
  invalidCredentials,
  emailInUse,
  weakPassword,
  accountDisabled,
  tooManyAttempts,
  network,
  sessionExpired,
  profileExists,
  unavailable,
}

class AuthException implements Exception {
  const AuthException(this.failure);

  final AuthFailure failure;

  @override
  String toString() => 'AuthException: ${failure.name}';
}

/// Maps Firebase Authentication error codes to the messages the app shows.
/// Wrong password and unknown email share one message so the app does not reveal which accounts exist.
AuthFailure authFailureFromCode(String code) {
  return switch (code) {
    'invalid-email' => AuthFailure.invalidEmail,
    'invalid-credential' ||
    'invalid-login-credentials' ||
    'INVALID_LOGIN_CREDENTIALS' ||
    'user-not-found' ||
    'wrong-password' =>
      AuthFailure.invalidCredentials,
    'email-already-in-use' => AuthFailure.emailInUse,
    'weak-password' || 'password-does-not-meet-requirements' => AuthFailure.weakPassword,
    'user-disabled' => AuthFailure.accountDisabled,
    'too-many-requests' => AuthFailure.tooManyAttempts,
    'network-request-failed' => AuthFailure.network,
    'user-token-expired' || 'requires-recent-login' || 'no-current-user' => AuthFailure.sessionExpired,
    _ => AuthFailure.unavailable,
  };
}

/// The sign-in operations the app needs. [FirebaseAuthService] is the real implementation;
/// tests use a fake so screens and session logic can be tested without Firebase.
abstract interface class AuthService {
  Stream<bool> signedInChanges();

  Future<void> signIn({required String email, required String password});

  Future<void> register({required String email, required String password});

  /// A Firebase ID token for the backend. The SDK refreshes it automatically before it expires.
  Future<String> idToken();

  Future<void> signOut();
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService(this._auth);

  final FirebaseAuth _auth;

  @override
  Stream<bool> signedInChanges() => _auth.authStateChanges().map((user) => user != null);

  @override
  Future<void> signIn({required String email, required String password}) {
    return _guard(() => _auth.signInWithEmailAndPassword(email: email, password: password));
  }

  @override
  Future<void> register({required String email, required String password}) {
    return _guard(() async {
      final credential = await _auth.createUserWithEmailAndPassword(email: email, password: password);
      try {
        await credential.user?.sendEmailVerification();
      } on FirebaseAuthException {
        // Not required to use the app; the account screen shows whether the email is verified.
      }
    });
  }

  @override
  Future<String> idToken() {
    return _guard(() async {
      final token = await _auth.currentUser?.getIdToken();
      if (token == null) {
        throw const AuthException(AuthFailure.sessionExpired);
      }
      return token;
    });
  }

  @override
  Future<void> signOut() => _guard(_auth.signOut);

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (error) {
      throw AuthException(authFailureFromCode(error.code));
    } on FirebaseException {
      throw const AuthException(AuthFailure.unavailable);
    }
  }
}

const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const _appId = String.fromEnvironment('FIREBASE_APP_ID');
const _messagingSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
const _authEmulatorHost = String.fromEnvironment('FIREBASE_AUTH_EMULATOR_HOST');
const emulatorProjectId = 'demo-marinego';

/// Connects to Firebase using the values passed with `--dart-define-from-file`.
/// Returns null when the build has no Firebase configuration, so trip browsing still works.
Future<AuthService?> setUpFirebaseAuth() async {
  try {
    if (_authEmulatorHost.isNotEmpty) {
      final app = await Firebase.initializeApp(demoProjectId: emulatorProjectId);
      final auth = FirebaseAuth.instanceFor(app: app);
      final address = Uri.parse('http://$_authEmulatorHost');
      await auth.useAuthEmulator(address.host, address.port);
      return FirebaseAuthService(auth);
    }
    if ([_apiKey, _appId, _messagingSenderId, _projectId].any((value) => value.isEmpty)) {
      return null;
    }
    final app = await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        messagingSenderId: _messagingSenderId,
        projectId: _projectId,
        authDomain: _authDomain == '' ? null : _authDomain,
      ),
    );
    return FirebaseAuthService(FirebaseAuth.instanceFor(app: app));
  } on Exception catch (error) {
    // For example, the Firebase web SDK could not be loaded. Browsing still works without sign-in.
    debugPrint('Firebase Authentication is unavailable: ${error.runtimeType}');
    return null;
  }
}
