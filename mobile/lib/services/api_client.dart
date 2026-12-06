import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../models/admin_review.dart';
import '../models/booking.dart';
import '../models/listing_document.dart';
import '../models/owner_listing.dart';
import '../models/passenger.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';
import '../models/verification.dart';
import '../models/weather.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8000',
);

enum ServerStatus { connected, unavailable }

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.detail});

  final String message;

  /// The HTTP status from the server, or null when the server could not be reached.
  final int? statusCode;

  /// The server's `detail` text for error responses, used to tell apart errors that share a status code.
  final String? detail;

  @override
  String toString() => 'ApiException: $message';
}

class ApiClient {
  ApiClient({
    required this.baseUrl,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 5),
    this.uploadTimeout = const Duration(seconds: 60),
    this.weatherTimeout = const Duration(seconds: 35),
    this.publicAppUrl = const String.fromEnvironment('PUBLIC_APP_URL'),
  }) : _httpClient = httpClient ?? http.Client();

  final String baseUrl;

  /// The public HTTPS address of the web app (`--dart-define=PUBLIC_APP_URL=…`), used for shared trip links.
  final String publicAppUrl;
  final Duration timeout;

  /// Time allowed for sending or receiving a document file.
  final Duration uploadTimeout;

  /// Time allowed for the weather assessment, which includes writing the AI recommendation. Longer than the server's
  /// 25-second limit for the AI service (MARINE_AI_TIMEOUT_SECONDS), so a slow AI is reported by the server as
  /// AI_UNAVAILABLE rather than cut off here.
  final Duration weatherTimeout;
  final http.Client _httpClient;

  Future<ServerStatus> checkHealth() async {
    try {
      final body = await _send('/health');
      return body is Map && body['status'] == 'ok' ? ServerStatus.connected : ServerStatus.unavailable;
    } on ApiException {
      return ServerStatus.unavailable;
    }
  }

  /// Visible trips, filtered by the server. Without [filters], every visible trip.
  Future<List<Trip>> fetchTrips([TripFilters filters = const TripFilters()]) {
    final query = Uri(queryParameters: filters.toQuery()).query;
    return _parse('/trips${query.isEmpty ? '' : '?$query'}', (body) => [
          for (final item in body as List) Trip.fromJson(item as Map<String, dynamic>),
        ]);
  }

  Future<TripFilterOptions> fetchTripFilterOptions() {
    return _parse('/trips/filters', (body) => TripFilterOptions.fromJson(body as Map<String, dynamic>));
  }

  Future<TripDetails> fetchTrip(int id) {
    return _parse('/trips/$id', (body) => TripDetails.fromJson(body as Map<String, dynamic>));
  }

  /// Seats left on the departure of [date] (the first bookable day when null) and, with [seats], the price.
  Future<DepartureAvailability> fetchAvailability(int tripId, {DateTime? date, int? seats}) {
    final query = Uri(queryParameters: {
      if (date != null) 'date': apiDate(date),
      if (seats != null) 'seats': '$seats',
    }).query;
    return _parse(
      '/trips/$tripId/availability${query.isEmpty ? '' : '?$query'}',
      (body) => DepartureAvailability.fromJson(body as Map<String, dynamic>),
    );
  }

  /// The forecast and AI risk assessment of the departure on [date] (the first bookable day when null).
  /// Without [recommendation] the server answers at once, leaving out the AI text that takes a few seconds.
  Future<TripWeather> fetchTripWeather(
    int tripId, {
    DateTime? date,
    required String language,
    bool recommendation = true,
  }) {
    final query = Uri(queryParameters: {
      if (date != null) 'date': apiDate(date),
      'language': language,
      if (!recommendation) 'recommendation': 'false',
    }).query;
    return _parse(
      '/trips/$tripId/weather?$query',
      (body) => TripWeather.fromJson(body as Map<String, dynamic>),
      timeout: weatherTimeout,
    );
  }

  /// Books a departure. Returns the existing booking when the same [BookingDraft.requestId] was sent before.
  Future<Booking> createBooking(String idToken, BookingDraft draft) {
    return _parse('/bookings', _bookingFromJson, idToken: idToken, method: 'POST', body: draft.toJson());
  }

  Future<List<Booking>> fetchBookings(String idToken) {
    return _parse('/bookings', (body) => [
          for (final item in body as List) Booking.fromJson(item as Map<String, dynamic>),
        ], idToken: idToken);
  }

  Future<Booking> fetchBooking(String idToken, int id) {
    return _parse('/bookings/$id', _bookingFromJson, idToken: idToken);
  }

  Future<Booking> cancelBooking(String idToken, int id) {
    return _parse('/bookings/$id/cancel', _bookingFromJson, idToken: idToken, method: 'POST');
  }

  /// Simulated payment: holds the payment and confirms the booking. No money is charged.
  Future<Booking> payBooking(String idToken, int id) {
    return _parse('/bookings/$id/pay', _bookingFromJson, idToken: idToken, method: 'POST');
  }

  /// The customer confirms the trip took place, after the boat owner did; this releases the simulated payment.
  Future<Booking> confirmTripCompletion(String idToken, int id) {
    return _parse('/bookings/$id/confirm-completion', _bookingFromJson, idToken: idToken, method: 'POST');
  }

  /// The customer reports that the trip did not take place as booked; the simulated payment stays held.
  Future<Booking> disputeTrip(String idToken, int id, String reason) {
    return _parse('/bookings/$id/dispute', _bookingFromJson,
        idToken: idToken, method: 'POST', body: {'reason': reason});
  }

  /// Rates the customer's completed booking with 1-5 stars, once (Issue #12).
  Future<Booking> rateBooking(String idToken, int id, int stars) {
    return _parse('/bookings/$id/rating', _bookingFromJson, idToken: idToken, method: 'POST', body: {'rating': stars});
  }

  Future<BookingPassengers> fetchPassengers(String idToken, int bookingId) {
    return _parse('/bookings/$bookingId/passengers', _passengersFromJson, idToken: idToken);
  }

  /// Saves the whole passenger list. [expectedVersion] is the version it had when loaded; the server refuses
  /// the save with 409 if someone saved a newer list meanwhile.
  Future<BookingPassengers> savePassengers(
    String idToken,
    int bookingId, {
    required int expectedVersion,
    required List<PassengerDraft> passengers,
  }) {
    return _parse('/bookings/$bookingId/passengers', _passengersFromJson,
        idToken: idToken,
        method: 'PUT',
        body: {
          'expected_version': expectedVersion,
          'passengers': [for (final passenger in passengers) passenger.toJson()],
        });
  }

  static BookingPassengers _passengersFromJson(Object? body) =>
      BookingPassengers.fromJson(body as Map<String, dynamic>);

  static Booking _bookingFromJson(Object? body) => Booking.fromJson(body as Map<String, dynamic>);

  /// The public link that opens [tripId] in the web app. It holds only the public trip ID. Null when the app knows
  /// no public address (a mobile build without PUBLIC_APP_URL).
  String? tripLink(int tripId) {
    final base = publicAppUrl.isNotEmpty ? publicAppUrl : (kIsWeb ? Uri.base.origin : '');
    return base.isEmpty ? null : '$base/#/trips/$tripId';
  }

  Future<NotificationInbox> fetchNotifications(String idToken) {
    return _parse('/me/notifications', _inboxFromJson, idToken: idToken);
  }

  Future<NotificationInbox> markNotificationRead(String idToken, int id) {
    return _parse('/me/notifications/$id/read', _inboxFromJson, idToken: idToken, method: 'POST');
  }

  Future<NotificationInbox> markAllNotificationsRead(String idToken) {
    return _parse('/me/notifications/read-all', _inboxFromJson, idToken: idToken, method: 'POST');
  }

  static NotificationInbox _inboxFromJson(Object? body) => NotificationInbox.fromJson(body as Map<String, dynamic>);

  Future<UserProfile> fetchProfile(String idToken) {
    return _parse('/me', _profileFromJson, idToken: idToken);
  }

  Future<UserProfile> createProfile(String idToken, ProfileDraft draft) {
    return _parse('/me', _profileFromJson, idToken: idToken, body: draft.toJson());
  }

  Future<OwnerSummary> fetchOwnerSummary(String idToken) {
    return _parse('/owner/summary', (body) => OwnerSummary.fromJson(body as Map<String, dynamic>),
        idToken: idToken);
  }

  Future<AdminSummary> fetchAdminSummary(String idToken) {
    return _parse('/admin/summary', (body) => AdminSummary.fromJson(body as Map<String, dynamic>),
        idToken: idToken);
  }

  Future<List<RegisteredMarina>> fetchMarinas(String idToken) {
    return _parse('/owner/marinas', (body) => [
          for (final item in body as List) RegisteredMarina.fromJson(item as Map<String, dynamic>),
        ], idToken: idToken);
  }

  Future<List<OwnerListing>> fetchOwnerListings(String idToken) {
    return _parse('/owner/listings', (body) => [
          for (final item in body as List) OwnerListing.fromJson(item as Map<String, dynamic>),
        ], idToken: idToken);
  }

  Future<OwnerListing> fetchOwnerListing(String idToken, int id) {
    return _parse('/owner/listings/$id', _listingFromJson, idToken: idToken);
  }

  Future<OwnerListing> createListing(String idToken, ListingDraft draft) {
    return _parse('/owner/listings', _listingFromJson, idToken: idToken, method: 'POST', body: draft.toJson());
  }

  Future<OwnerListing> updateListing(String idToken, int id, ListingDraft draft) {
    return _parse('/owner/listings/$id', _listingFromJson, idToken: idToken, method: 'PUT', body: draft.toJson());
  }

  /// Publishes, unpublishes, archives or restores a listing. Editing and deleting have their own methods.
  Future<OwnerListing> changeListingStatus(String idToken, int id, ListingAction action) {
    assert(action != ListingAction.edit && action != ListingAction.delete);
    return _parse('/owner/listings/$id/${action.name}', _listingFromJson, idToken: idToken, method: 'POST');
  }

  Future<void> deleteListing(String idToken, int id) async {
    await _send('/owner/listings/$id', idToken: idToken, method: 'DELETE');
  }

  /// The read-only passenger list of an owner's listing: upcoming departures and their bookings.
  /// The owner confirms a paid booking's trip took place. It never releases the payment. Returns the updated list.
  Future<PassengerManifest> confirmTripAsOwner(String idToken, int bookingId) {
    return _parse('/owner/bookings/$bookingId/confirm-completion', _manifestFromJson,
        idToken: idToken, method: 'POST');
  }

  /// The owner cancels a booking before departure; the customer is told [reason] and a held payment is refunded.
  Future<PassengerManifest> cancelBookingAsOwner(String idToken, int bookingId, String reason) {
    return _parse('/owner/bookings/$bookingId/cancel', _manifestFromJson,
        idToken: idToken, method: 'POST', body: {'reason': reason});
  }

  static PassengerManifest _manifestFromJson(Object? body) => PassengerManifest.fromJson(body as Map<String, dynamic>);

  Future<PassengerManifest> fetchManifest(String idToken, int listingId) {
    return _parse('/owner/listings/$listingId/manifest', _manifestFromJson,
        idToken: idToken);
  }

  /// Every version of the owner's identity, boat and captain documents, newest first.
  Future<List<OwnerDocument>> fetchOwnerDocuments(String idToken) {
    return _parse('/owner/documents', (body) => _list(body, OwnerDocument.fromJson), idToken: idToken);
  }

  /// Uploads the identity document (no [boatId] or [captainId]), a boat document or a captain license. The file is
  /// the request body; the new version waits for an administrator, and an approved version stays in force meanwhile.
  Future<OwnerDocument> uploadOwnerDocument(
    String idToken,
    DocumentType type,
    PickedDocument file, {
    int? boatId,
    int? captainId,
    DateTime? expiryDate,
  }) async {
    final path = switch (type) {
      DocumentType.ownerId => '/owner/documents/owner_id',
      DocumentType.captainLicense => '/owner/captains/$captainId/license',
      DocumentType.boatLicense || DocumentType.boatRegistration => '/owner/boats/$boatId/documents/${type.apiValue}',
    };
    final query = expiryDate == null ? '' : '?expiry_date=${formatApiDate(expiryDate)}';
    final response = await _request(
      'PUT',
      '$path$query',
      idToken: idToken,
      headers: {'Content-Type': file.contentType, 'X-Document-Name': Uri.encodeComponent(file.name)},
      body: file.bytes,
      timeout: uploadTimeout,
    );
    try {
      return OwnerDocument.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
    } on Object {
      throw ApiException('Unexpected response from $path');
    }
  }

  /// Withdraws a version still waiting for review.
  Future<void> withdrawOwnerDocument(String idToken, int documentId) async {
    await _send('/owner/documents/$documentId', idToken: idToken, method: 'DELETE');
  }

  Future<Uint8List> downloadOwnerDocument(String idToken, int documentId) => _download('/owner/documents/$documentId/file', idToken);

  Future<List<Boat>> fetchBoats(String idToken) {
    return _parse('/owner/boats', (body) => _list(body, Boat.fromJson), idToken: idToken);
  }

  Future<Boat> saveBoat(String idToken, BoatDraft draft, {int? id}) {
    return _parse(id == null ? '/owner/boats' : '/owner/boats/$id', (body) => Boat.fromJson(body as Map<String, dynamic>),
        idToken: idToken, method: id == null ? 'POST' : 'PUT', body: draft.toJson());
  }

  Future<void> archiveBoat(String idToken, int id) async {
    await _send('/owner/boats/$id/archive', idToken: idToken, method: 'POST');
  }

  Future<List<Captain>> fetchCaptains(String idToken) {
    return _parse('/owner/captains', (body) => _list(body, Captain.fromJson), idToken: idToken);
  }

  /// Registers the owner as captain ([fullName] null) or another captain.
  Future<Captain> addCaptain(String idToken, {String? fullName}) {
    return _parse('/owner/captains', (body) => Captain.fromJson(body as Map<String, dynamic>), idToken: idToken,
        body: fullName == null ? {'is_owner': true} : {'full_name': fullName});
  }

  Future<void> archiveCaptain(String idToken, int id) async {
    await _send('/owner/captains/$id/archive', idToken: idToken, method: 'POST');
  }

  /// Documents and boats waiting for an administrator, oldest first.
  Future<List<VerificationRequest>> fetchVerificationRequests(String idToken) {
    return _parse('/admin/verification-requests', (body) => _list(body, VerificationRequest.fromJson), idToken: idToken);
  }

  Future<Uint8List> downloadAdminDocument(String idToken, int documentId) =>
      _download('/admin/documents/$documentId/file', idToken);

  /// Approves or rejects a waiting version, or revokes an approved one. [expectedVersion] is the version on screen;
  /// the server refuses the decision if the document changed meanwhile.
  Future<AdminDocument> reviewDocument(
    String idToken,
    int documentId, {
    required ReviewDecision decision,
    required int expectedVersion,
    String? note,
  }) {
    return _parse('/admin/documents/$documentId/review', (body) => AdminDocument.fromJson(body as Map<String, dynamic>),
        idToken: idToken, body: {'decision': decision.apiValue, 'note': note, 'expected_version': expectedVersion});
  }

  Future<List<OwnerOverview>> fetchOwners(String idToken) {
    return _parse('/admin/owners', (body) => _list(body, OwnerOverview.fromJson), idToken: idToken);
  }

  Future<OwnerDetail> fetchOwner(String idToken, int id) {
    return _parse('/admin/owners/$id', _ownerFromJson, idToken: idToken);
  }

  /// Suspends the owner with [reason], or restores them when [reason] is null.
  Future<OwnerDetail> setOwnerSuspension(String idToken, int id, String? reason) {
    return _parse('/admin/owners/$id/${reason == null ? 'restore' : 'suspend'}', _ownerFromJson,
        idToken: idToken, method: 'POST', body: reason == null ? null : {'reason': reason});
  }

  Future<List<AdminBoat>> fetchAdminBoats(String idToken) {
    return _parse('/admin/boats', (body) => _list(body, AdminBoat.fromJson), idToken: idToken);
  }

  /// Approves or rejects a boat's name, registration number and capacity.
  Future<AdminBoat> reviewBoat(
    String idToken,
    int id, {
    required ReviewDecision decision,
    required int expectedVersion,
    String? note,
  }) {
    return _parse('/admin/boats/$id/review', _boatFromJson,
        idToken: idToken, body: {'decision': decision.apiValue, 'note': note, 'expected_version': expectedVersion});
  }

  Future<AdminBoat> setBoatSuspension(String idToken, int id, String? reason) {
    return _parse('/admin/boats/$id/${reason == null ? 'restore' : 'suspend'}', _boatFromJson,
        idToken: idToken, method: 'POST', body: reason == null ? null : {'reason': reason});
  }

  Future<List<ModerationItem>> fetchModerationListings(String idToken) {
    return _parse('/admin/listings', (body) => _list(body, ModerationItem.fromJson), idToken: idToken);
  }

  Future<AdminListing> fetchModerationListing(String idToken, int id) {
    return _parse('/admin/listings/$id', _adminListingFromJson, idToken: idToken);
  }

  /// Suspends a published listing with [reason], or restores it when [reason] is null.
  Future<AdminListing> setListingSuspension(String idToken, int id, String? reason) {
    return _parse('/admin/listings/$id/${reason == null ? 'restore' : 'suspend'}', _adminListingFromJson,
        idToken: idToken, method: 'POST', body: reason == null ? null : {'reason': reason});
  }

  Future<Uint8List> _download(String path, String idToken) async {
    final response = await _request('GET', path, idToken: idToken, timeout: uploadTimeout);
    return response.bodyBytes;
  }

  static List<T> _list<T>(Object? body, T Function(Map<String, dynamic>) parse) =>
      [for (final item in body as List) parse(item as Map<String, dynamic>)];

  static OwnerDetail _ownerFromJson(Object? body) => OwnerDetail.fromJson(body as Map<String, dynamic>);

  static AdminBoat _boatFromJson(Object? body) => AdminBoat.fromJson(body as Map<String, dynamic>);

  static AdminListing _adminListingFromJson(Object? body) => AdminListing.fromJson(body as Map<String, dynamic>);

  static UserProfile _profileFromJson(Object? body) => UserProfile.fromJson(body as Map<String, dynamic>);

  static OwnerListing _listingFromJson(Object? body) => OwnerListing.fromJson(body as Map<String, dynamic>);

  Future<T> _parse<T>(
    String path,
    T Function(Object? body) parse, {
    String? idToken,
    String? method,
    Map<String, Object?>? body,
    Duration? timeout,
  }) async {
    final json = await _send(path, idToken: idToken, method: method, body: body, timeout: timeout);
    try {
      return parse(json);
    } on FormatException catch (error) {
      throw ApiException('Unexpected response from $path: ${error.message}');
    } on TypeError {
      throw ApiException('Unexpected response from $path');
    }
  }

  /// Sends a request with [method], which defaults to GET, or POST when [body] is given.
  /// The token is only sent when provided. Returns null for `204 No Content`.
  Future<Object?> _send(
    String path, {
    String? idToken,
    String? method,
    Map<String, Object?>? body,
    Duration? timeout,
  }) async {
    final response = await _request(
      method ?? (body == null ? 'GET' : 'POST'),
      path,
      idToken: idToken,
      headers: {if (body != null) 'Content-Type': 'application/json'},
      body: body == null ? null : jsonEncode(body),
      timeout: timeout,
    );
    if (response.statusCode == 204) {
      return null;
    }
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException('Invalid JSON from $path');
    }
  }

  /// Sends the request and returns the response if it succeeded (200, 201 or 204), otherwise throws.
  Future<http.Response> _request(
    String method,
    String path, {
    String? idToken,
    Map<String, String> headers = const {},
    Object? body,
    Duration? timeout,
  }) async {
    final url = Uri.parse('$baseUrl$path');
    final allHeaders = {...headers, if (idToken != null) 'Authorization': 'Bearer $idToken'};
    final http.Response response;
    try {
      final request = switch (method) {
        'GET' => _httpClient.get(url, headers: allHeaders),
        'POST' => _httpClient.post(url, headers: allHeaders, body: body),
        'PUT' => _httpClient.put(url, headers: allHeaders, body: body),
        'DELETE' => _httpClient.delete(url, headers: allHeaders),
        final other => throw ArgumentError.value(other, 'method'),
      };
      response = await request.timeout(timeout ?? this.timeout);
    } on Exception {
      throw ApiException('Server unreachable: $path');
    }
    if (const {200, 201, 204}.contains(response.statusCode)) {
      return response;
    }
    throw ApiException(
      'HTTP ${response.statusCode} from $path',
      statusCode: response.statusCode,
      detail: _errorDetail(response),
    );
  }

  static String? _errorDetail(http.Response response) {
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      return body is Map && body['detail'] is String ? body['detail'] as String : null;
    } on FormatException {
      return null;
    }
  }
}
