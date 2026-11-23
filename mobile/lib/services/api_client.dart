import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/owner_listing.dart';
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
  }) : _httpClient = httpClient ?? http.Client();

  final String baseUrl;
  final Duration timeout;
  final http.Client _httpClient;

  Future<ServerStatus> checkHealth() async {
    try {
      final body = await _send('/health');
      return body is Map && body['status'] == 'ok' ? ServerStatus.connected : ServerStatus.unavailable;
    } on ApiException {
      return ServerStatus.unavailable;
    }
  }

  Future<List<Trip>> fetchTrips() {
    return _parse('/trips', (body) => [
          for (final item in body as List) Trip.fromJson(item as Map<String, dynamic>),
        ]);
  }

  Future<TripDetails> fetchTrip(int id) {
    return _parse('/trips/$id', (body) => TripDetails.fromJson(body as Map<String, dynamic>));
  }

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
    final url = Uri.parse('$baseUrl$path');
    final headers = {
      if (idToken != null) 'Authorization': 'Bearer $idToken',
      if (body != null) 'Content-Type': 'application/json',
    };
    final encoded = body == null ? null : jsonEncode(body);
    final http.Response response;
    try {
      final request = switch (method ?? (body == null ? 'GET' : 'POST')) {
        'GET' => _httpClient.get(url, headers: headers),
        'POST' => _httpClient.post(url, headers: headers, body: encoded),
        'PUT' => _httpClient.put(url, headers: headers, body: encoded),
        'DELETE' => _httpClient.delete(url, headers: headers),
        final other => throw ArgumentError.value(other, 'method'),
      };
      response = await request.timeout(timeout);
    } on Exception {
      throw ApiException('Server unreachable: $path');
    }
    if (response.statusCode == 204) {
      return null;
    }
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw ApiException(
        'HTTP ${response.statusCode} from $path',
        statusCode: response.statusCode,
        detail: _errorDetail(response),
      );
    }
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException('Invalid JSON from $path');
    }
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
