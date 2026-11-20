import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marinego/app.dart';
import 'package:marinego/l10n/app_localizations.dart';
import 'package:marinego/services/api_client.dart';
import 'package:marinego/services/auth_controller.dart';
import 'package:marinego/services/auth_service.dart';
import 'package:material_ui/material_ui.dart';

final arabic = lookupAppLocalizations(const Locale('ar'));
final english = lookupAppLocalizations(const Locale('en'));

const testBaseUrl = 'http://api.test';

Map<String, dynamic> tripJson({
  int id = 1,
  String title = 'رحلة غروب بالقارب الشراعي',
  String? titleEn = 'Sunset Sailboat Cruise',
  String tripType = 'leisure_cruise',
  String price = '150.00',
  int capacity = 12,
  String marina = 'مرسى البحر الأحمر، أبحر الشمالية، جدة',
  String? marinaEn = 'Red Sea Marina, North Obhur, Jeddah',
  String start = '17:00:00',
  String end = '20:00:00',
  int duration = 180,
  String? coverImage = 'leisure_sunset_sailboat.jpg',
  bool isShowcase = true,
}) {
  return {
    'id': id,
    'title': title,
    'title_en': titleEn,
    'trip_type': tripType,
    'price_sar': price,
    'capacity': capacity,
    'marina_name': marina,
    'marina_name_en': marinaEn,
    'start_time': start,
    'end_time': end,
    'cover_image': coverImage,
    'is_showcase': isShowcase,
    'duration_minutes': duration,
  };
}

Map<String, dynamic> detailsJson(Map<String, dynamic> summary) {
  return {
    ...summary,
    'description': 'إبحار هادئ على طول الساحل.',
    'description_en': 'A relaxed evening sail along the coast.',
    'operator_name': 'شراع الأفق',
    'operator_name_en': 'Horizon Sail',
    'marina_maps_url': 'https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8?g_st=iw',
  };
}

final sampleTrips = [
  tripJson(),
  tripJson(
    id: 2,
    title: 'رحلة صيد صباحية في أعماق البحر',
    titleEn: 'Deep Sea Fishing Morning',
    tripType: 'fishing',
    price: '900.00',
    capacity: 6,
    marina: 'مرسى البضيع، الكورنيش الجنوبي، جدة',
    marinaEn: 'Al Budai Marina, South Corniche, Jeddah',
    start: '05:00:00',
    end: '10:00:00',
    duration: 300,
    coverImage: 'fishing_trawler_open_sea.jpg',
  ),
  tripJson(
    id: 3,
    title: 'رحلة غوص في الشعاب المرجانية',
    titleEn: 'Coral Reef Diving Trip',
    tripType: 'diving',
    price: '350.00',
    capacity: 8,
    marina: 'مرسى مستورة، مستورة',
    marinaEn: 'Mastoorah Marina, Mastoorah',
    start: '08:00:00',
    end: '12:30:00',
    duration: 270,
    coverImage: 'diving_boats_island.jpg',
  ),
];

http.Response jsonResponse(Object body, [int statusCode = 200]) {
  return http.Response.bytes(utf8.encode(jsonEncode(body)), statusCode,
      headers: {'content-type': 'application/json'});
}

http.Response tripRoutes(
  http.Request request, {
  List<Map<String, dynamic>>? trips,
  int tripsStatus = 200,
  int healthStatus = 200,
}) {
  final listed = trips ?? sampleTrips;
  final path = request.url.path;
  if (path == '/health') {
    return jsonResponse({'status': healthStatus == 200 ? 'ok' : 'error'}, healthStatus);
  }
  if (path == '/trips') {
    return jsonResponse(tripsStatus == 200 ? listed : {'detail': 'Service temporarily unavailable'}, tripsStatus);
  }
  final id = int.tryParse(path.replaceFirst('/trips/', ''));
  final match = listed.where((trip) => trip['id'] == id);
  return match.isEmpty ? jsonResponse({'detail': 'Trip not found'}, 404) : jsonResponse(detailsJson(match.first));
}

ApiClient fakeApiClient({
  List<Map<String, dynamic>>? trips,
  int tripsStatus = 200,
  int healthStatus = 200,
  void Function(Uri url)? onRequest,
}) {
  return ApiClient(
    baseUrl: testBaseUrl,
    httpClient: MockClient((request) async {
      onRequest?.call(request.url);
      return tripRoutes(request, trips: trips, tripsStatus: tripsStatus, healthStatus: healthStatus);
    }),
  );
}

const testIdToken = 'test-id-token';

/// The token Firebase issues once the account's email is verified (its `email_verified` claim is true).
const verifiedIdToken = 'test-id-token-verified';

/// Stands in for Firebase Authentication: keeps accounts in memory and can be told to fail
/// or to hold a request open, so the app's own session and form logic can be tested.
class FakeAuthService implements AuthService {
  FakeAuthService({bool signedIn = false, Map<String, String>? accounts})
      : _signedIn = signedIn,
        accounts = accounts ?? {};

  final Map<String, String> accounts;
  final _changes = StreamController<bool>.broadcast();
  bool _signedIn;
  AuthFailure? nextFailure;

  /// Makes every token request fail, as for a disabled or deleted account.
  AuthFailure? idTokenFailure;
  Completer<void>? pending;

  /// Held open to imitate Firebase still restoring the saved session when the app starts.
  Completer<void>? restoring;
  final signInAttempts = <(String, String)>[];
  final registerAttempts = <(String, String)>[];

  /// Whether the user has opened the verification link. As with Firebase, the local account data
  /// only learns this through [reloadUser], and the token only through a forced refresh after that.
  bool emailVerifiedOnServer = false;
  bool _emailVerifiedLocally = false;
  bool _tokenShowsVerified = false;
  int reloadCalls = 0;
  int verificationEmailsSent = 0;

  @override
  Stream<bool> signedInChanges() async* {
    await restoring?.future;
    yield _signedIn;
    yield* _changes.stream;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    signInAttempts.add((email, password));
    await _respond();
    if (accounts[email] != password) {
      throw const AuthException(AuthFailure.invalidCredentials);
    }
    _setSignedIn(true);
  }

  @override
  Future<void> register({required String email, required String password}) async {
    registerAttempts.add((email, password));
    await _respond();
    if (accounts.containsKey(email)) {
      throw const AuthException(AuthFailure.emailInUse);
    }
    accounts[email] = password;
    verificationEmailsSent++;
    _setSignedIn(true);
  }

  @override
  Future<String> idToken({bool forceRefresh = false}) async {
    if (!_signedIn) {
      throw const AuthException(AuthFailure.sessionExpired);
    }
    if (idTokenFailure != null) {
      throw AuthException(idTokenFailure!);
    }
    if (forceRefresh) {
      _tokenShowsVerified = _emailVerifiedLocally;
    }
    return _tokenShowsVerified ? verifiedIdToken : testIdToken;
  }

  @override
  Future<void> reloadUser() async {
    reloadCalls++;
    await _respond();
    _emailVerifiedLocally = emailVerifiedOnServer;
  }

  @override
  Future<void> sendEmailVerification() async {
    await _respond();
    verificationEmailsSent++;
  }

  @override
  Future<void> signOut() async => _setSignedIn(false);

  Future<void> _respond() async {
    await pending?.future;
    final failure = nextFailure;
    if (failure != null) {
      nextFailure = null;
      throw AuthException(failure);
    }
  }

  void _setSignedIn(bool value) {
    _signedIn = value;
    _changes.add(value);
  }
}

Map<String, dynamic> profileJson({
  String role = 'customer',
  String fullName = 'Sara Test',
  bool emailVerified = false,
}) {
  return {
    'full_name': fullName,
    'email': 'sara@example.com',
    'role': role,
    'email_verified': emailVerified,
    'business_name': role == 'boat_owner' ? 'Red Sea Boats' : null,
    'verified_operator': role == 'boat_owner' ? false : null,
  };
}

/// Fake MarineGo API for account endpoints. Like the real server, it rejects requests
/// without the bearer token and decides access from the stored role, not from the app.
class FakeBackend {
  FakeBackend({this.profile});

  Map<String, dynamic>? profile;
  int? profileStatus;

  /// Error status for `POST /me` only, to simulate a profile save that fails after the Firebase account exists.
  int? createStatus;

  /// Makes account requests fail as if the server could not be reached at all.
  bool offline = false;
  Completer<void>? responseGate;
  final createdProfiles = <Map<String, dynamic>>[];

  late final client = ApiClient(baseUrl: testBaseUrl, httpClient: MockClient(_handle));

  Future<http.Response> _handle(http.Request request) async {
    final path = request.url.path;
    if (!['/me', '/owner/summary', '/admin/summary'].contains(path)) {
      return tripRoutes(request);
    }
    await responseGate?.future;
    if (offline) {
      throw http.ClientException('Connection refused', request.url);
    }
    final token = request.headers['Authorization'];
    if (token != 'Bearer $testIdToken' && token != 'Bearer $verifiedIdToken') {
      return jsonResponse({'detail': 'Invalid or missing authentication token'}, 401);
    }
    // Like the real server, the verified flag comes from the token's claim, never from the app.
    final emailVerified = token == 'Bearer $verifiedIdToken';
    if (profileStatus != null) {
      return jsonResponse({'detail': 'error'}, profileStatus!);
    }
    if (path == '/me' && request.method == 'POST') {
      if (createStatus != null) {
        return jsonResponse({'detail': 'error'}, createStatus!);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      createdProfiles.add(body);
      profile = {
        ...profileJson(role: body['role'] as String, fullName: body['full_name'] as String),
        'business_name': body['business_name'],
      };
      return jsonResponse(profile!, 201);
    }
    final current = profile;
    if (current == null) {
      return path == '/me'
          ? jsonResponse({'detail': 'Profile not found'}, 404)
          : jsonResponse({'detail': 'Complete your MarineGo profile first'}, 403);
    }
    return switch (path) {
      '/me' => jsonResponse({...current, 'email_verified': current['email_verified'] == true || emailVerified}),
      '/owner/summary' when current['role'] == 'boat_owner' => jsonResponse({
          'business_name': current['business_name'],
          'verified_operator': false,
          'listing_counts': {'draft': 1, 'pending_review': 2, 'approved': 0, 'rejected': 0, 'archived': 0},
        }),
      '/admin/summary' when current['role'] == 'administrator' => jsonResponse({
          'users_by_role': {'customer': 7, 'boat_owner': 3, 'administrator': 1},
          'listings_pending_review': 4,
          'documents_pending_review': 5,
        }),
      _ => jsonResponse({'detail': 'You do not have permission for this action'}, 403),
    };
  }
}

Future<void> pumpApp(
  WidgetTester tester, {
  Size size = const Size(400, 2400),
  ApiClient? apiClient,
  AuthService? authService,
  bool authConfigured = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final client = apiClient ?? fakeApiClient();
  final auth = AuthController(
    authService: authConfigured ? authService ?? FakeAuthService() : null,
    apiClient: client,
  );
  await tester.pumpWidget(MarineGoApp(apiClient: client, auth: auth));
  await tester.pumpAndSettle();
}

Widget localizedTestApp(Widget child, {Locale locale = const Locale('ar')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: Scaffold(body: child),
  );
}
