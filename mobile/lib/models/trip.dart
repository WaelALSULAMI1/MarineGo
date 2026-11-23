import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

enum TripCategory {
  leisure('leisure_cruise'),
  fishing('fishing'),
  diving('diving'),
  waterSports('water_sports'),
  seaTransport('sea_transport');

  const TripCategory(this.apiValue);

  final String apiValue;

  static TripCategory fromApi(String value) {
    return values.firstWhere(
      (category) => category.apiValue == value,
      orElse: () => throw FormatException('Unknown trip type: $value'),
    );
  }

  String label(AppLocalizations l10n) => switch (this) {
        TripCategory.leisure => l10n.categoryLeisure,
        TripCategory.fishing => l10n.categoryFishing,
        TripCategory.diving => l10n.categoryDiving,
        TripCategory.waterSports => l10n.categoryWaterSports,
        TripCategory.seaTransport => l10n.categorySeaTransport,
      };
}

/// How a trip is sold. Uses the same values as `bookings.booking_type` on the server.
/// Null for listings created before owners could choose it, including the showcase trips.
enum BookingType {
  shared('shared'),
  fullCharter('full_charter');

  const BookingType(this.apiValue);

  final String apiValue;

  static BookingType? fromApi(String? value) {
    if (value == null) {
      return null;
    }
    return values.firstWhere(
      (type) => type.apiValue == value,
      orElse: () => throw FormatException('Unknown booking type: $value'),
    );
  }

  String label(AppLocalizations l10n) => switch (this) {
        BookingType.shared => l10n.bookingShared,
        BookingType.fullCharter => l10n.bookingFullCharter,
      };

  String priceUnit(AppLocalizations l10n) => switch (this) {
        BookingType.shared => l10n.pricePerPerson,
        BookingType.fullCharter => l10n.pricePerTrip,
      };
}

String localized(String primary, String? english, String languageCode) {
  return languageCode == 'en' && english != null ? english : primary;
}

TimeOfDay _parseTime(String value) {
  final parts = value.split(':');
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

class Trip {
  Trip.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        title = json['title'] as String,
        titleEn = json['title_en'] as String?,
        category = TripCategory.fromApi(json['trip_type'] as String),
        bookingType = BookingType.fromApi(json['booking_type'] as String?),
        priceSar = num.parse(json['price_sar'] as String),
        capacity = json['capacity'] as int,
        marinaName = json['marina_name'] as String,
        marinaNameEn = json['marina_name_en'] as String?,
        startTime = _parseTime(json['start_time'] as String),
        endTime = _parseTime(json['end_time'] as String),
        durationMinutes = json['duration_minutes'] as int,
        coverImage = json['cover_image'] as String?,
        isShowcase = json['is_showcase'] as bool;

  final int id;
  final String title;
  final String? titleEn;
  final TripCategory category;
  final BookingType? bookingType;
  final num priceSar;
  final int capacity;
  final String marinaName;
  final String? marinaNameEn;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final int durationMinutes;
  final String? coverImage;
  final bool isShowcase;

  String? get imageAsset => coverImage == null ? null : 'assets/images/$coverImage';

  String localizedTitle(String languageCode) => localized(title, titleEn, languageCode);

  String localizedMarina(String languageCode) => localized(marinaName, marinaNameEn, languageCode);

  bool matches(String query, String languageCode) {
    final text = query.trim().toLowerCase();
    return text.isEmpty ||
        localizedTitle(languageCode).toLowerCase().contains(text) ||
        localizedMarina(languageCode).toLowerCase().contains(text);
  }
}

class TripDetails extends Trip {
  TripDetails.fromJson(super.json)
      : description = json['description'] as String?,
        descriptionEn = json['description_en'] as String?,
        boatDetails = json['boat_details'] as String?,
        operatorName = json['operator_name'] as String,
        operatorNameEn = json['operator_name_en'] as String?,
        marinaMapsUrl = json['marina_maps_url'] as String?,
        super.fromJson();

  final String? description;
  final String? descriptionEn;
  final String? boatDetails;
  final String operatorName;
  final String? operatorNameEn;
  final String? marinaMapsUrl;

  String? localizedDescription(String languageCode) =>
      description == null ? null : localized(description!, descriptionEn, languageCode);

  String localizedOperator(String languageCode) => localized(operatorName, operatorNameEn, languageCode);
}
