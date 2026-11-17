import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marinego/app.dart';
import 'package:marinego/l10n/app_localizations.dart';
import 'package:marinego/services/api_client.dart';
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

ApiClient fakeApiClient({
  List<Map<String, dynamic>>? trips,
  int tripsStatus = 200,
  int healthStatus = 200,
  void Function(Uri url)? onRequest,
}) {
  final listed = trips ?? sampleTrips;
  return ApiClient(
    baseUrl: testBaseUrl,
    httpClient: MockClient((request) async {
      onRequest?.call(request.url);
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
    }),
  );
}

Future<void> pumpApp(
  WidgetTester tester, {
  Size size = const Size(400, 2400),
  ApiClient? apiClient,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MarineGoApp(apiClient: apiClient ?? fakeApiClient()));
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
