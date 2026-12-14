import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marinego/models/admin_review.dart';
import 'package:marinego/models/listing_document.dart';
import 'package:marinego/models/owner_listing.dart';
import 'package:marinego/models/trip.dart';
import 'package:marinego/models/user_profile.dart';
import 'package:marinego/models/verification.dart';
import 'package:marinego/models/weather.dart';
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
      expect(sunset.category, TripCategory.leisure);
      expect(sunset.priceSar, 150);
      expect(sunset.startTime, const TimeOfDay(hour: 17, minute: 0));
      expect(sunset.endTime, const TimeOfDay(hour: 20, minute: 0));
      expect(sunset.durationMinutes, 180);
      expect(sunset.imageAsset, 'assets/images/leisure_sunset_sailboat.jpg');
      expect(sunset.isBookable, isFalse);
    });

    test('parses trip details from /trips/{id}', () async {
      final urls = <Uri>[];
      final details = await fakeApiClient(onRequest: urls.add).fetchTrip(2);

      expect(urls.single.path, '/trips/2');
      expect(details.localizedOperator('ar'), 'شراع الأفق');
      expect(details.localizedOperator('en'), 'Horizon Sail');
      expect(details.marinaMapsUrl, 'https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8?g_st=iw');
    });

    test('parses the trip weather for a date and language', () async {
      final urls = <Uri>[];
      final weather = await fakeApiClient(onRequest: urls.add)
          .fetchTripWeather(1, date: DateTime(2035, 12, 5), language: 'en');

      expect(urls.single.path, '/trips/1/weather');
      expect(urls.single.queryParameters, {'date': '2035-12-05', 'language': 'en'});
      expect((weather.status, weather.risk), (WeatherStatus.assessed, WeatherRisk.lowerRisk));
      expect(weather.recommendation, 'No notable concerns are forecast.');
      expect(weather.requestedDate, DateTime(2035, 12, 5));
      expect(weather.range((hour) => hour.temperatureC), (min: 26.0, max: 29.0));
      expect(weather.range((hour) => hour.rainMm), (min: 0.0, max: 0.0));
    });

    test('a weather request outlasts the server AI limit, and a timeout is reported as an ApiException', () async {
      expect(ApiClient(baseUrl: testBaseUrl).weatherTimeout, greaterThan(const Duration(seconds: 25)));
      final slow = ApiClient(
        baseUrl: testBaseUrl,
        weatherTimeout: const Duration(milliseconds: 10),
        httpClient: MockClient((request) async {
          await Future<void>.delayed(const Duration(seconds: 1));
          return jsonResponse(weatherJson(request.url.queryParameters));
        }),
      );

      await expectLater(slow.fetchTripWeather(1, language: 'en'), throwsA(isA<ApiException>()));
    });

    test('an unavailable assessment has no AI part and an unknown risk', () {
      final weather = TripWeather.fromJson(weatherJson(const {}, status: 'AI_UNAVAILABLE', retryable: true));

      expect((weather.status, weather.risk, weather.recommendation), (WeatherStatus.aiUnavailable, WeatherRisk.unknown, null));
      expect(weather.retryable, isTrue);
      expect(WeatherStatus.fromApi('SOMETHING_NEW'), WeatherStatus.weatherUnavailable);
    });

    test('falls back to the primary marina name when no English one exists', () {
      final trip = Trip.fromJson(tripJson(marinaEn: null));

      expect(trip.localizedMarina('en'), trip.marinaName);
    });

    test('trip details carry the amenities on board', () async {
      final details = await fakeApiClient().fetchTrip(1);

      expect(details.amenities, [Amenity.drinks, Amenity.shadedSeating]);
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

  group('owner listing endpoints', () {
    late List<http.Request> requests;
    late ApiClient client;

    setUp(() {
      requests = [];
      final backend = FakeBackend(profile: profileJson(role: 'boat_owner'))
        ..ownerListings.add(ownerListingJson(id: 7));
      client = ApiClient(
        baseUrl: testBaseUrl,
        httpClient: MockClient((request) async {
          requests.add(request);
          return backend.handle(request);
        }),
      );
    });

    const draft = ListingDraft(
      title: 'Sunset cruise',
      description: 'A calm cruise along the coast at sunset.',
      category: TripCategory.leisure,
      bookingType: BookingType.fullCharter,
      price: '1200.5',
      capacity: 8,
      marinaId: 5,
      startTime: TimeOfDay(hour: 7, minute: 5),
      endTime: TimeOfDay(hour: 9, minute: 0),
    );

    test('use the expected methods and paths, always with the bearer token', () async {
      await client.fetchMarinas(testIdToken);
      await client.fetchOwnerListings(testIdToken);
      await client.fetchOwnerListing(testIdToken, 7);
      await client.createListing(testIdToken, draft);
      await client.updateListing(testIdToken, 7, draft);
      await client.changeListingStatus(testIdToken, 7, ListingAction.publish);
      await client.changeListingStatus(testIdToken, 7, ListingAction.unpublish);
      await client.deleteListing(testIdToken, 7);

      expect(requests.map((request) => '${request.method} ${request.url.path}'), [
        'GET /owner/marinas',
        'GET /owner/listings',
        'GET /owner/listings/7',
        'POST /owner/listings',
        'PUT /owner/listings/7',
        'POST /owner/listings/7/publish',
        'POST /owner/listings/7/unpublish',
        'DELETE /owner/listings/7',
      ]);
      expect(requests.map((request) => request.headers['Authorization']), everyElement('Bearer $testIdToken'));
    });

    test('send the draft with exact price text and 24-hour times', () async {
      final created = await client.createListing(testIdToken, draft);

      expect(jsonDecode(requests.single.body), {
        'title': 'Sunset cruise',
        'description': 'A calm cruise along the coast at sunset.',
        'boat_details': null,
        'amenities': [],
        'trip_type': 'leisure_cruise',
        'booking_type': 'full_charter',
        'price_sar': '1200.5',
        'capacity': 8,
        'marina_id': 5,
        'boat_id': null,
        'captain_id': null,
        'start_time': '07:05',
        'end_time': '09:00',
        'cover_image': null,
      });
      expect(created.status, ListingStatus.draft);
      expect((created.marinaId, created.marinaNameEn), (5, 'Jeddah Yacht Club & Marina, Obhur, Jeddah'));
      expect(created.bookingType, BookingType.fullCharter);
      expect(created.price, '1200.50');
      // Publishing waits until the owner, boat and captain are verified.
      expect(created.allowedActions, {ListingAction.edit, ListingAction.archive, ListingAction.delete});
      expect(created.publishBlockers, [
        PublishBlocker.ownerNotVerified,
        PublishBlocker.boatMissing,
        PublishBlocker.captainMissing,
      ]);
    });

    test('report the server detail with the status code', () async {
      final refused = clientReturning(jsonResponse({'detail': 'Showcase listings cannot be changed'}, 409));

      await expectLater(
        refused.changeListingStatus('token', 1, ListingAction.archive),
        throwsA(isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 409)
            .having((error) => error.detail, 'detail', 'Showcase listings cannot be changed')),
      );
    });

    test('parse listings created before owners could set every field', () {
      final legacy = OwnerListing.fromJson({
        ...ownerListingJson(bookingType: null),
        'description': null,
        'start_time': null,
        'end_time': null,
        'duration_minutes': null,
        'allowed_actions': ['edit', 'archive', 'delete'],
      });

      expect(legacy.bookingType, isNull);
      expect(legacy.startTime, isNull);
      expect(legacy.can(ListingAction.publish), isFalse);
    });

    test('reject an unknown status from the server', () {
      expect(() => OwnerListing.fromJson(ownerListingJson(status: 'on_hold')), throwsFormatException);
    });
  });

  group('owner verification endpoints', () {
    late List<http.Request> requests;
    late FakeBackend backend;
    late ApiClient client;

    setUp(() {
      requests = [];
      backend = FakeBackend(profile: profileJson(role: 'boat_owner'))
        ..ownerBoats.add(boatJson())
        ..ownerCaptains.add(captainJson());
      client = ApiClient(
        baseUrl: testBaseUrl,
        httpClient: MockClient((request) async {
          requests.add(request);
          return backend.handle(request);
        }),
      );
    });

    final file = PickedDocument(name: 'هوية وطنية.pdf', bytes: Uint8List.fromList('%PDF-1.7'.codeUnits), contentType: 'application/pdf');

    test('upload the file itself as the body to the path of its subject', () async {
      final identity = await client.uploadOwnerDocument(testIdToken, DocumentType.ownerId, file,
          expiryDate: DateTime(2030, 1, 31));
      await client.uploadOwnerDocument(testIdToken, DocumentType.boatLicense, file, boatId: 3);
      await client.uploadOwnerDocument(testIdToken, DocumentType.captainLicense, file, captainId: 4);

      expect([for (final request in requests) '${request.method} ${request.url.path}${request.url.hasQuery ? '?${request.url.query}' : ''}'], [
        'PUT /owner/documents/owner_id?expiry_date=2030-01-31',
        'PUT /owner/boats/3/documents/boat_license',
        'PUT /owner/captains/4/license',
      ]);
      expect(requests.first.bodyBytes, file.bytes);
      expect(requests.first.headers['Content-Type'], startsWith('application/pdf'));
      // Non-ASCII file names travel percent-encoded in the header.
      expect(Uri.decodeComponent(requests.first.headers['X-Document-Name']!), 'هوية وطنية.pdf');
      expect((identity.type, identity.status, identity.expiryDate), (
        DocumentType.ownerId,
        DocumentReviewStatus.pendingReview,
        DateTime(2030, 1, 31),
      ));
    });

    test('manage boats, captains and waiting documents with the expected methods', () async {
      await client.fetchOwnerDocuments(testIdToken);
      final boat = await client.saveBoat(
        testIdToken,
        const BoatDraft(name: 'Sea Breeze', registrationNumber: 'JED-77', capacity: 8),
      );
      await client.saveBoat(testIdToken, const BoatDraft(name: 'Sea Breeze', registrationNumber: 'JED-78', capacity: 8),
          id: boat.id);
      await client.archiveBoat(testIdToken, boat.id);
      final captain = await client.addCaptain(testIdToken, fullName: 'Khalid Captain');
      final owner = await client.addCaptain(testIdToken);
      await client.archiveCaptain(testIdToken, captain.id);
      final document = await client.uploadOwnerDocument(testIdToken, DocumentType.ownerId, file);
      await client.withdrawOwnerDocument(testIdToken, document.id);

      expect([for (final request in requests) '${request.method} ${request.url.path}'], [
        'GET /owner/documents',
        'POST /owner/boats',
        'PUT /owner/boats/${boat.id}',
        'POST /owner/boats/${boat.id}/archive',
        'POST /owner/captains',
        'POST /owner/captains',
        'POST /owner/captains/${captain.id}/archive',
        'PUT /owner/documents/owner_id',
        'DELETE /owner/documents/${document.id}',
      ]);
      expect(backend.verificationBodies.take(2), [
        {'name': 'Sea Breeze', 'registration_number': 'JED-77', 'capacity': 8, 'details': null},
        {'name': 'Sea Breeze', 'registration_number': 'JED-78', 'capacity': 8, 'details': null},
      ]);
      expect(backend.verificationBodies.skip(2), [
        {'full_name': 'Khalid Captain'},
        {'is_owner': true},
      ]);
      expect((boat.status, boat.detailsPending, boat.licenseState), (BoatStatus.pending, true, DocumentState.missing));
      expect((owner.isOwner, owner.status), (true, DocumentState.missing));
      expect(requests.map((request) => request.headers['Authorization']), everyElement('Bearer $testIdToken'));
    });
  });

  group('administrator endpoints', () {
    late List<http.Request> requests;
    late FakeBackend backend;
    late ApiClient client;

    setUp(() {
      requests = [];
      backend = FakeBackend(profile: profileJson(role: 'administrator'))
        ..verificationRequests.add(verificationRequestJson())
        ..adminOwners[7] = ownerDetailJson(boats: [boatJson(status: 'pending', reviewStatus: 'pending_review')])
        ..moderationListings[1] = adminListingJson();
      client = ApiClient(
        baseUrl: testBaseUrl,
        httpClient: MockClient((request) async {
          requests.add(request);
          return backend.handle(request);
        }),
      );
    });

    test('read requests, owners, boats and trips', () async {
      final request = (await client.fetchVerificationRequests(testIdToken)).single;
      final owner = (await client.fetchOwners(testIdToken)).single;
      final detail = await client.fetchOwner(testIdToken, 7);
      final boat = (await client.fetchAdminBoats(testIdToken)).single;
      final trip = (await client.fetchModerationListings(testIdToken)).single;
      final listing = await client.fetchModerationListing(testIdToken, 1);

      expect((request.kind, request.documentId, request.documentType), (RequestKind.ownerIdentity, 11, DocumentType.ownerId));
      expect((owner.id, owner.status, owner.boats), (7, OwnerStatus.pending, 1));
      expect((detail.waiting.single.id, detail.registeredBoats.single.detailsPending), (11, true));
      expect((boat.ownerId, boat.status), (7, BoatStatus.pending));
      expect((trip.status, trip.blockers.length), (ListingStatus.published, 0));
      expect(listing.amenities, [Amenity.drinks, Amenity.shadedSeating]);
    });

    test('send decisions and suspensions with the version and reason', () async {
      await client.reviewDocument(testIdToken, 11, decision: ReviewDecision.rejected, note: 'غير واضح', expectedVersion: 1);
      await client.reviewBoat(testIdToken, 3, decision: ReviewDecision.approved, expectedVersion: 1);
      await client.setBoatSuspension(testIdToken, 3, 'تحت الصيانة');
      await client.setOwnerSuspension(testIdToken, 7, 'مخالفة');
      await client.setOwnerSuspension(testIdToken, 7, null);
      await client.setListingSuspension(testIdToken, 1, 'شكوى عميل');
      final restored = await client.setListingSuspension(testIdToken, 1, null);

      expect([for (final request in requests) '${request.method} ${request.url.path}'], [
        'POST /admin/documents/11/review',
        'POST /admin/boats/3/review',
        'POST /admin/boats/3/suspend',
        'POST /admin/owners/7/suspend',
        'POST /admin/owners/7/restore',
        'POST /admin/listings/1/suspend',
        'POST /admin/listings/1/restore',
      ]);
      expect(backend.adminBodies, [
        {'decision': 'rejected', 'note': 'غير واضح', 'expected_version': 1},
        {'decision': 'approved', 'note': null, 'expected_version': 1},
        {'reason': 'تحت الصيانة'},
        {'reason': 'مخالفة'},
        <String, dynamic>{},
        {'reason': 'شكوى عميل'},
        <String, dynamic>{},
      ]);
      expect(restored.status, ListingStatus.published);
      expect(restored.history.first.decision, ReviewDecision.restored);
    });
  });
}
