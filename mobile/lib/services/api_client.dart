import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/admin_review.dart';
import '../models/booking.dart';
import '../models/listing_document.dart';
import '../models/owner_listing.dart';
import '../models/passenger.dart';
import '../models/trip.dart';
import '../models/user_profile.dart';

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
  }) : _httpClient = httpClient ?? http.Client();

  final String baseUrl;
  final Duration timeout;

  /// Time allowed for sending or receiving a document file.
  final Duration uploadTimeout;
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

  /// Submits, withdraws, archives or restores a listing. Editing and deleting have their own methods.
  Future<OwnerListing> changeListingStatus(String idToken, int id, ListingAction action) {
    assert(action != ListingAction.edit && action != ListingAction.delete);
    return _parse('/owner/listings/$id/${action.name}', _listingFromJson, idToken: idToken, method: 'POST');
  }

  Future<void> deleteListing(String idToken, int id) async {
    await _send('/owner/listings/$id', idToken: idToken, method: 'DELETE');
  }

  /// The read-only passenger list of an owner's listing: upcoming departures and their bookings.
  Future<PassengerManifest> fetchManifest(String idToken, int listingId) {
    return _parse('/owner/listings/$listingId/manifest', (body) => PassengerManifest.fromJson(body as Map<String, dynamic>),
        idToken: idToken);
  }

  Future<List<ListingDocument>> fetchListingDocuments(String idToken, int listingId) {
    return _parse('/owner/listings/$listingId/documents', (body) => [
          for (final item in body as List) ListingDocument.fromJson(item as Map<String, dynamic>),
        ], idToken: idToken);
  }

  /// Sends the file itself as the request body. The server checks the content, not just the name or type.
  Future<ListingDocument> uploadDocument(
    String idToken,
    int listingId,
    DocumentType type,
    PickedDocument file, {
    DateTime? expiryDate,
  }) async {
    final query = expiryDate == null ? '' : '?expiry_date=${formatApiDate(expiryDate)}';
    final path = '/owner/listings/$listingId/documents/${type.apiValue}';
    final response = await _request(
      'PUT',
      '$path$query',
      idToken: idToken,
      headers: {'Content-Type': file.contentType, 'X-Document-Name': Uri.encodeComponent(file.name)},
      body: file.bytes,
      timeout: uploadTimeout,
    );
    try {
      return ListingDocument.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
    } on Object {
      throw ApiException('Unexpected response from $path');
    }
  }

  Future<Uint8List> downloadDocument(String idToken, int listingId, DocumentType type) async {
    final response = await _request(
      'GET',
      '/owner/listings/$listingId/documents/${type.apiValue}/file',
      idToken: idToken,
      timeout: uploadTimeout,
    );
    return response.bodyBytes;
  }

  Future<void> deleteDocument(String idToken, int listingId, DocumentType type) async {
    await _request('DELETE', '/owner/listings/$listingId/documents/${type.apiValue}', idToken: idToken);
  }

  /// Submitted listings for administrators, optionally filtered by listing status and document state.
  Future<List<QueueItem>> fetchReviewQueue(String idToken, {ListingStatus? status, DocumentFilter? documents}) {
    final query = Uri(queryParameters: {
      if (status != null) 'status': status.apiValue,
      if (documents != null) 'documents': documents.apiValue,
    }).query;
    return _parse('/admin/listings${query.isEmpty ? '' : '?$query'}', (body) => [
          for (final item in body as List) QueueItem.fromJson(item as Map<String, dynamic>),
        ], idToken: idToken);
  }

  Future<AdminListing> fetchReviewListing(String idToken, int id) {
    return _parse('/admin/listings/$id', _reviewListingFromJson, idToken: idToken);
  }

  Future<Uint8List> downloadReviewDocument(String idToken, int listingId, DocumentType type) async {
    final response = await _request(
      'GET',
      '/admin/listings/$listingId/documents/${type.apiValue}/file',
      idToken: idToken,
      timeout: uploadTimeout,
    );
    return response.bodyBytes;
  }

  /// [expectedVersion] is the document version on screen; the server refuses the decision if it changed.
  Future<AdminDocument> reviewDocument(
    String idToken,
    int listingId,
    DocumentType type, {
    required ReviewDecision decision,
    required int expectedVersion,
    String? note,
  }) {
    return _parse(
      '/admin/listings/$listingId/documents/${type.apiValue}/review',
      (body) => AdminDocument.fromJson(body as Map<String, dynamic>),
      idToken: idToken,
      body: {'decision': decision.apiValue, 'note': note, 'expected_version': expectedVersion},
    );
  }

  Future<AdminListing> approveListing(String idToken, int id, {required int expectedVersion}) {
    return _parse('/admin/listings/$id/approve', _reviewListingFromJson,
        idToken: idToken, body: {'expected_version': expectedVersion});
  }

  Future<AdminListing> rejectListing(String idToken, int id, {required String reason, required int expectedVersion}) {
    return _parse('/admin/listings/$id/reject', _reviewListingFromJson,
        idToken: idToken, body: {'reason': reason, 'expected_version': expectedVersion});
  }

  static AdminListing _reviewListingFromJson(Object? body) => AdminListing.fromJson(body as Map<String, dynamic>);

  static UserProfile _profileFromJson(Object? body) => UserProfile.fromJson(body as Map<String, dynamic>);

  static OwnerListing _listingFromJson(Object? body) => OwnerListing.fromJson(body as Map<String, dynamic>);

  Future<T> _parse<T>(
    String path,
    T Function(Object? body) parse, {
    String? idToken,
    String? method,
    Map<String, Object?>? body,
  }) async {
    final json = await _send(path, idToken: idToken, method: method, body: body);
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
  Future<Object?> _send(String path, {String? idToken, String? method, Map<String, Object?>? body}) async {
    final response = await _request(
      method ?? (body == null ? 'GET' : 'POST'),
      path,
      idToken: idToken,
      headers: {if (body != null) 'Content-Type': 'application/json'},
      body: body == null ? null : jsonEncode(body),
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
