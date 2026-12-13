import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'validators.dart';

enum SessionStatus { notConfigured, loading, signedOut, needsProfile, profileUnavailable, signedIn }

/// Sign-up details that could not be saved on the server yet. They are kept, with the reason,
/// so the completion screen can show them again instead of asking the user to type them twice.
class PendingProfile {
  const PendingProfile(this.draft, this.failure);

  final ProfileDraft draft;
  final AuthFailure failure;
}

/// Keeps track of who is signed in and their MarineGo profile.
///
/// The role shown here only decides what the app displays. The backend checks the
/// Firebase token and the role stored in PostgreSQL on every protected request.
class AuthController extends ChangeNotifier {
  AuthController({required AuthService? authService, required ApiClient apiClient})
      : _authService = authService,
        _apiClient = apiClient {
    final service = authService;
    if (service == null) {
      _status = SessionStatus.notConfigured;
    } else {
      _subscription = service.signedInChanges().listen(_onSignedInChanged);
    }
  }

  /// Minimum time between two verification emails requested from the app. Firebase applies its own
  /// quota on top of this; the cooldown mainly prevents accidental repeated taps.
  static const resendCooldown = Duration(minutes: 1);

  final AuthService? _authService;
  final ApiClient _apiClient;
  StreamSubscription<bool>? _subscription;
  Timer? _resendTimer;

  SessionStatus _status = SessionStatus.loading;
  UserProfile? _profile;
  PendingProfile? _pendingProfile;
  bool _firebaseSignedIn = false;
  bool _busy = false;
  bool _sessionExpired = false;
  bool _canResendVerificationEmail = true;

  SessionStatus get status => _status;
  UserProfile? get profile => _profile;
  PendingProfile? get pendingProfile => _pendingProfile;
  bool get isBusy => _busy;
  bool get sessionExpired => _sessionExpired;
  bool get canResendVerificationEmail => _canResendVerificationEmail;

  /// Completes once it is known whether a saved session exists and, if so, whose profile it is.
  Future<void> sessionRestored() {
    final restored = Completer<void>();
    void check() {
      if (_status != SessionStatus.loading) {
        removeListener(check);
        restored.complete();
      }
    }

    addListener(check);
    check();
    return restored.future;
  }

  Future<void> _onSignedInChanged(bool signedIn) async {
    _firebaseSignedIn = signedIn;
    if (!signedIn) {
      _clearSession();
    } else if (!_busy && _status != SessionStatus.signedIn) {
      // A session restored at start-up. Sign-in and sign-up load or save the profile themselves.
      await loadProfile();
    }
  }

  Future<void> loadProfile() async {
    _setStatus(SessionStatus.loading);
    try {
      final profile = await _apiClient.fetchProfile(await _service.idToken());
      if (!_firebaseSignedIn) {
        return; // Signed out while the request was running.
      }
      _profile = profile;
      _sessionExpired = false;
      _setStatus(SessionStatus.signedIn);
    } on ApiException catch (error) {
      if (!_firebaseSignedIn) {
        return;
      }
      switch (error.statusCode) {
        case 404:
          _setStatus(SessionStatus.needsProfile);
        case 401:
          await _expireSession();
        default:
          _setStatus(SessionStatus.profileUnavailable);
      }
    } on AuthException catch (error) {
      switch (error.failure) {
        // Firebase could not be asked for a token just now. The saved session is still valid, so it can be retried.
        case AuthFailure.network || AuthFailure.tooManyAttempts || AuthFailure.unavailable:
          _setStatus(SessionStatus.profileUnavailable);
        default:
          await _expireSession();
      }
    }
  }

  Future<AuthFailure?> signIn(String email, String password) {
    _sessionExpired = false;
    return _run(() async {
      await _service.signIn(email: normalizeEmail(email), password: password);
      _firebaseSignedIn = true;
      await loadProfile();
    });
  }

  /// Creates the Firebase account, then stores the profile in PostgreSQL through `POST /me`.
  Future<AuthFailure?> register({
    required String email,
    required String password,
    required ProfileDraft profile,
  }) {
    _sessionExpired = false;
    return _run(() async {
      await _service.register(email: normalizeEmail(email), password: password);
      _firebaseSignedIn = true;
      await _saveProfile(profile);
    });
  }

  /// Stores the profile for an account that exists in Firebase but has no MarineGo profile yet.
  Future<AuthFailure?> createProfile(ProfileDraft profile) => _run(() => _saveProfile(profile));

  /// Asks Firebase for the latest account data and a fresh token, then reloads the profile so that
  /// `email_verified` shows what Firebase confirms. The app never marks the email verified by itself.
  Future<AuthFailure?> refreshEmailVerification() {
    return _run(() async {
      try {
        await _service.reloadUser();
      } on AuthException catch (error) {
        // A deleted account reports user-not-found (mapped to invalidCredentials) and a disabled one
        // user-disabled. Either way the saved session is no longer valid, so the user is signed out.
        if (error.failure == AuthFailure.invalidCredentials || error.failure == AuthFailure.accountDisabled) {
          throw const AuthException(AuthFailure.sessionExpired);
        }
        rethrow;
      }
      try {
        _profile = await _apiClient.fetchProfile(await _service.idToken(forceRefresh: true));
      } on ApiException catch (error) {
        throw AuthException(_failureFor(error));
      }
      notifyListeners();
    });
  }

  /// Sends the verification email again, at most once per [resendCooldown].
  Future<AuthFailure?> resendVerificationEmail() {
    if (!_canResendVerificationEmail) {
      return Future.value(null);
    }
    return _run(() async {
      await _service.sendEmailVerification();
      _canResendVerificationEmail = false;
      _resendTimer = Timer(resendCooldown, () {
        _canResendVerificationEmail = true;
        notifyListeners();
      });
    });
  }

  Future<OwnerSummary> ownerSummary() => authorized((api, idToken) => api.fetchOwnerSummary(idToken));

  Future<AdminSummary> adminSummary() => authorized((api, idToken) => api.fetchAdminSummary(idToken));

  /// Runs a request for the signed-in user with a current ID token, for example the owner listing calls.
  /// If Firebase or the server no longer accepts the session, the user is signed out with a notice.
  Future<T> authorized<T>(Future<T> Function(ApiClient api, String idToken) request) async {
    final String idToken;
    try {
      idToken = await _service.idToken();
    } on AuthException catch (error) {
      if (error.failure == AuthFailure.sessionExpired) {
        await _expireSession();
      }
      rethrow;
    }
    try {
      return await request(_apiClient, idToken);
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _expireSession();
      }
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await _authService?.signOut();
    } on AuthException {
      // The local session is cleared below either way.
    }
    _firebaseSignedIn = false;
    _clearSession();
  }

  Future<void> _saveProfile(ProfileDraft draft) async {
    final AuthFailure failure;
    try {
      _profile = await _apiClient.createProfile(await _service.idToken(), draft);
      _pendingProfile = null;
      _setStatus(SessionStatus.signedIn);
      return;
    } on ApiException catch (error) {
      failure = _failureFor(error);
    }
    if (failure == AuthFailure.profileExists) {
      // An earlier attempt may have been stored after the app stopped waiting for it.
      await loadProfile();
      if (_status == SessionStatus.signedIn) {
        return;
      }
      if (!_firebaseSignedIn) {
        throw const AuthException(AuthFailure.sessionExpired);
      }
    }
    if (failure != AuthFailure.sessionExpired) {
      _pendingProfile = PendingProfile(draft, failure);
      _setStatus(SessionStatus.needsProfile);
    }
    throw AuthException(failure);
  }

  AuthService get _service {
    final service = _authService;
    if (service == null) {
      throw const AuthException(AuthFailure.unavailable);
    }
    return service;
  }

  AuthFailure _failureFor(ApiException error) {
    return switch (error.statusCode) {
      null => AuthFailure.network,
      401 => AuthFailure.sessionExpired,
      409 => AuthFailure.profileExists,
      _ => AuthFailure.unavailable,
    };
  }

  Future<AuthFailure?> _run(Future<void> Function() action) async {
    if (_busy) {
      return null;
    }
    _busy = true;
    notifyListeners();
    try {
      await action();
      return null;
    } on AuthException catch (error) {
      if (error.failure == AuthFailure.sessionExpired) {
        await _expireSession();
      }
      return error.failure;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _expireSession() async {
    _sessionExpired = true;
    await signOut();
  }

  void _clearSession() {
    _profile = null;
    _pendingProfile = null;
    _resendTimer?.cancel();
    _canResendVerificationEmail = true;
    _setStatus(SessionStatus.signedOut);
  }

  void _setStatus(SessionStatus status) {
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _resendTimer?.cancel();
    super.dispose();
  }
}
