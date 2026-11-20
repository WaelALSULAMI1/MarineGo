import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'validators.dart';

enum SessionStatus { notConfigured, loading, signedOut, needsProfile, profileUnavailable, signedIn }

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

  final AuthService? _authService;
  final ApiClient _apiClient;
  StreamSubscription<bool>? _subscription;

  SessionStatus _status = SessionStatus.loading;
  UserProfile? _profile;
  bool _firebaseSignedIn = false;
  bool _busy = false;
  bool _sessionExpired = false;

  SessionStatus get status => _status;
  UserProfile? get profile => _profile;
  bool get isBusy => _busy;
  bool get sessionExpired => _sessionExpired;

  Future<void> _onSignedInChanged(bool signedIn) async {
    _firebaseSignedIn = signedIn;
    if (signedIn) {
      await loadProfile();
    } else {
      _profile = null;
      _setStatus(SessionStatus.signedOut);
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
    } on AuthException {
      await _expireSession();
    }
  }

  Future<AuthFailure?> signIn(String email, String password) {
    _sessionExpired = false;
    return _run(() => _service.signIn(email: normalizeEmail(email), password: password));
  }

  Future<AuthFailure?> register(String email, String password) {
    _sessionExpired = false;
    return _run(() => _service.register(email: normalizeEmail(email), password: password));
  }

  Future<AuthFailure?> createProfile({
    required String fullName,
    required UserRole role,
    String? businessName,
  }) {
    return _run(() async {
      try {
        _profile = await _apiClient.createProfile(
          await _service.idToken(),
          fullName: fullName.trim(),
          role: role,
          businessName: role == UserRole.boatOwner ? businessName?.trim() : null,
        );
        _status = SessionStatus.signedIn;
      } on ApiException catch (error) {
        throw AuthException(switch (error.statusCode) {
          null => AuthFailure.network,
          401 => AuthFailure.sessionExpired,
          409 => AuthFailure.profileExists,
          _ => AuthFailure.unavailable,
        });
      }
    });
  }

  Future<OwnerSummary> ownerSummary() async => _apiClient.fetchOwnerSummary(await _service.idToken());

  Future<AdminSummary> adminSummary() async => _apiClient.fetchAdminSummary(await _service.idToken());

  Future<void> signOut() async {
    try {
      await _authService?.signOut();
    } on AuthException {
      // The local session is cleared below either way.
    }
    _firebaseSignedIn = false;
    _profile = null;
    _setStatus(SessionStatus.signedOut);
  }

  AuthService get _service {
    final service = _authService;
    if (service == null) {
      throw const AuthException(AuthFailure.unavailable);
    }
    return service;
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

  void _setStatus(SessionStatus status) {
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
