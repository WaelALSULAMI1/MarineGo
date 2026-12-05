import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'verification.dart';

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
        isShowcase = json['is_showcase'] as bool,
        isBookable = json['is_bookable'] as bool? ?? false;

  final int id;
  final String title;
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

  /// Decided by the server: showcase trips and listings without a booking type are never bookable.
  final bool isBookable;

  String? get imageAsset => coverImage == null ? null : 'assets/images/$coverImage';

  String localizedMarina(String languageCode) => localized(marinaName, marinaNameEn, languageCode);
}

class TripDetails extends Trip {
  TripDetails.fromJson(super.json)
      : description = json['description'] as String?,
        boatDetails = json['boat_details'] as String?,
        amenities = Amenity.listFromJson(json['amenities']),
        operatorName = json['operator_name'] as String,
        operatorNameEn = json['operator_name_en'] as String?,
        operatorRatingAverage = json['operator_rating_average'] == null
            ? null
            : num.parse(json['operator_rating_average'] as String),
        operatorRatingCount = json['operator_rating_count'] as int? ?? 0,
        marinaMapsUrl = json['marina_maps_url'] as String?,
        super.fromJson();

  final String? description;
  final String? boatDetails;

  /// What the operator says is available on board; it does not change the price.
  final List<Amenity> amenities;
  final String operatorName;
  final String? operatorNameEn;

  /// The operator's average stars over all their rated completed trips, as calculated by the server.
  final num? operatorRatingAverage;
  final int operatorRatingCount;
  final String? marinaMapsUrl;

  String localizedOperator(String languageCode) => localized(operatorName, operatorNameEn, languageCode);
}
