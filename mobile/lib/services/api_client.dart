import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/trip.dart';
import '../models/user_profile.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8000',
);

enum ServerStatus { connected, unavailable }

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;

  /// The HTTP status from the server, or null when the server could not be reached.
  final int? statusCode;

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

  Future<UserProfile> createProfile(
    String idToken, {
    required String fullName,
    required UserRole role,
    String? businessName,
  }) {
    return _parse('/me', _profileFromJson, idToken: idToken, body: {
      'full_name': fullName,
      'role': role.apiValue,
      if (businessName != null) 'business_name': businessName,
    });
  }

  Future<OwnerSummary> fetchOwnerSummary(String idToken) {
    return _parse('/owner/summary', (body) => OwnerSummary.fromJson(body as Map<String, dynamic>),
        idToken: idToken);
  }

  Future<AdminSummary> fetchAdminSummary(String idToken) {
    return _parse('/admin/summary', (body) => AdminSummary.fromJson(body as Map<String, dynamic>),
        idToken: idToken);
  }

  static UserProfile _profileFromJson(Object? body) => UserProfile.fromJson(body as Map<String, dynamic>);

  Future<T> _parse<T>(
    String path,
    T Function(Object? body) parse, {
    String? idToken,
    Map<String, Object?>? body,
  }) async {
    final json = await _send(path, idToken: idToken, body: body);
    try {
      return parse(json);
    } on FormatException catch (error) {
      throw ApiException('Unexpected response from $path: ${error.message}');
    } on TypeError {
      throw ApiException('Unexpected response from $path');
    }
  }

  /// Sends a GET request, or a POST when [body] is given. The token is only sent when provided.
  Future<Object?> _send(String path, {String? idToken, Map<String, Object?>? body}) async {
    final url = Uri.parse('$baseUrl$path');
    final headers = {
      if (idToken != null) 'Authorization': 'Bearer $idToken',
      if (body != null) 'Content-Type': 'application/json',
    };
    final http.Response response;
    try {
      final request = body == null
          ? _httpClient.get(url, headers: headers)
          : _httpClient.post(url, headers: headers, body: jsonEncode(body));
      response = await request.timeout(timeout);
    } on Exception {
      throw ApiException('Server unreachable: $path');
    }
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw ApiException('HTTP ${response.statusCode} from $path', statusCode: response.statusCode);
    }
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException('Invalid JSON from $path');
    }
  }
}
