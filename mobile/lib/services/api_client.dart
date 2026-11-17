import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/trip.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8000',
);

enum ServerStatus { connected, unavailable }

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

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
      final body = await _getJson('/health');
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

  Future<T> _parse<T>(String path, T Function(Object? body) parse) async {
    final body = await _getJson(path);
    try {
      return parse(body);
    } on FormatException catch (error) {
      throw ApiException('Unexpected response from $path: ${error.message}');
    } on TypeError {
      throw ApiException('Unexpected response from $path');
    }
  }

  Future<Object?> _getJson(String path) async {
    final http.Response response;
    try {
      response = await _httpClient.get(Uri.parse('$baseUrl$path')).timeout(timeout);
    } on Exception {
      throw ApiException('Server unreachable: $path');
    }
    if (response.statusCode != 200) {
      throw ApiException('HTTP ${response.statusCode} from $path');
    }
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException('Invalid JSON from $path');
    }
  }
}
