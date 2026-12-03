import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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
  String? bookingType,
}) {
  return {
    'id': id,
    'booking_type': bookingType,
    'is_bookable': !isShowcase && bookingType != null,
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
  return jsonResponse(detailsJson(match.first));
}

/// Mirrors the filters of backend/app/trips.py, so the app's filters are tested against server behaviour.
List<Map<String, dynamic>> searchTrips(List<Map<String, dynamic>> trips, Map<String, String> query) {
  bool contains(Object? text, String term) => text is String && text.toLowerCase().contains(term.toLowerCase());
  final q = query['q'];
  return [
    for (final trip in trips)
      if ((q == null ||
              contains(trip['title'], q) ||
              contains(trip['title_en'], q) ||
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
  String? titleEn = 'Family sunset cruise',
}) {
  return tripJson(
    id: id,
    title: title,
    titleEn: titleEn,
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
}) {
  final charter = bookingType == 'full_charter';
  return {
    'id': id,
    'request_id': 'r-$id',
    'trip_id': 10,
    'trip_title': title,
    'trip_title_en': 'Family sunset cruise',
    'marina_name': 'مرسى البحر الأحمر',
    'marina_name_en': 'Red Sea Marina',
    'cover_image': 'leisure_sunset_sailboat.jpg',
    'booking_type': bookingType,
    'pricing_unit': charter ? 'per_boat' : 'per_seat',
    'departure_at': departure,
    'return_at': departure.replaceFirst('17:00', '20:00'),
    'seat_count': seatCount,
    'unit_price_sar': charter ? '1200.00' : '150.00',
    'total_price_sar': charter ? '1200.00' : '${150 * seatCount}.00',
    'status': status,
    'created_at': '2035-11-20T09:00:00Z',
    'cancelled_at': status == 'cancelled' ? '2035-11-21T09:00:00Z' : null,
    'can_cancel': canCancel,
    'passengers_submitted': passengersSubmitted,
    'can_edit_passengers': canEditPassengers ?? canCancel,
  };
}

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

  /// Saves the next booking, then fails as if the response was lost on the way back.
  bool loseNextBookingResponse = false;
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

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.startsWith('/trips')) {
      if (path == '/trips') {
        tripQueries.add(request.url.queryParameters);
      }
      final segments = request.url.pathSegments;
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
    if (!['/me', '/owner/summary', '/owner/marinas', '/admin/summary'].contains(path) &&
        !path.startsWith('/owner/listings') &&
        !path.startsWith('/admin/listings') &&
        !path.startsWith('/bookings')) {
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
    if (path.startsWith('/admin/listings')) {
      return current['role'] == 'administrator'
          ? _reviewRoutes(request)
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
          'verified_operator': false,
          'listing_counts': {'draft': 1, 'pending_review': 2, 'approved': 0, 'rejected': 0, 'archived': 0},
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
    if (segments.length == 3 && segments[2] == 'cancel' && booking['status'] != 'cancelled') {
      if (booking['can_cancel'] != true) {
        return jsonResponse({'detail': 'Only upcoming pending or confirmed bookings can be cancelled'}, 409);
      }
      booking
        ..['status'] = 'cancelled'
        ..['cancelled_at'] = '2026-11-29T12:00:00Z'
        ..['can_cancel'] = false
        ..['can_edit_passengers'] = false;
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
      'trip_title_en': trip['title_en'],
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
      'trip_title_en': booking['trip_title_en'],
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
      final created = withMissingDocuments(listingFromBody(_nextListingId++, body), allDocumentTypes);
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
          {'listing_id': id, 'title': listing['title'], 'title_en': listing['title_en'], 'departures': []});
    }
    final allowed = listing['allowed_actions'] as List;
    const wrongStatus = {'detail': "This action is not allowed for the listing's current status"};
    if (segments.length > 3 && segments[3] == 'documents') {
      return _documentRoutes(request, index, segments.length > 4 ? segments[4] : null);
    }
    if (segments.length == 4) {
      final action = segments[3];
      if (!allowed.contains(action)) {
        return jsonResponse(wrongStatus, 409);
      }
      const targets = {'submit': 'pending_review', 'withdraw': 'draft', 'archive': 'archived', 'restore': 'draft'};
      return jsonResponse(ownerListings[index] = withListingStatus(listing, targets[action]!));
    }
    switch (method) {
      case 'PUT':
        if (!allowed.contains('edit')) {
          return jsonResponse(wrongStatus, 409);
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        listingBodies.add(body);
        final missing = (listing['missing_documents'] as List).cast<String>();
        return jsonResponse(ownerListings[index] = withMissingDocuments(listingFromBody(id, body), missing));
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

  /// Documents per listing ID and type, as `GET /owner/listings/{id}/documents` returns them.
  final listingDocuments = <int, Map<String, Map<String, dynamic>>>{};

  /// File contents per "listingId/type".
  final documentFiles = <String, Uint8List>{};

  /// Each upload: the type, the request headers and the query parameters.
  final documentUploads = <(String, Map<String, String>, Map<String, String>)>[];

  /// Mirrors backend/app/routers/documents.py: changes only while the listing can be edited.
  http.Response _documentRoutes(http.Request request, int index, String? type) {
    final listing = ownerListings[index];
    final id = listing['id'] as int;
    final documents = listingDocuments.putIfAbsent(id, () => {});
    if (type == null) {
      return jsonResponse([
        for (final kind in allDocumentTypes)
          if (documents[kind] != null) documents[kind]!,
      ]);
    }
    if (request.method == 'GET') {
      final bytes = documentFiles['$id/$type'];
      return bytes == null
          ? jsonResponse({'detail': 'Document not found'}, 404)
          : http.Response.bytes(bytes, 200, headers: {'content-type': documents[type]!['content_type'] as String});
    }
    if (!(listing['allowed_actions'] as List).contains('edit')) {
      return jsonResponse({'detail': 'Documents can only be changed while the listing is a draft or rejected'}, 409);
    }
    final missing = (listing['missing_documents'] as List).cast<String>().toList();
    if (request.method == 'DELETE') {
      if (documents.remove(type) == null) {
        return jsonResponse({'detail': 'Document not found'}, 404);
      }
      documentFiles.remove('$id/$type');
      ownerListings[index] = withMissingDocuments(listing, [...missing, type]);
      return http.Response('', 204);
    }
    documentUploads.add((type, request.headers, request.url.queryParameters));
    final replaced = documents.containsKey(type);
    documents[type] = documentJson(
      type: type,
      fileName: Uri.decodeComponent(request.headers['X-Document-Name'] ?? '$type.pdf'),
      contentType: request.headers['Content-Type']!,
      size: request.bodyBytes.length,
      expiryDate: request.url.queryParameters['expiry_date'],
    );
    documentFiles['$id/$type'] = request.bodyBytes;
    ownerListings[index] = withMissingDocuments(listing, missing..remove(type));
    return jsonResponse(documents[type]!, replaced ? 200 : 201);
  }

  /// The review queue, as `GET /admin/listings` returns it.
  final reviewQueue = <Map<String, dynamic>>[];

  /// The counts `GET /admin/summary` returns, and an optional error status for it.
  Map<String, dynamic> adminSummary = {
    'users_by_role': {'customer': 7, 'boat_owner': 3, 'administrator': 1},
    'listings_pending_review': 4,
    'listings_approved': 6,
    'listings_rejected': 2,
    'documents_pending_review': 5,
  };
  int? summaryStatus;

  /// Listing details for administrators, by ID.
  final reviewListings = <int, Map<String, dynamic>>{};

  /// Document files for administrators, by "listingId/type".
  final reviewFiles = <String, Uint8List>{};

  /// Every administrator request as "METHOD /path?query", and the bodies of the decisions.
  final reviewRequests = <String>[];
  final reviewBodies = <Map<String, dynamic>>[];

  /// Error status and detail for `GET /admin/listings` only.
  int? queueStatus;

  /// Makes the next decision fail with this status and detail, as when another administrator acted first.
  int? decisionStatus;
  String? decisionDetail;

  /// Mirrors backend/app/routers/admin.py and the version and approval rules of backend/app/admin_review.py.
  http.Response _reviewRoutes(http.Request request) {
    final segments = request.url.pathSegments;
    reviewRequests.add('${request.method} ${request.url.path}${request.url.hasQuery ? '?${request.url.query}' : ''}');
    if (segments.length == 2) {
      if (queueStatus != null) {
        return jsonResponse({'detail': 'error'}, queueStatus!);
      }
      // Filters and order as in backend/app/admin_review.py: waiting listings first, oldest submission first.
      final status = request.url.queryParameters['status'];
      final documents = request.url.queryParameters['documents'];
      bool matchesDocuments(Map<String, dynamic> item) => switch (documents) {
            null => true,
            'awaiting_review' => (item['documents_pending_review'] as int) > 0,
            'rejected' => (item['documents_rejected'] as int) > 0,
            'incomplete' => (item['documents_missing'] as int) > 0,
            'all_approved' => item['documents_approved'] == allDocumentTypes.length,
            _ => throw ArgumentError(documents),
          };
      final items = [
        for (final item in reviewQueue)
          if ((status == null || item['status'] == status) && matchesDocuments(item)) item,
      ];
      int pendingFirst(Map<String, dynamic> item) => item['status'] == 'pending_review' ? 0 : 1;
      items.sort((a, b) {
        final byStatus = pendingFirst(a).compareTo(pendingFirst(b));
        if (byStatus != 0 || pendingFirst(a) != 0) {
          return byStatus;
        }
        return (a['submitted_at'] as String).compareTo(b['submitted_at'] as String);
      });
      return jsonResponse(items);
    }
    final id = int.parse(segments[2]);
    final listing = reviewListings[id];
    if (listing == null) {
      return jsonResponse({'detail': 'Listing not found'}, 404);
    }
    if (request.method == 'GET' && segments.length == 6) {
      final bytes = reviewFiles['$id/${segments[4]}'];
      return bytes == null
          ? jsonResponse({'detail': 'Document not found'}, 404)
          : http.Response.bytes(bytes, 200, headers: {'content-type': 'application/octet-stream'});
    }
    if (request.method == 'GET') {
      return jsonResponse(listing);
    }
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    reviewBodies.add(body);
    if (decisionStatus != null) {
      final status = decisionStatus!;
      decisionStatus = null;
      return jsonResponse({'detail': decisionDetail ?? 'error'}, status);
    }
    final documents = (listing['documents'] as List).cast<Map<String, dynamic>>();
    if (segments.length == 6) {
      final index = documents.indexWhere((document) => document['document_type'] == segments[4]);
      final document = documents[index];
      if (document['version'] != body['expected_version']) {
        return jsonResponse({'detail': 'The document changed since you opened it; reload it and review it again'}, 409);
      }
      documents[index] = {
        ...document,
        'validation_status': body['decision'],
        'review_note': body['note'],
        'reviewer_name': 'Sara Test',
        'reviewed_at': '2026-11-24T10:00:00Z',
        'version': (document['version'] as int) + 1,
      };
      reviewListings[id] = adminListingJson(id: id, status: listing['status'] as String, documents: documents);
      return jsonResponse(documents[index]);
    }
    if (listing['version'] != body['expected_version']) {
      return jsonResponse({'detail': 'The listing changed since you opened it; reload it and review it again'}, 409);
    }
    final approve = segments[3] == 'approve';
    if (approve && (listing['approval_blockers'] as List).isNotEmpty) {
      return jsonResponse(
        {'detail': 'Every required document must be uploaded, approved and pass the file and date checks'},
        409,
      );
    }
    final decided = adminListingJson(
      id: id,
      status: approve ? 'approved' : 'rejected',
      documents: documents,
      version: (listing['version'] as int) + 1,
      lastReview: {
        'decision': approve ? 'approved' : 'rejected',
        'note': body['reason'],
        'reviewed_at': '2026-11-24T10:00:00Z',
        'reviewer_name': 'Sara Test',
      },
    );
    reviewListings[id] = decided;
    return jsonResponse(decided);
  }
}

Map<String, dynamic> adminDocumentJson({
  String type = 'owner_id',
  String? status = 'pending_review',
  String contentType = 'application/pdf',
  String fileName = 'scan.pdf',
  int version = 1,
  String expiryState = 'valid',
  String? expiryDate = '2027-12-31',
  String formatChecks = 'passed',
  String? reviewNote,
}) {
  final hasFile = status != null;
  return {
    'document_type': type,
    'has_file': hasFile,
    'file_name': hasFile ? fileName : null,
    'content_type': hasFile ? contentType : null,
    'size_bytes': hasFile ? 245760 : null,
    'expiry_date': hasFile ? expiryDate : null,
    'validation_status': status,
    'review_note': reviewNote,
    'uploaded_at': hasFile ? '2026-11-22T09:15:00Z' : null,
    'reviewed_at': null,
    'reviewer_name': null,
    'version': hasFile ? version : null,
    'expiry_state': hasFile ? expiryState : 'not_provided',
    'checks': [
      {'code': 'file_present', 'result': hasFile ? 'passed' : 'failed'},
      if (hasFile) ...[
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
    ],
    'format_checks': hasFile ? formatChecks : 'failed',
  };
}

/// The approval rules of backend/app/admin_review.py.
List<String> approvalBlockers(String status, List<Map<String, dynamic>> documents) {
  final uploaded = documents.where((document) => document['has_file'] == true);
  return [
    if (status != 'pending_review') 'not_pending',
    if (documents.any((document) => document['has_file'] != true)) 'documents_missing',
    if (uploaded.any((document) => document['validation_status'] != 'approved')) 'documents_not_approved',
    if (uploaded.any((document) => document['format_checks'] == 'failed')) 'documents_failed_checks',
  ];
}

Map<String, dynamic> adminListingJson({
  int id = 1,
  String title = 'رحلة غروب عائلية',
  String status = 'pending_review',
  List<Map<String, dynamic>>? documents,
  int version = 3,
  Map<String, dynamic>? lastReview,
  List<Map<String, dynamic>> history = const [],
}) {
  final docs = documents ?? [for (final type in allDocumentTypes) adminDocumentJson(type: type)];
  final owner = ownerListingJson(id: id, title: title, status: status);
  return {
    for (final key in [
      'id', 'title', 'title_en', 'description', 'description_en', 'boat_details', 'trip_type', 'booking_type',
      'price_sar', 'capacity', 'marina_name', 'marina_name_en', 'marina_maps_url', 'start_time', 'end_time',
      'duration_minutes', 'cover_image', 'status', 'created_at', 'updated_at',
    ])
      key: owner[key],
    'version': version,
    'submitted_at': '2026-11-23T08:00:00Z',
    'operator': {
      'business_name': 'قوارب البحر الأحمر',
      'business_name_en': 'Red Sea Boats',
      'owner_name': 'Omar Owner',
      'contact_number': '+966500000000',
    },
    'last_review': lastReview,
    'documents': docs,
    'history': history,
    'approval_blockers': approvalBlockers(status, docs),
  };
}

Map<String, dynamic> queueItemJson({
  int id = 1,
  String title = 'رحلة غروب عائلية',
  String? titleEn = 'Family sunset cruise',
  String status = 'pending_review',
  int approved = 1,
  int pending = 3,
  int rejected = 0,
  int missing = 0,
  String submittedAt = '2026-11-23T08:00:00Z',
}) {
  return {
    'id': id,
    'title': title,
    'title_en': titleEn,
    'trip_type': 'leisure_cruise',
    'marina_name': fakeMarinas.first['name'],
    'marina_name_en': fakeMarinas.first['name_en'],
    'status': status,
    'business_name': 'قوارب البحر الأحمر',
    'business_name_en': 'Red Sea Boats',
    'owner_name': 'Omar Owner',
    'submitted_at': submittedAt,
    'updated_at': submittedAt,
    'reviewed_at': status == 'pending_review' ? null : '2026-11-24T10:00:00Z',
    'documents_approved': approved,
    'documents_pending_review': pending,
    'documents_rejected': rejected,
    'documents_missing': missing,
  };
}

const allDocumentTypes = ['owner_id', 'captain_license', 'boat_license', 'boat_registration'];

/// Server rules from backend/app/listings.py. Submitting needs every required document.
List<String> allowedListingActions(String status, {bool isShowcase = false, bool complete = true}) {
  if (isShowcase) {
    return [];
  }
  final actions = switch (status) {
    'draft' => ['edit', 'submit', 'archive', 'delete'],
    'pending_review' => ['withdraw', 'archive'],
    'approved' => ['archive'],
    'rejected' => ['edit', 'submit', 'archive'],
    _ => ['restore'],
  };
  return complete ? actions : actions.where((action) => action != 'submit').toList();
}

Map<String, dynamic> _withActions(Map<String, dynamic> listing) {
  return {
    ...listing,
    'allowed_actions': allowedListingActions(
      listing['status'] as String,
      isShowcase: listing['is_showcase'] as bool,
      complete: (listing['missing_documents'] as List).isEmpty,
    ),
  };
}

Map<String, dynamic> withListingStatus(Map<String, dynamic> listing, String status) =>
    _withActions({...listing, 'status': status});

Map<String, dynamic> withMissingDocuments(Map<String, dynamic> listing, List<String> missing) => _withActions({
      ...listing,
      'missing_documents': [for (final kind in allDocumentTypes) if (missing.contains(kind)) kind],
    });

Map<String, dynamic> documentJson({
  String type = 'owner_id',
  String fileName = 'هوية المالك.pdf',
  String contentType = 'application/pdf',
  int size = 245760,
  String status = 'pending_review',
  String? expiryDate,
}) {
  return {
    'document_type': type,
    'file_name': fileName,
    'content_type': contentType,
    'size_bytes': size,
    'expiry_date': expiryDate,
    'validation_status': status,
    'uploaded_at': '2026-11-22T09:15:00Z',
    'reviewed_at': null,
    'has_file': true,
  };
}

Map<String, dynamic> ownerListingJson({
  int id = 1,
  String title = 'رحلة غروب عائلية',
  String? titleEn = 'Family sunset cruise',
  String status = 'draft',
  String tripType = 'leisure_cruise',
  String? bookingType = 'shared',
  String price = '175.50',
  int capacity = 10,
  bool isShowcase = false,
  List<String> missingDocuments = const [],
  int? marinaId = 1,
}) {
  final marina = fakeMarinas.where((marina) => marina['id'] == marinaId).firstOrNull;
  return _withActions({
    'id': id,
    'title': title,
    'title_en': titleEn,
    'description': 'رحلة هادئة على طول ساحل جدة وقت الغروب.',
    'description_en': 'A calm cruise along the Jeddah coast at sunset.',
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
    'missing_documents': missingDocuments,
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
