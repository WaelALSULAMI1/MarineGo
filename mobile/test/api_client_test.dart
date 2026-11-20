import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marinego/models/trip.dart';
import 'package:marinego/models/user_profile.dart';
import 'package:marinego/services/api_client.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

ApiClient clientReturning(http.Response response) {
  return ApiClient(baseUrl: testBaseUrl, httpClient: MockClient((request) async => response));
}

void main() {
  group('health', () {
    test('reports connected when /health returns ok', () async {
      final urls = <Uri>[];
      final client = fakeApiClient(onRequest: urls.add);

      expect(await client.checkHealth(), ServerStatus.connected);
      expect(urls.single, Uri.parse('$testBaseUrl/health'));
    });

    test('reports unavailable for errors, bad bodies and network failures', () async {
      expect(await fakeApiClient(healthStatus: 503).checkHealth(), ServerStatus.unavailable);
      expect(await clientReturning(http.Response('not json', 200)).checkHealth(), ServerStatus.unavailable);
      final unreachable = ApiClient(
        baseUrl: testBaseUrl,
        httpClient: MockClient((request) => throw http.ClientException('Connection refused')),
      );
      expect(await unreachable.checkHealth(), ServerStatus.unavailable);
    });

    test('reports unavailable when the request times out', () async {
      final client = ApiClient(
        baseUrl: testBaseUrl,
        timeout: const Duration(milliseconds: 10),
        httpClient: MockClient((request) async {
          await Future<void>.delayed(const Duration(seconds: 1));
          return jsonResponse({'status': 'ok'});
        }),
      );

      expect(await client.checkHealth(), ServerStatus.unavailable);
    });
  });

  group('trips', () {
    test('parses the trip list from the API, including Arabic text', () async {
      final trips = await fakeApiClient().fetchTrips();

      expect(trips, hasLength(3));
      final sunset = trips.first;
      expect(sunset.title, 'رحلة غروب بالقارب الشراعي');
      expect(sunset.localizedTitle('en'), 'Sunset Sailboat Cruise');
      expect(sunset.category, TripCategory.leisure);
      expect(sunset.priceSar, 150);
      expect(sunset.startTime, const TimeOfDay(hour: 17, minute: 0));
      expect(sunset.endTime, const TimeOfDay(hour: 20, minute: 0));
      expect(sunset.durationMinutes, 180);
      expect(sunset.imageAsset, 'assets/images/leisure_sunset_sailboat.jpg');
      expect(sunset.isShowcase, isTrue);
    });

    test('parses trip details from /trips/{id}', () async {
      final urls = <Uri>[];
      final details = await fakeApiClient(onRequest: urls.add).fetchTrip(2);

      expect(urls.single.path, '/trips/2');
      expect(details.localizedOperator('ar'), 'شراع الأفق');
      expect(details.localizedOperator('en'), 'Horizon Sail');
      expect(details.marinaMapsUrl, 'https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8?g_st=iw');
    });

    test('falls back to the primary text when no English translation exists', () {
      final trip = Trip.fromJson(tripJson(titleEn: null, marinaEn: null));

      expect(trip.localizedTitle('en'), trip.title);
      expect(trip.localizedMarina('en'), trip.marinaName);
    });

    test('throws ApiException for error responses and unexpected data', () async {
      await expectLater(fakeApiClient(tripsStatus: 503).fetchTrips(), throwsA(isA<ApiException>()));
      await expectLater(fakeApiClient().fetchTrip(99), throwsA(isA<ApiException>()));
      await expectLater(
        clientReturning(jsonResponse({'unexpected': true})).fetchTrips(),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        clientReturning(jsonResponse([tripJson(tripType: 'submarine')])).fetchTrips(),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('account endpoints', () {
    test('send the Firebase ID token as a bearer token', () async {
      final requests = <http.Request>[];
      final client = ApiClient(
        baseUrl: testBaseUrl,
        httpClient: MockClient((request) async {
          requests.add(request);
          return jsonResponse(profileJson(), request.method == 'POST' ? 201 : 200);
        }),
      );

      final profile = await client.fetchProfile('token-123');
      await client.createProfile('token-123', const ProfileDraft(fullName: 'Sara Test', role: UserRole.customer));

      expect(profile.role, UserRole.customer);
      expect(requests.map((request) => request.headers['Authorization']), everyElement('Bearer token-123'));
      expect(requests.last.method, 'POST');
      expect(jsonDecode(requests.last.body), {'full_name': 'Sara Test', 'role': 'customer'});
    });

    test('public trip requests never send a token', () async {
      final requests = <http.Request>[];
      final client = ApiClient(
        baseUrl: testBaseUrl,
        httpClient: MockClient((request) async {
          requests.add(request);
          return tripRoutes(request);
        }),
      );

      await client.fetchTrips();
      await client.checkHealth();

      expect(requests.map((request) => request.headers.containsKey('Authorization')), everyElement(isFalse));
    });

    test('report the HTTP status, or null when the server is unreachable', () async {
      Future<int?> statusOf(ApiClient client) async {
        try {
          await client.fetchProfile('token');
        } on ApiException catch (error) {
          return error.statusCode;
        }
        return -1;
      }

      expect(await statusOf(clientReturning(jsonResponse({'detail': 'Profile not found'}, 404))), 404);
      expect(await statusOf(clientReturning(jsonResponse({'detail': 'Invalid'}, 401))), 401);
      final unreachable = ApiClient(
        baseUrl: testBaseUrl,
        httpClient: MockClient((request) => throw http.ClientException('Connection refused')),
      );
      expect(await statusOf(unreachable), isNull);
    });

    test('reject an unknown role from the server', () async {
      final client = clientReturning(jsonResponse(profileJson(role: 'superuser')));

      expect(client.fetchProfile('token'), throwsA(isA<ApiException>()));
    });
  });
}
