import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marinego/app.dart';
import 'package:marinego/l10n/app_localizations.dart';
import 'package:marinego/l10n/booking_messages.dart' show holdExpiredDetail, tripSuspendedDetail;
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
  String? bookingType,
}) {
  return {
    'id': id,
    'booking_type': bookingType,
    'is_bookable': !isShowcase && bookingType != null,
    'title': title,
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
    'amenities': ['drinks', 'shaded_seating'],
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
    tripType: 'diving',
    price: '350.00',
    capacity: 8,
    marina: 'نادي جدة لليخوت، أبحر، جدة',
    marinaEn: 'Jeddah Yacht Club & Marina, Obhur, Jeddah',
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
    if (tripsStatus != 200) {
      return jsonResponse({'detail': 'Service temporarily unavailable'}, tripsStatus);
    }
    return jsonResponse(searchTrips(listed, request.url.queryParameters));
  }
  if (path == '/trips/filters') {
    return jsonResponse(filterOptionsJson(listed));
  }
  final segments = request.url.pathSegments;
  final id = segments.length >= 2 ? int.tryParse(segments[1]) : null;
  final match = listed.where((trip) => trip['id'] == id);
  if (match.isEmpty) {
    return jsonResponse({'detail': 'Trip not found'}, 404);
  }
  if (segments.length == 3 && segments[2] == 'availability') {
    return availabilityResponse(match.first, request.url.queryParameters, const []);
  }
  if (segments.length == 3 && segments[2] == 'weather') {
    return jsonResponse(weatherJson(request.url.queryParameters));
  }
  return jsonResponse(detailsJson(match.first));
}

/// A `GET /trips/{id}/weather` answer like the backend's: an assessed calm forecast for the requested date
/// (the fake first bookable day when none is given), with the recommendation in the requested language.
Map<String, dynamic> weatherJson(
  Map<String, String> query, {
  String status = 'ASSESSED',
  String risk = 'LOWER_RISK',
  bool retryable = false,
}) {
  final date = query['date'] ?? isoDate(fakeBookableFrom);
  final assessed = status == 'ASSESSED';
  return {
    'requested_date': date,
    'departure_at': '${date}T14:00:00Z',
    'return_at': '${date}T17:00:00Z',
    'status': status,
    'retryable': retryable,
    'overall_risk': assessed ? risk : 'UNKNOWN',
    'ai': assessed
        ? {
            'risk': risk,
            'high_risk_probability': 0.01,
            'recommendation': query['recommendation'] == 'false'
                ? null
                : query['language'] == 'en'
                    ? 'No notable concerns are forecast.'
                    : 'لا تُظهر التوقعات ما يدعو للقلق.',
            'model': 'Qwen3-8B + MarineGo QLoRA v2',
          }
        : null,
    'source_attribution': 'Weather data by Open-Meteo.com (CC BY 4.0), https://open-meteo.com/',
    'retrieved_at': '${date}T09:00:00Z',
    'stale': false,
    'forecast_location': {'reference_name': 'Red Sea Marina, North Obhur, Jeddah', 'approximate': false},
    'measurements': [
      for (final hour in [14, 15, 16, 17])
        {
          'time': '${date}T$hour:00:00Z',
          'temperature_c': 26.0 + hour - 14,
          'wind_speed_kmh': 12.0,
          'wind_gusts_kmh': 18.0,
          'wave_height_m': 0.4,
          'precipitation_mm': 0.0,
        },
    ],
  };
}

/// Mirrors the filters of backend/app/trips.py, so the app's filters are tested against server behaviour.
List<Map<String, dynamic>> searchTrips(List<Map<String, dynamic>> trips, Map<String, String> query) {
  bool contains(Object? text, String term) => text is String && text.toLowerCase().contains(term.toLowerCase());
  final q = query['q'];
  return [
    for (final trip in trips)
      if ((q == null ||
              contains(trip['title'], q) ||
              contains(trip['marina_name'], q) ||
              contains(trip['marina_name_en'], q)) &&
          (query['trip_type'] == null || trip['trip_type'] == query['trip_type']) &&
          (query['booking_type'] == null || trip['booking_type'] == query['booking_type']) &&
          (query['marina'] == null ||
              trip['marina_name'] == query['marina'] ||
              trip['marina_name_en'] == query['marina']) &&
          (query['min_price'] == null || num.parse(trip['price_sar'] as String) >= num.parse(query['min_price']!)) &&
          (query['max_price'] == null || num.parse(trip['price_sar'] as String) <= num.parse(query['max_price']!)) &&
          (query['min_capacity'] == null || (trip['capacity'] as int) >= int.parse(query['min_capacity']!)))
        trip,
  ];
}

Map<String, dynamic> filterOptionsJson(List<Map<String, dynamic>> trips) {
  final prices = [for (final trip in trips) num.parse(trip['price_sar'] as String)]..sort();
  final marinas = <String, Map<String, dynamic>>{
    for (final trip in trips)
      trip['marina_name'] as String: {'name': trip['marina_name'], 'name_en': trip['marina_name_en']},
  };
  return {
    'marinas': marinas.values.toList(),
    'trip_types': {for (final trip in trips) trip['trip_type'] as String}.toList()..sort(),
    'min_price_sar': prices.isEmpty ? null : prices.first.toStringAsFixed(2),
    'max_price_sar': prices.isEmpty ? null : prices.last.toStringAsFixed(2),
    'max_capacity':
        trips.isEmpty ? null : trips.map((trip) => trip['capacity'] as int).reduce((a, b) => a > b ? a : b),
  };
}

/// The fake server's booking window: fixed dates, so tests do not depend on the real clock.
final fakeBookableFrom = DateTime(2035, 12, 1);
final fakeBookableUntil = DateTime(2036, 1, 29);

String isoDate(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

bool _onDeparture(Map<String, dynamic> booking, int tripId, String date) =>
    booking['trip_id'] == tripId &&
    (booking['departure_at'] as String).startsWith(date) &&
    booking['status'] != 'cancelled';

/// Mirrors backend/app/bookings.py and its two booking strategies.
http.Response availabilityResponse(
  Map<String, dynamic> trip,
  Map<String, String> query,
  List<Map<String, dynamic>> bookings,
) {
  if (trip['is_bookable'] != true) {
    return jsonResponse({'detail': 'This trip cannot be booked'}, 409);
  }
  final date = query['date'] ?? isoDate(fakeBookableFrom);
  final day = DateTime.parse(date);
  if (day.isBefore(fakeBookableFrom) || day.isAfter(fakeBookableUntil)) {
    return jsonResponse({'detail': 'Choose a departure date in the booking window'}, 422);
  }
  final tripId = trip['id'] as int;
  final capacity = trip['capacity'] as int;
  final charter = trip['booking_type'] == 'full_charter';
  final active = bookings.where((booking) => _onDeparture(booking, tripId, date));
  final reserved = active.fold(0, (sum, booking) => sum + (booking['seat_count'] as int));
  final chartered = active.any((booking) => booking['booking_type'] == 'full_charter');
  final free = chartered ? 0 : capacity - reserved;
  final String? reason;
  final int maxParty;
  if (chartered) {
    (reason, maxParty) = ('chartered', 0);
  } else if (charter && reserved > 0) {
    (reason, maxParty) = ('has_shared_bookings', 0);
  } else if (free <= 0) {
    (reason, maxParty) = ('sold_out', 0);
  } else {
    (reason, maxParty) = (null, charter ? capacity : free);
  }
  final seats = query['seats'] == null ? null : int.parse(query['seats']!);
  if (seats != null && (seats < 1 || seats > capacity)) {
    return jsonResponse({'detail': 'This boat takes at most $capacity passengers'}, 422);
  }
  final price = num.parse(trip['price_sar'] as String);
  return jsonResponse({
    'trip_id': tripId,
    'date': date,
    'departure_at': '${date}T${trip['start_time']}+03:00',
    'return_at': '${date}T${trip['end_time']}+03:00',
    'booking_type': trip['booking_type'],
    'pricing_unit': charter ? 'per_boat' : 'per_seat',
    'unit_price_sar': price.toStringAsFixed(2),
    'capacity': capacity,
    'available': reason == null,
    'remaining_seats': free < 0 ? 0 : free,
    'max_party_size': maxParty,
    'unavailable_reason': reason,
    'bookable_from': isoDate(fakeBookableFrom),
    'bookable_until': isoDate(fakeBookableUntil),
    'quote': seats == null
        ? null
        : {
            'seat_count': seats,
            'total_price_sar': (charter ? price : price * seats).toStringAsFixed(2),
            'can_book': reason == null && seats <= maxParty,
          },
  });
}

/// A bookable trip for booking tests: real (not showcase) and sold per seat unless [bookingType] says otherwise.
Map<String, dynamic> bookableTripJson({
  int id = 10,
  String bookingType = 'shared',
  int capacity = 10,
  String price = '150.00',
  String title = 'رحلة غروب عائلية',
}) {
  return tripJson(
    id: id,
    title: title,
    price: price,
    capacity: capacity,
    isShowcase: false,
    bookingType: bookingType,
  );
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

/// One of the customer's bookings as `/bookings` returns it (plus the request ID the fake server keeps).
Map<String, dynamic> bookingJson({
  int id = 900,
  String status = 'pending',
  String departure = '2035-12-05T17:00:00+03:00',
  bool canCancel = true,
  String title = 'رحلة غروب عائلية',
  String bookingType = 'shared',
  int seatCount = 2,
  int passengersSubmitted = 0,
  bool? canEditPassengers,
  String? paymentStatus,
  bool canPay = false,
  bool canConfirmCompletion = false,
  bool canDispute = false,
  bool ownerConfirmed = false,
  bool disputed = false,
  int? holdSecondsLeft,
  bool holdExpired = false,
  bool tripVerified = true,
  bool completionOnHold = false,
}) {
  final charter = bookingType == 'full_charter';
  final total = charter ? '1200.00' : '${150 * seatCount}.00';
  return {
    'id': id,
    'request_id': 'r-$id',
    'trip_id': 10,
    'trip_title': title,
    'marina_name': 'مرسى البحر الأحمر',
    'marina_name_en': 'Red Sea Marina',
    'cover_image': 'leisure_sunset_sailboat.jpg',
    'booking_type': bookingType,
    'pricing_unit': charter ? 'per_boat' : 'per_seat',
    'departure_at': departure,
    'return_at': departure.replaceFirst('17:00', '20:00'),
    'seat_count': seatCount,
    'unit_price_sar': charter ? '1200.00' : '150.00',
    'total_price_sar': total,
    'status': status,
    'created_at': '2035-11-20T09:00:00Z',
    'cancelled_at': status == 'cancelled' ? '2035-11-21T09:00:00Z' : null,
    'can_cancel': canCancel,
    'passengers_submitted': passengersSubmitted,
    'can_edit_passengers': canEditPassengers ?? canCancel,
    'payment': paymentJson(
      status: paymentStatus ?? switch (status) { 'confirmed' => 'held', 'completed' => 'released', _ => 'pending' },
      amount: total,
      tripEndsAt: departure.replaceFirst('17:00', '20:00'),
      ownerConfirmed: ownerConfirmed,
      disputed: disputed,
    ),
    'can_pay': canPay,
    'can_confirm_completion': canConfirmCompletion,
    'can_dispute': canDispute,
    'hold_expires_at': holdSecondsLeft == null
        ? null
        : DateTime.now().toUtc().add(Duration(seconds: holdSecondsLeft)).toIso8601String(),
    'hold_seconds_left': holdSecondsLeft,
    'hold_expired': holdExpired,
    'trip_verified': tripVerified,
    'completion_on_hold': completionOnHold,
  };
}

/// The 409 the fake server answers when a payment action is not allowed in the booking's current state.
const escrowConflictDetail = 'The booking or its simulated payment does not allow this action now';

/// A simulated payment as the customer sees it. The owner's view ([ownerPaymentJson]) has no amount.
Map<String, dynamic> paymentJson({
  String status = 'pending',
  String amount = '300.00',
  String tripEndsAt = '2035-12-05T20:00:00+03:00',
  bool ownerConfirmed = false,
  bool disputed = false,
}) => {
      'simulated': true,
      'status': status,
      'amount_sar': amount,
      'trip_ends_at': tripEndsAt,
      'owner_confirmed_at': ownerConfirmed ? '2035-12-05T20:30:00+03:00' : null,
      'customer_confirmed_at': status == 'released' ? '2035-12-05T21:00:00+03:00' : null,
      'disputed_at': disputed ? '2035-12-05T21:00:00+03:00' : null,
      'dispute_reason': disputed ? 'The boat never left' : null,
    };

Map<String, dynamic> ownerPaymentJson({
  String status = 'pending',
  bool ownerConfirmed = false,
  bool disputed = false,
}) => {
      'simulated': true,
      'status': status,
      'trip_ends_at': '2035-12-05T20:00:00+03:00',
      'owner_confirmed_at': ownerConfirmed ? '2035-12-05T20:30:00+03:00' : null,
      'disputed': disputed,
    };

/// Fake MarineGo API for account endpoints. Like the real server, it rejects requests
/// without the bearer token and decides access from the stored role, not from the app.
class FakeBackend {
  FakeBackend({this.profile, List<Map<String, dynamic>>? trips}) : trips = trips ?? sampleTrips;

  Map<String, dynamic>? profile;

  /// Trips `GET /trips` returns, filtered like the server does.
  final List<Map<String, dynamic>> trips;

  /// The signed-in customer's bookings, as the server stores them (with the request ID).
  final bookings = <Map<String, dynamic>>[];

  /// Seats booked by other customers, by "tripId/YYYY-MM-DD". They count towards availability only.
  final otherCustomersSeats = <String, int>{};

  /// Every booking request as "METHOD /path", every create body, and the query of every trip search.
  final bookingRequests = <String>[];
  final bookingBodies = <Map<String, dynamic>>[];
  final tripQueries = <Map<String, String>>[];

  /// Error status and detail for `POST /bookings` only.
  int? createBookingStatus;
  String? createBookingDetail;

  /// Error status for `GET /bookings` only.
  int? bookingsStatus;

  /// Error status for `GET /trips/{id}/availability` only.
  int? availabilityStatus;

  /// Saved passengers by booking ID, as the server stores them, and the version of each list.
  final passengerLists = <int, List<Map<String, dynamic>>>{};
  final passengerVersions = <int, int>{};

  /// Every passenger list the app sent with `PUT /bookings/{id}/passengers`.
  final passengerBodies = <Map<String, dynamic>>[];

  /// Error status (and detail) for `GET` or `PUT /bookings/{id}/passengers` only.
  int? passengersStatus;
  int? savePassengersStatus;
  String? savePassengersDetail;
  var _nextPassengerId = 1;

  /// What `GET /owner/listings/{id}/manifest` returns, by listing ID. Listings without one have no bookings.
  final manifests = <int, Map<String, dynamic>>{};
  int? manifestStatus;

  /// Reasons sent with `POST /bookings/{id}/dispute` and `POST /owner/bookings/{id}/cancel`, and every owner
  /// booking action as "METHOD /path".
  final disputeBodies = <Map<String, dynamic>>[];
  final ownerCancelBodies = <Map<String, dynamic>>[];
  final ownerBookingRequests = <String>[];

  /// Error status for the owner booking actions only.
  int? ownerBookingStatus;

  /// Saves the next booking, then fails as if the response was lost on the way back.
  bool loseNextBookingResponse = false;

  /// `POST /bookings/{id}/pay` answers that the time to pay has run out, as the server does when its clock is ahead
  /// of the device's.
  bool payHoldExpired = false;

  /// Mirrors app/bookings.py: an unpaid booking whose hold has run out is shown as cancelled by expiry.
  static void _expire(Map<String, dynamic> booking) {
    booking
      ..['status'] = 'cancelled'
      ..['cancelled_at'] = booking['hold_expires_at']
      ..['hold_expires_at'] = null
      ..['hold_seconds_left'] = null
      ..['hold_expired'] = true
      ..['can_cancel'] = false
      ..['can_edit_passengers'] = false
      ..['can_pay'] = false;
    (booking['payment'] as Map<String, dynamic>)['status'] = 'cancelled';
  }

  /// Mirrors app/bookings.py: the seconds left are counted again for every answer.
  static void _expireIfDue(Map<String, dynamic> booking) {
    final expiresAt = booking['hold_expires_at'] as String?;
    if (booking['status'] != 'pending' || expiresAt == null) {
      return;
    }
    final left = DateTime.parse(expiresAt).difference(DateTime.now());
    if (left <= Duration.zero) {
      _expire(booking);
    } else {
      booking['hold_seconds_left'] = (left.inMilliseconds + 999) ~/ 1000;
    }
  }
  var _nextBookingId = 500;
  int? profileStatus;

  /// Error status for `POST /me` only, to simulate a profile save that fails after the Firebase account exists.
  int? createStatus;

  /// Makes account requests fail as if the server could not be reached at all.
  bool offline = false;
  Completer<void>? responseGate;
  final createdProfiles = <Map<String, dynamic>>[];

  late final client = ApiClient(baseUrl: testBaseUrl, httpClient: MockClient(handle));

  /// The signed-in owner's listings, newest first, as `GET /owner/listings` returns them.
  final ownerListings = <Map<String, dynamic>>[];

  /// Bodies sent to create (`POST`) or edit (`PUT`) a listing.
  final listingBodies = <Map<String, dynamic>>[];

  /// Every owner listing request as "METHOD /path".
  final listingRequests = <String>[];

  /// Error status for `GET /owner/listings` only.
  int? listingsStatus;

  /// Error status and detail for every listing change (create, edit, status actions, delete).
  int? changeStatus;
  String? changeDetail;
  int? marinasStatus;
  var _nextListingId = 100;

  /// Query parameters of every `GET /trips/{id}/weather` request.
  final weatherQueries = <Map<String, String>>[];

  /// Makes the weather requests that ask for the AI recommendation fail.
  bool weatherRecommendationFails = false;

  /// Makes every weather request fail, as when the server cannot be reached or does not answer in time.
  bool weatherFails = false;

  /// The `status` and `retryable` of every weather answer, for the assessments the server could not make.
  String weatherStatus = 'ASSESSED';
  bool weatherRetryable = false;

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.startsWith('/trips')) {
      if (path == '/trips') {
        tripQueries.add(request.url.queryParameters);
      }
      final segments = request.url.pathSegments;
      if (segments.length == 3 && segments[2] == 'weather') {
        weatherQueries.add(request.url.queryParameters);
        if (weatherFails ||
            (weatherRecommendationFails && request.url.queryParameters['recommendation'] != 'false')) {
          return jsonResponse({'detail': 'Service temporarily unavailable'}, 503);
        }
        if (weatherStatus != 'ASSESSED') {
          return jsonResponse(
              weatherJson(request.url.queryParameters, status: weatherStatus, retryable: weatherRetryable));
        }
      }
      if (segments.length == 3 && segments[2] == 'availability') {
        final match = trips.where((trip) => trip['id'] == int.tryParse(segments[1]));
        if (match.isEmpty) {
          return jsonResponse({'detail': 'Trip not found'}, 404);
        }
        if (availabilityStatus != null) {
          return jsonResponse({'detail': 'Service temporarily unavailable'}, availabilityStatus!);
        }
        return availabilityResponse(match.first, request.url.queryParameters, _allBookings(match.first['id'] as int));
      }
      return tripRoutes(request, trips: trips);
    }
    if (path != '/me' && !path.startsWith('/owner/') && !path.startsWith('/admin/') && !path.startsWith('/bookings')) {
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
    if (path == '/owner/marinas') {
      if (current['role'] != 'boat_owner') {
        return jsonResponse({'detail': 'You do not have permission for this action'}, 403);
      }
      return marinasStatus == null ? jsonResponse(fakeMarinas) : jsonResponse({'detail': 'error'}, marinasStatus!);
    }
    if (path.startsWith('/owner/listings')) {
      return current['role'] == 'boat_owner'
          ? _listingRoutes(request)
          : jsonResponse({'detail': 'You do not have permission for this action'}, 403);
    }
    if (path.startsWith('/owner/bookings')) {
      return current['role'] == 'boat_owner'
          ? _ownerBookingRoutes(request)
          : jsonResponse({'detail': 'You do not have permission for this action'}, 403);
    }
    if (['/owner/documents', '/owner/boats', '/owner/captains'].any(path.startsWith)) {
      return current['role'] == 'boat_owner'
          ? _verificationRoutes(request)
          : jsonResponse({'detail': 'You do not have permission for this action'}, 403);
    }
    if (path.startsWith('/admin/') && path != '/admin/summary') {
      return current['role'] == 'administrator'
          ? _adminRoutes(request)
          : jsonResponse({'detail': 'You do not have permission for this action'}, 403);
    }
    if (path.startsWith('/bookings')) {
      return current['role'] == 'customer'
          ? _bookingRoutes(request)
          : jsonResponse({'detail': 'You do not have permission for this action'}, 403);
    }
    return switch (path) {
      '/me' => jsonResponse({...current, 'email_verified': current['email_verified'] == true || emailVerified}),
      '/owner/summary' when current['role'] == 'boat_owner' => jsonResponse({
          'business_name': current['business_name'],
          'verified_operator': ownerVerificationStatus == 'verified',
          'verification_status': ownerVerificationStatus,
          'listing_counts': {'draft': 1, 'published': 2, 'archived': 0, 'suspended': 0},
        }),
      '/admin/summary' when current['role'] == 'administrator' =>
        summaryStatus == null ? jsonResponse(adminSummary) : jsonResponse({'detail': 'error'}, summaryStatus!),
      _ => jsonResponse({'detail': 'You do not have permission for this action'}, 403),
    };
  }

  /// The customer's bookings plus the seats other customers hold, for availability.
  List<Map<String, dynamic>> _allBookings(int tripId) {
    final bookingType = trips.firstWhere((trip) => trip['id'] == tripId)['booking_type'];
    return [
      ...bookings,
      for (final MapEntry(:key, :value) in otherCustomersSeats.entries)
        if (key.startsWith('$tripId/'))
          {
            'trip_id': tripId,
            'departure_at': '${key.split('/')[1]}T00:00:00+03:00',
            'seat_count': value,
            'status': 'pending',
            'booking_type': bookingType,
          },
    ];
  }

  /// Mirrors backend/app/routers/bookings.py: the price and status are set here, never taken from the app.
  http.Response _bookingRoutes(http.Request request) {
    final segments = request.url.pathSegments;
    bookingRequests.add('${request.method} ${request.url.path}');
    bookings.forEach(_expireIfDue);
    if (segments.length == 1 && request.method == 'GET') {
      if (bookingsStatus != null) {
        return jsonResponse({'detail': 'error'}, bookingsStatus!);
      }
      final sorted = [...bookings]
        ..sort((a, b) => (b['departure_at'] as String).compareTo(a['departure_at'] as String));
      return jsonResponse([for (final booking in sorted) _publicBooking(booking)]);
    }
    if (segments.length == 1) {
      return _createBooking(jsonDecode(request.body) as Map<String, dynamic>);
    }
    final id = int.tryParse(segments[1]);
    final booking = bookings.where((item) => item['id'] == id).firstOrNull;
    if (booking == null) {
      return jsonResponse({'detail': 'Booking not found'}, 404);
    }
    if (segments.length == 3 && segments[2] == 'passengers') {
      return _passengerRoutes(request, booking);
    }
    final payment = booking['payment'] as Map<String, dynamic>;
    if (segments.length == 3 && segments[2] == 'cancel' && booking['status'] != 'cancelled') {
      if (booking['can_cancel'] != true) {
        return jsonResponse({'detail': 'Only upcoming pending or confirmed bookings can be cancelled'}, 409);
      }
      booking
        ..['status'] = 'cancelled'
        ..['cancelled_at'] = '2026-11-29T12:00:00Z'
        ..['can_cancel'] = false
        ..['can_edit_passengers'] = false
        ..['can_pay'] = false;
      payment['status'] = payment['status'] == 'held' ? 'refunded' : 'cancelled';
    }
    // Mirrors app/escrow.py: a trip whose listing, owner or boat is suspended cannot be
    // confirmed.
    if (segments.length == 3 && segments[2] == 'confirm-completion' && booking['completion_on_hold'] == true) {
      return jsonResponse({'detail': tripSuspendedDetail}, 409);
    }
    if (segments.length == 3 && segments[2] == 'pay' && payHoldExpired) {
      _expire(booking);
      return jsonResponse({'detail': holdExpiredDetail}, 409);
    }
    // Mirrors backend/app/escrow.py: each action is allowed only when the server said so.
    if (segments.length == 3 && const ['pay', 'confirm-completion', 'dispute'].contains(segments[2])) {
      final allowed = switch (segments[2]) {
        'pay' => booking['can_pay'] == true || payment['status'] == 'held',
        'confirm-completion' => booking['can_confirm_completion'] == true || payment['status'] == 'released',
        _ => booking['can_dispute'] == true || payment['disputed_at'] != null,
      };
      if (!allowed) {
        return jsonResponse({'detail': escrowConflictDetail}, 409);
      }
      switch (segments[2]) {
        case 'pay':
          booking
            ..['status'] = 'confirmed'
            ..['can_pay'] = false;
          payment['status'] = 'held';
        case 'confirm-completion':
          booking
            ..['status'] = 'completed'
            ..['can_cancel'] = false
            ..['can_confirm_completion'] = false
            ..['can_dispute'] = false;
          payment
            ..['status'] = 'released'
            ..['customer_confirmed_at'] = payment['customer_confirmed_at'] ?? '2035-12-05T21:00:00+03:00';
        default:
          booking
            ..['can_confirm_completion'] = false
            ..['can_dispute'] = false;
          disputeBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
          payment
            ..['disputed_at'] = payment['disputed_at'] ?? '2035-12-05T21:00:00+03:00'
            ..['dispute_reason'] = payment['dispute_reason'] ?? disputeBodies.last['reason'];
      }
    }
    return jsonResponse(_publicBooking(booking));
  }

  http.Response _createBooking(Map<String, dynamic> body) {
    bookingBodies.add(body);
    if (createBookingStatus != null) {
      return jsonResponse({'detail': createBookingDetail ?? 'error'}, createBookingStatus!);
    }
    final previous = bookings.where((booking) => booking['request_id'] == body['request_id']).firstOrNull;
    if (previous != null) {
      return jsonResponse(_publicBooking(previous));
    }
    final trip = trips.where((item) => item['id'] == body['trip_id']).firstOrNull;
    if (trip == null) {
      return jsonResponse({'detail': 'Trip not found'}, 404);
    }
    final checked = availabilityResponse(
      trip,
      {'date': body['departure_date'] as String, 'seats': '${body['seat_count']}'},
      _allBookings(trip['id'] as int),
    );
    final availability = jsonDecode(checked.body) as Map<String, dynamic>;
    if (checked.statusCode != 200) {
      return jsonResponse(availability, checked.statusCode);
    }
    final quote = availability['quote'] as Map<String, dynamic>;
    if (quote['can_book'] != true) {
      final detail = switch (availability['unavailable_reason']) {
        'sold_out' => 'This departure is sold out',
        'chartered' => 'This departure has been chartered',
        'has_shared_bookings' => 'This departure already has passengers and cannot be chartered',
        _ => 'Not enough seats are left on this departure',
      };
      return jsonResponse({'detail': detail}, 409);
    }
    final booking = <String, dynamic>{
      'id': _nextBookingId++,
      'request_id': body['request_id'],
      'trip_id': trip['id'],
      'trip_title': trip['title'],
      'marina_name': trip['marina_name'],
      'marina_name_en': trip['marina_name_en'],
      'cover_image': trip['cover_image'],
      'booking_type': trip['booking_type'],
      'pricing_unit': availability['pricing_unit'],
      'departure_at': availability['departure_at'],
      'return_at': availability['return_at'],
      'seat_count': body['seat_count'],
      'unit_price_sar': availability['unit_price_sar'],
      'total_price_sar': quote['total_price_sar'],
      'status': 'pending',
      'created_at': '2026-11-29T09:00:00Z',
      'cancelled_at': null,
      'can_cancel': true,
      'passengers_submitted': 0,
      'can_edit_passengers': true,
      'payment': paymentJson(
        amount: quote['total_price_sar'] as String,
        tripEndsAt: availability['return_at'] as String,
      ),
      'can_pay': false,
      'can_confirm_completion': false,
      'can_dispute': false,
    };
    bookings.add(booking);
    if (loseNextBookingResponse) {
      loseNextBookingResponse = false;
      throw http.ClientException('Connection reset after the booking was saved');
    }
    return jsonResponse(_publicBooking(booking), 201);
  }

  /// Mirrors backend/app/passengers.py: the seat count, type and status come from the stored booking, never
  /// from the app, and a save from an outdated version is refused.
  http.Response _passengerRoutes(http.Request request, Map<String, dynamic> booking) {
    final id = booking['id'] as int;
    final saved = passengerLists[id] ?? const [];
    final seats = booking['seat_count'] as int;
    if (request.method == 'PUT') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      passengerBodies.add(body);
      if (savePassengersStatus != null) {
        return jsonResponse({'detail': savePassengersDetail ?? 'error'}, savePassengersStatus!);
      }
      if (booking['can_edit_passengers'] != true) {
        return jsonResponse(
            {'detail': 'Passenger details can only be changed for upcoming bookings that are not cancelled'}, 409);
      }
      if (body['expected_version'] != (passengerVersions[id] ?? 0)) {
        return jsonResponse({'detail': 'The passenger details were changed elsewhere. Reload them and try again.'}, 409);
      }
      final entries = (body['passengers'] as List).cast<Map<String, dynamic>>();
      final known = {for (final passenger in saved) passenger['id']};
      if (entries.length > seats) {
        return jsonResponse({'detail': 'This booking has room for $seats passengers'}, 422);
      }
      if (entries.any((entry) => entry['id'] != null && !known.contains(entry['id']))) {
        return jsonResponse({'detail': 'A passenger in the list does not belong to this booking'}, 422);
      }
      if (entries.map((entry) => entry['id_number']).toSet().length != entries.length) {
        return jsonResponse({'detail': 'Each passenger needs a different ID number'}, 422);
      }
      final next = [
        for (final entry in entries)
          {
            'id': entry['id'] ?? _nextPassengerId++,
            'full_name': entry['full_name'],
            'id_number': entry['id_number'],
            'updated_at': '2035-11-22T09:00:00Z',
          },
      ];
      passengerLists[id] = next;
      passengerVersions[id] = (passengerVersions[id] ?? 0) + 1;
      booking['passengers_submitted'] = next.length;
    } else if (passengersStatus != null) {
      return jsonResponse({'detail': 'error'}, passengersStatus!);
    }
    final current = passengerLists[id] ?? const [];
    return jsonResponse({
      'booking_id': id,
      'trip_title': booking['trip_title'],
      'booking_type': booking['booking_type'],
      'status': booking['status'],
      'departure_at': booking['departure_at'],
      'seat_count': seats,
      'submitted': current.length,
      'remaining': seats > current.length ? seats - current.length : 0,
      'complete': current.length >= seats,
      'can_edit': booking['can_edit_passengers'] == true,
      'version': passengerVersions[id] ?? 0,
      'passengers': current,
    });
  }

  /// What the server returns: the request ID stays on the server.
  static Map<String, dynamic> _publicBooking(Map<String, dynamic> booking) => {
        for (final entry in booking.entries)
          if (entry.key != 'request_id') entry.key: entry.value,
      };

  /// Mirrors backend/app/routers/owner.py: unknown IDs are 404, actions outside the allowed ones are 409.
  /// Mirrors the owner booking actions of backend/app/routers/owner.py: confirming a finished trip records the
  /// owner's confirmation only (the payment stays held), cancelling removes the booking from the list. Both
  /// answer with the listing's updated manifest.
  http.Response _ownerBookingRoutes(http.Request request) {
    ownerBookingRequests.add('${request.method} ${request.url.path}');
    if (ownerBookingStatus != null) {
      return jsonResponse({'detail': escrowConflictDetail}, ownerBookingStatus!);
    }
    final segments = request.url.pathSegments;
    final bookingId = int.parse(segments[2]);
    for (final manifest in manifests.values) {
      for (final departure in manifest['departures'] as List) {
        final bookings = (departure as Map<String, dynamic>)['bookings'] as List;
        final booking =
            bookings.cast<Map<String, dynamic>>().where((item) => item['booking_id'] == bookingId).firstOrNull;
        if (booking == null) {
          continue;
        }
        if (segments[3] == 'cancel') {
          ownerCancelBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
          bookings.remove(booking);
        } else {
          booking['can_confirm_completion'] = false;
          (booking['payment'] as Map<String, dynamic>)['owner_confirmed_at'] = '2035-12-05T20:30:00+03:00';
        }
        return jsonResponse(manifest);
      }
    }
    return jsonResponse({'detail': 'Booking not found'}, 404);
  }

  http.Response _listingRoutes(http.Request request) {
    final method = request.method;
    final segments = request.url.pathSegments;
    listingRequests.add('$method ${request.url.path}');
    if (method != 'GET' && changeStatus != null) {
      return jsonResponse({'detail': changeDetail ?? 'error'}, changeStatus!);
    }
    if (segments.length == 2) {
      if (method == 'GET') {
        return listingsStatus == null ? jsonResponse(ownerListings) : jsonResponse({'detail': 'error'}, listingsStatus!);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      listingBodies.add(body);
      // Like the server, a new listing has every required document missing.
      // Like the server, a new owner's draft cannot be published until the owner, boat and captain are verified.
      final created = withPublishBlockers(listingFromBody(_nextListingId++, body), unverifiedBlockers);
      ownerListings.insert(0, created);
      return jsonResponse(created, 201);
    }
    final id = int.parse(segments[2]);
    final index = ownerListings.indexWhere((listing) => listing['id'] == id);
    if (index < 0) {
      return jsonResponse({'detail': 'Listing not found'}, 404);
    }
    final listing = ownerListings[index];
    if (segments.length == 4 && segments[3] == 'manifest') {
      // Read-only, like backend/app/routers/owner.py.
      if (manifestStatus != null) {
        return jsonResponse({'detail': 'error'}, manifestStatus!);
      }
      return jsonResponse(manifests[id] ??
          {'listing_id': id, 'title': listing['title'], 'departures': []});
    }
    final allowed = listing['allowed_actions'] as List;
    const wrongStatus = {'detail': "This action is not allowed for the listing's current status"};
    if (segments.length == 4) {
      final action = segments[3];
      if (!allowed.contains(action)) {
        return jsonResponse(wrongStatus, 409);
      }
      const targets = {'publish': 'published', 'unpublish': 'draft', 'archive': 'archived', 'restore': 'draft'};
      return jsonResponse(ownerListings[index] = withListingStatus(listing, targets[action]!));
    }
    switch (method) {
      case 'PUT':
        if (!allowed.contains('edit')) {
          return jsonResponse(wrongStatus, 409);
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        listingBodies.add(body);
        final blockers = (listing['publish_blockers'] as List).cast<String>();
        return jsonResponse(ownerListings[index] = withPublishBlockers(listingFromBody(id, body), blockers));
      case 'DELETE':
        if (!allowed.contains('delete')) {
          return jsonResponse(wrongStatus, 409);
        }
        ownerListings.removeAt(index);
        return http.Response('', 204);
      default:
        return jsonResponse(listing);
    }
  }

  /// The counts `GET /admin/summary` returns, and an optional error status for it.
  Map<String, dynamic> adminSummary = {
    'users_by_role': {'customer': 7, 'boat_owner': 3, 'administrator': 1},
    'verification_requests': 4,
    'verified_owners': 2,
    'suspended_owners': 1,
    'registered_boats': 5,
    'boats_awaiting_approval': 1,
    'published_listings': 6,
    'suspended_listings': 2,
  };
  int? summaryStatus;

  /// `GET /admin/verification-requests`, oldest first as the server orders it.
  final verificationRequests = <Map<String, dynamic>>[];

  /// Owners with their boats, captains, document versions and history, by owner ID (`GET /admin/owners/{id}`).
  final adminOwners = <int, Map<String, dynamic>>{};

  /// Owner listings for moderation, by ID (`GET /admin/listings/{id}`).
  final moderationListings = <int, Map<String, dynamic>>{};

  /// Document files for administrators, by document ID.
  final adminFiles = <int, Uint8List>{};

  /// Every administrator request as "METHOD /path", and the bodies of decisions and suspensions.
  final adminRequests = <String>[];
  final adminBodies = <Map<String, dynamic>>[];

  /// Error status for the administrator lists only.
  int? adminListStatus;

  /// Makes the next decision fail with this status and detail, as when another administrator acted first.
  int? decisionStatus;
  String? decisionDetail;

  List<Map<String, dynamic>> get _allBoats => [
        for (final owner in adminOwners.values)
          for (final boat in (owner['registered_boats'] as List).cast<Map<String, dynamic>>())
            {...boat, 'owner_id': owner['owner_id'], 'business_name': owner['business_name']},
      ];

  /// Mirrors backend/app/routers/admin.py and the version, state and suspension rules of admin_review.py.
  http.Response _adminRoutes(http.Request request) {
    final segments = request.url.pathSegments;
    final method = request.method;
    adminRequests.add('$method ${request.url.path}');
    final resource = segments[1];
    if (segments.length == 2) {
      if (adminListStatus != null) {
        return jsonResponse({'detail': 'error'}, adminListStatus!);
      }
      return switch (resource) {
        'verification-requests' => jsonResponse(verificationRequests),
        'owners' => jsonResponse([for (final owner in adminOwners.values) ownerOverviewOf(owner)]),
        'boats' => jsonResponse(_allBoats),
        'listings' => jsonResponse([for (final listing in moderationListings.values) moderationItemOf(listing)]),
        _ => jsonResponse({'detail': 'Not found'}, 404),
      };
    }
    final id = int.parse(segments[2]);
    final body = method == 'POST' && request.body.isNotEmpty
        ? jsonDecode(request.body) as Map<String, dynamic>
        : <String, dynamic>{};
    if (method == 'POST') {
      adminBodies.add(body);
      if (decisionStatus != null) {
        final status = decisionStatus!;
        decisionStatus = null;
        return jsonResponse({'detail': decisionDetail ?? 'error'}, status);
      }
    }
    const notFound = {'detail': 'Not found'};
    const notDecidable = {'detail': 'This decision does not apply to the current state; reload and review it again'};
    const changed = {'detail': 'It changed since you opened it; reload it and review it again'};
    switch (resource) {
      case 'documents':
        final owner = adminOwners.values.where((owner) => _documentsOf(owner).any((doc) => doc['id'] == id)).firstOrNull;
        if (owner == null) {
          return jsonResponse({'detail': 'Document not found'}, 404);
        }
        final documents = _documentsOf(owner);
        final index = documents.indexWhere((doc) => doc['id'] == id);
        final document = documents[index];
        if (segments.length == 4 && segments[3] == 'file') {
          final bytes = adminFiles[id];
          return bytes == null
              ? jsonResponse({'detail': 'The document file is missing; the owner must upload it again'}, 404)
              : http.Response.bytes(bytes, 200, headers: {'content-type': 'application/octet-stream'});
        }
        if (method == 'GET') {
          return jsonResponse(document);
        }
        final decision = body['decision'] as String;
        final decidable = decision == 'revoked'
            ? document['validation_status'] == 'approved'
            : document['validation_status'] == 'pending_review';
        if (!decidable) {
          return jsonResponse(notDecidable, 409);
        }
        if (document['version'] != body['expected_version']) {
          return jsonResponse(changed, 409);
        }
        if (decision == 'approved') {
          // The version in force before a renewal is superseded by the newly approved one.
          for (final (i, other) in documents.indexed) {
            if (other['validation_status'] == 'approved' &&
                other['document_type'] == document['document_type'] &&
                other['boat_id'] == document['boat_id'] &&
                other['captain_id'] == document['captain_id']) {
              documents[i] = {...other, 'validation_status': 'superseded'};
            }
          }
        }
        documents[index] = {
          ...document,
          'validation_status': decision,
          'review_note': body['note'],
          'reviewer_name': 'Sara Test',
          'reviewed_at': '2026-11-24T10:00:00Z',
          'version': (document['version'] as int) + 1,
        };
        _recordEvent(owner, decision, body['note'] as String?,
            documentType: document['document_type'] as String?, documentId: id);
        verificationRequests.removeWhere((item) => item['document_id'] == id);
        return jsonResponse(documents[index]);
      case 'owners':
        final owner = adminOwners[id];
        if (owner == null) {
          return jsonResponse(notFound, 404);
        }
        if (method == 'GET') {
          return jsonResponse(owner);
        }
        final reason = segments[3] == 'suspend' ? body['reason'] as String : null;
        owner['suspension_note'] = reason;
        owner['verification_status'] = reason == null ? 'verified' : 'suspended';
        _recordEvent(owner, reason == null ? 'restored' : 'suspended', reason);
        return jsonResponse(owner);
      case 'boats':
        final owner = adminOwners.values
            .where((owner) => (owner['registered_boats'] as List).any((boat) => (boat as Map)['id'] == id))
            .firstOrNull;
        if (owner == null) {
          return jsonResponse(notFound, 404);
        }
        final boats = (owner['registered_boats'] as List).cast<Map<String, dynamic>>();
        final index = boats.indexWhere((boat) => boat['id'] == id);
        final boat = boats[index];
        if (segments[3] == 'review') {
          if (boat['review_status'] != 'pending_review') {
            return jsonResponse(notDecidable, 409);
          }
          if (boat['version'] != body['expected_version']) {
            return jsonResponse(changed, 409);
          }
          final approved = body['decision'] == 'approved';
          boats[index] = {
            ...boat,
            'review_status': body['decision'],
            'review_note': body['note'],
            'status': approved ? 'verified' : 'rejected',
            'version': (boat['version'] as int) + 1,
          };
          _recordEvent(owner, body['decision'] as String, body['note'] as String?, boatId: id);
          verificationRequests.removeWhere((item) => item['kind'] == 'boat' && item['boat_id'] == id);
        } else {
          final reason = segments[3] == 'suspend' ? body['reason'] as String : null;
          boats[index] = {...boat, 'suspension_note': reason, 'status': reason == null ? 'verified' : 'suspended'};
          _recordEvent(owner, reason == null ? 'restored' : 'suspended', reason, boatId: id);
        }
        return jsonResponse({...boats[index], 'owner_id': owner['owner_id'], 'business_name': owner['business_name']});
      case 'listings':
        final listing = moderationListings[id];
        if (listing == null) {
          return jsonResponse(notFound, 404);
        }
        if (method == 'GET') {
          return jsonResponse(listing);
        }
        final blockers = (listing['blockers'] as List).cast<String>();
        if (segments[3] == 'suspend') {
          if (listing['status'] != 'published') {
            return jsonResponse({'detail': 'Only published listings can be suspended'}, 409);
          }
          listing['status'] = 'suspended';
          listing['moderation_note'] = body['reason'];
        } else {
          if (blockers.isNotEmpty) {
            return jsonResponse({
              'detail': 'The listing cannot be restored until its requirements are met again: ${blockers.join(', ')}',
            }, 409);
          }
          listing['status'] = 'published';
          listing['moderation_note'] = null;
        }
        (listing['history'] as List).insert(0, {
          ...reviewEventJson(
            decision: listing['status'] == 'suspended' ? 'suspended' : 'restored',
            note: body['reason'] as String?,
          ),
          'listing_id': id,
        });
        return jsonResponse(listing);
    }
    return jsonResponse(notFound, 404);
  }

  static List<Map<String, dynamic>> _documentsOf(Map<String, dynamic> owner) =>
      (owner['documents'] as List).cast<Map<String, dynamic>>();

  static void _recordEvent(
    Map<String, dynamic> owner,
    String decision,
    String? note, {
    String? documentType,
    int? documentId,
    int? boatId,
  }) {
    (owner['history'] as List).insert(0, {
      ...reviewEventJson(decision: decision, note: note),
      'document_type': documentType,
      'document_id': documentId,
      'boat_id': boatId,
    });
  }

  /// The owner's own documents (newest first), boats and captains.
  final ownerDocuments = <Map<String, dynamic>>[];
  final ownerBoats = <Map<String, dynamic>>[];
  final ownerCaptains = <Map<String, dynamic>>[];
  String ownerVerificationStatus = 'unverified';

  /// Every verification request as "METHOD /path?query", the JSON bodies, and the uploaded files.
  final verificationCalls = <String>[];
  final verificationBodies = <Map<String, dynamic>>[];
  final uploads = <({String path, String? contentType, String fileName, int size})>[];

  /// Error status and detail for every verification change.
  int? verificationStatus;
  String? verificationDetail;
  var _nextFleetId = 40;

  /// Mirrors backend/app/routers/documents.py and the boat and captain endpoints of routers/owner.py.
  http.Response _verificationRoutes(http.Request request) {
    final method = request.method;
    final segments = request.url.pathSegments;
    verificationCalls.add('$method ${request.url.path}${request.url.hasQuery ? '?${request.url.query}' : ''}');
    if (method != 'GET' && verificationStatus != null) {
      return jsonResponse({'detail': verificationDetail ?? 'error'}, verificationStatus!);
    }
    final resource = segments[1];
    final upload = method == 'PUT' && (resource == 'documents' || segments.length == 5 || segments.last == 'license');
    if (upload) {
      final type = switch (resource) {
        'documents' => 'owner_id',
        'captains' => 'captain_license',
        _ => segments[4],
      };
      final boatId = resource == 'boats' ? int.parse(segments[2]) : null;
      final captainId = resource == 'captains' ? int.parse(segments[2]) : null;
      final contentType = request.headers['Content-Type'] ?? request.headers['content-type'];
      final name = Uri.decodeComponent(request.headers['X-Document-Name'] ?? request.headers['x-document-name'] ?? '');
      uploads.add((path: request.url.path, contentType: contentType, fileName: name, size: request.bodyBytes.length));
      // A new upload replaces the version still waiting for review; the approved one stays in force.
      ownerDocuments.removeWhere((doc) =>
          doc['validation_status'] == 'pending_review' &&
          doc['document_type'] == type &&
          doc['boat_id'] == boatId &&
          doc['captain_id'] == captainId);
      final created = ownerDocumentJson(
        id: _nextFleetId++,
        type: type,
        boatId: boatId,
        captainId: captainId,
        fileName: name,
        contentType: (contentType ?? '').split(';').first,
        expiryDate: request.url.queryParameters['expiry_date'],
      );
      ownerDocuments.insert(0, created);
      return jsonResponse(created, 201);
    }
    if (resource == 'documents') {
      if (segments.length == 2) {
        return jsonResponse(ownerDocuments);
      }
      final id = int.parse(segments[2]);
      final index = ownerDocuments.indexWhere((doc) => doc['id'] == id);
      if (index < 0) {
        return jsonResponse({'detail': 'Document not found'}, 404);
      }
      if (method == 'DELETE') {
        if (ownerDocuments[index]['validation_status'] != 'pending_review') {
          return jsonResponse({'detail': 'No version of this document is waiting for review'}, 404);
        }
        ownerDocuments.removeAt(index);
        return http.Response('', 204);
      }
      return http.Response.bytes(Uint8List.fromList('%PDF-1.7 %%EOF'.codeUnits), 200,
          headers: {'content-type': 'application/pdf'});
    }
    return _fleetRoutes(request, segments);
  }

  http.Response _fleetRoutes(http.Request request, List<String> segments) {
    final method = request.method;
    final boats = segments[1] == 'boats';
    final items = boats ? ownerBoats : ownerCaptains;
    final body = request.body.isEmpty ? <String, dynamic>{} : jsonDecode(request.body) as Map<String, dynamic>;
    if (request.body.isNotEmpty) {
      verificationBodies.add(body);
    }
    if (segments.length == 2) {
      if (method == 'GET') {
        return jsonResponse(items);
      }
      final created = boats
          ? boatJson(
              id: _nextFleetId++,
              name: body['name'] as String,
              registrationNumber: body['registration_number'] as String,
              capacity: body['capacity'] as int,
              details: body['details'] as String?,
              status: 'pending',
              reviewStatus: 'pending_review',
              licenseState: 'missing',
              registrationState: 'missing',
            )
          : captainJson(
              id: _nextFleetId++,
              fullName: body['is_owner'] == true ? 'Omar Owner' : body['full_name'] as String,
              isOwner: body['is_owner'] == true,
              status: 'missing',
            );
      items.add(created);
      return jsonResponse(created, 201);
    }
    final id = int.parse(segments[2]);
    final index = items.indexWhere((item) => item['id'] == id);
    if (index < 0) {
      return jsonResponse({'detail': boats ? 'Boat not found' : 'Captain not found'}, 404);
    }
    if (segments.length == 4 && segments[3] == 'archive') {
      items.removeAt(index);
      return http.Response('', 204);
    }
    // Changing the name, registration number or capacity sends the boat back to review.
    items[index] = {
      ...items[index],
      'name': body['name'],
      'registration_number': body['registration_number'],
      'capacity': body['capacity'],
      'details': body['details'],
      'status': 'pending',
      'review_status': 'pending_review',
      'version': (items[index]['version'] as int) + 1,
    };
    return jsonResponse(items[index]);
  }
}

Map<String, dynamic> reviewEventJson({String decision = 'approved', String? note}) => {
      'decision': decision,
      'note': note,
      'reviewer_name': 'Sara Test',
      'created_at': '2026-11-24T10:00:00Z',
      'listing_id': null,
      'boat_id': null,
      'document_id': null,
      'document_type': null,
    };

/// A document version as administrators see it (`GET /admin/documents/{id}`).
Map<String, dynamic> adminDocumentJson({
  int id = 11,
  String type = 'owner_id',
  String status = 'pending_review',
  String contentType = 'application/pdf',
  String fileName = 'scan.pdf',
  int version = 1,
  String expiryState = 'valid',
  String? expiryDate = '2027-12-31',
  String formatChecks = 'passed',
  String? reviewNote,
  int? boatId,
  String? boatName,
  int? captainId,
  String? captainName,
  bool isRenewal = false,
}) {
  return {
    'id': id,
    'document_type': type,
    'owner_id': 7,
    'boat_id': boatId,
    'boat_name': boatName,
    'captain_id': captainId,
    'captain_name': captainName,
    'listing_id': null,
    'file_name': fileName,
    'content_type': contentType,
    'size_bytes': 245760,
    'expiry_date': expiryDate,
    'validation_status': status,
    'review_note': reviewNote,
    'uploaded_at': '2026-11-22T09:15:00Z',
    'reviewed_at': null,
    'reviewer_name': null,
    'version': version,
    'is_renewal': isRenewal,
    'expiry_state': expiryState,
    'checks': [
      {'code': 'file_present', 'result': 'passed'},
      {'code': 'file_type', 'result': formatChecks == 'failed' && expiryState != 'expired' ? 'failed' : 'passed'},
      {'code': 'file_size', 'result': 'passed'},
      {
        'code': 'expiry_date',
        'result': switch (expiryState) {
          'expired' => 'failed',
          'valid' => 'passed',
          _ => 'warning',
        },
      },
    ],
    'format_checks': formatChecks,
  };
}

/// One of the owner's document versions (`GET /owner/documents`).
Map<String, dynamic> ownerDocumentJson({
  int id = 21,
  String type = 'owner_id',
  String status = 'pending_review',
  int? boatId,
  int? captainId,
  String fileName = 'id.pdf',
  String contentType = 'application/pdf',
  String? expiryDate,
  String? reviewNote,
}) {
  return {
    'id': id,
    'document_type': type,
    'boat_id': boatId,
    'captain_id': captainId,
    'file_name': fileName,
    'content_type': contentType,
    'expiry_date': expiryDate,
    'validation_status': status,
    'review_note': reviewNote,
    'uploaded_at': '2026-11-22T09:15:00Z',
  };
}

Map<String, dynamic> boatJson({
  int id = 3,
  String name = 'Blue Pearl',
  String registrationNumber = 'JED-1234',
  int capacity = 12,
  String? details,
  String status = 'verified',
  String reviewStatus = 'approved',
  String? reviewNote,
  String? suspensionNote,
  String licenseState = 'verified',
  String registrationState = 'verified',
  int version = 1,
}) {
  return {
    'id': id,
    'name': name,
    'registration_number': registrationNumber,
    'capacity': capacity,
    'details': details,
    'status': status,
    'review_status': reviewStatus,
    'review_note': reviewNote,
    'suspension_note': suspensionNote,
    'license_state': licenseState,
    'registration_state': registrationState,
    'version': version,
    'created_at': '2026-11-20T10:00:00Z',
    'updated_at': '2026-11-20T10:00:00Z',
  };
}

Map<String, dynamic> captainJson({
  int id = 4,
  String fullName = 'Omar Owner',
  bool isOwner = true,
  String status = 'verified',
}) {
  return {'id': id, 'full_name': fullName, 'is_owner': isOwner, 'status': status, 'created_at': '2026-11-20T10:00:00Z'};
}

/// An owner as `GET /admin/owners/{id}` returns them.
Map<String, dynamic> ownerDetailJson({
  int id = 7,
  String status = 'pending',
  String? suspensionNote,
  List<Map<String, dynamic>>? boats,
  List<Map<String, dynamic>>? captains,
  List<Map<String, dynamic>>? documents,
  List<Map<String, dynamic>>? history,
}) {
  final registeredBoats = boats ?? [boatJson()];
  final registeredCaptains = captains ?? [captainJson()];
  return {
    'owner_id': id,
    'business_name': 'قوارب البحر الأحمر',
    'business_name_en': 'Red Sea Boats',
    'owner_name': 'Omar Owner',
    'contact_number': '+966500000000',
    'verification_status': status,
    'suspension_note': suspensionNote,
    'boats': registeredBoats.length,
    'captains': registeredCaptains.length,
    'published_listings': 1,
    'registered_boats': registeredBoats,
    'registered_captains': registeredCaptains,
    'documents': documents ?? [adminDocumentJson()],
    'history': history ?? <Map<String, dynamic>>[],
  };
}

Map<String, dynamic> ownerOverviewOf(Map<String, dynamic> owner) => {
      for (final key in [
        'owner_id', 'business_name', 'business_name_en', 'owner_name', 'contact_number', 'verification_status',
        'suspension_note', 'boats', 'captains', 'published_listings',
      ])
        key: owner[key],
    };

Map<String, dynamic> verificationRequestJson({
  String kind = 'owner_identity',
  int ownerId = 7,
  int? documentId = 11,
  String? documentType = 'owner_id',
  int? boatId,
  String? boatName,
  bool isRenewal = false,
  String submittedAt = '2026-11-23T08:00:00Z',
}) {
  return {
    'kind': kind,
    'owner_id': ownerId,
    'business_name': 'قوارب البحر الأحمر',
    'owner_name': 'Omar Owner',
    'boat_id': boatId,
    'boat_name': boatName,
    'captain_id': null,
    'captain_name': null,
    'document_id': documentId,
    'document_type': documentType,
    'is_renewal': isRenewal,
    'submitted_at': submittedAt,
  };
}

/// An owner listing as `GET /admin/listings/{id}` returns it.
Map<String, dynamic> adminListingJson({
  int id = 1,
  String title = 'رحلة غروب عائلية',
  String status = 'published',
  List<String> blockers = const [],
  String? moderationNote,
  List<String> amenities = const ['drinks', 'shaded_seating'],
}) {
  final owner = ownerListingJson(id: id, title: title, status: status);
  return {
    'id': id,
    'title': title,
    'trip_type': owner['trip_type'],
    'status': status,
    'owner_id': 7,
    'business_name': 'قوارب البحر الأحمر',
    'boat_name': 'Blue Pearl',
    'captain_name': 'Omar Owner',
    'moderation_note': moderationNote,
    'blockers': blockers,
    'published_at': '2026-11-21T12:30:00Z',
    'updated_at': '2026-11-21T12:30:00Z',
    'description': owner['description'],
    'amenities': amenities,
    'booking_type': owner['booking_type'],
    'price_sar': owner['price_sar'],
    'capacity': owner['capacity'],
    'marina_name': owner['marina_name'],
    'marina_name_en': owner['marina_name_en'],
    'start_time': owner['start_time'],
    'end_time': owner['end_time'],
    'duration_minutes': owner['duration_minutes'],
    'boat_status': 'verified',
    'captain_status': 'verified',
    'owner_status': 'verified',
    'legacy_documents': <Map<String, dynamic>>[],
    'history': <Map<String, dynamic>>[],
  };
}

Map<String, dynamic> moderationItemOf(Map<String, dynamic> listing) => {
      for (final key in [
        'id', 'title', 'trip_type', 'status', 'owner_id', 'business_name', 'boat_name', 'captain_name',
        'moderation_note', 'blockers', 'published_at', 'updated_at',
      ])
        key: listing[key],
    };

/// What blocks publishing for an owner whose account, boat and captain are not verified yet.
const unverifiedBlockers = ['owner_not_verified', 'boat_missing', 'captain_missing'];

/// Server rules from backend/app/listings.py. Publishing needs the eligibility rule to hold (no blockers).
List<String> allowedListingActions(String status, {bool isShowcase = false, bool publishable = true}) {
  if (isShowcase) {
    return [];
  }
  return switch (status) {
    'draft' => ['edit', if (publishable) 'publish', 'archive', 'delete'],
    'published' => ['unpublish', 'archive'],
    'archived' => ['restore'],
    _ => [],
  };
}

Map<String, dynamic> _withActions(Map<String, dynamic> listing) {
  return {
    ...listing,
    'allowed_actions': allowedListingActions(
      listing['status'] as String,
      isShowcase: listing['is_showcase'] as bool,
      publishable: (listing['publish_blockers'] as List).isEmpty,
    ),
  };
}

Map<String, dynamic> withListingStatus(Map<String, dynamic> listing, String status) =>
    _withActions({...listing, 'status': status});

Map<String, dynamic> withPublishBlockers(Map<String, dynamic> listing, List<String> blockers) =>
    _withActions({...listing, 'publish_blockers': blockers});

Map<String, dynamic> ownerListingJson({
  int id = 1,
  String title = 'رحلة غروب عائلية',
  String status = 'draft',
  String tripType = 'leisure_cruise',
  String? bookingType = 'shared',
  String price = '175.50',
  int capacity = 10,
  bool isShowcase = false,
  List<String> publishBlockers = const [],
  String? moderationNote,
  int? marinaId = 1,
}) {
  final marina = fakeMarinas.where((marina) => marina['id'] == marinaId).firstOrNull;
  return _withActions({
    'id': id,
    'title': title,
    'description': 'رحلة هادئة على طول ساحل جدة وقت الغروب.',
    'amenities': ['drinks', 'shaded_seating'],
    'boat_details': 'يخت بطول 12 مترًا مع مظلة وسترات نجاة.',
    'trip_type': tripType,
    'booking_type': bookingType,
    'price_sar': price,
    'capacity': capacity,
    'marina_id': marina?['id'],
    // A listing without a registered marina keeps the marina its owner typed before the registry existed.
    'marina_name': marina?['name'] ?? 'مرسى قديم',
    'marina_name_en': marina?['name_en'],
    'marina_maps_url': marina?['maps_url'],
    'start_time': '17:00:00',
    'end_time': '19:00:00',
    'duration_minutes': 120,
    'cover_image': 'leisure_sunset_sailboat.jpg',
    'status': status,
    'is_showcase': isShowcase,
    'created_at': '2026-11-20T10:00:00Z',
    'updated_at': '2026-11-21T12:30:00Z',
    'moderation_note': moderationNote,
    'published_at': status == 'published' ? '2026-11-21T12:30:00Z' : null,
    'boat_id': 3,
    'captain_id': 4,
    'publish_blockers': publishBlockers,
  });
}

/// Registered marinas, as `GET /owner/marinas` returns them.
const fakeMarinas = [
  {
    'id': 1,
    'name': 'مرسى البحر الأحمر، أبحر الشمالية، جدة',
    'name_en': 'Red Sea Marina, North Obhur, Jeddah',
    'maps_url': 'https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8',
  },
  {
    'id': 5,
    'name': 'نادي جدة لليخوت، أبحر، جدة',
    'name_en': 'Jeddah Yacht Club & Marina, Obhur, Jeddah',
    'maps_url': 'https://maps.app.goo.gl/s1VHHcHcKKXpShqH8',
  },
];

/// The listing the fake server stores for a create or edit request body.
Map<String, dynamic> listingFromBody(int id, Map<String, dynamic> body) {
  int minutes(String time) => int.parse(time.substring(0, 2)) * 60 + int.parse(time.substring(3, 5));
  final start = body['start_time'] as String;
  final end = body['end_time'] as String;
  return {
    ...ownerListingJson(id: id, marinaId: body['marina_id'] as int),
    ...body,
    'price_sar': num.parse(body['price_sar'] as String).toStringAsFixed(2),
    'start_time': '$start:00',
    'end_time': '$end:00',
    'duration_minutes': minutes(end) - minutes(start),
  };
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
