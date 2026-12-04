import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'trip.dart';
import 'verification.dart';

/// An owner's listing: a draft, published by its owner, suspended by an administrator, or archived.
enum ListingStatus {
  draft('draft'),
  published('published'),
  suspended('suspended'),
  archived('archived');

  const ListingStatus(this.apiValue);

  final String apiValue;

  static ListingStatus fromApi(String value) {
    return values.firstWhere(
      (status) => status.apiValue == value,
      orElse: () => throw FormatException('Unknown listing status: $value'),
    );
  }

  String label(AppLocalizations l10n) => switch (this) {
        ListingStatus.draft => l10n.statusDraft,
        ListingStatus.published => l10n.statusPublished,
        ListingStatus.suspended => l10n.statusSuspended,
        ListingStatus.archived => l10n.statusArchived,
      };

  /// Plural heading for the dashboard counters.
  String countLabel(AppLocalizations l10n) => switch (this) {
        ListingStatus.draft => l10n.listingsDraft,
        ListingStatus.published => l10n.listingsPublished,
        ListingStatus.suspended => l10n.listingsSuspended,
        ListingStatus.archived => l10n.listingsArchived,
      };

  String explanation(AppLocalizations l10n) => switch (this) {
        ListingStatus.draft => l10n.statusDraftHint,
        ListingStatus.published => l10n.statusPublishedHint,
        ListingStatus.suspended => l10n.statusSuspendedHint,
        ListingStatus.archived => l10n.statusArchivedHint,
      };
}

/// What the owner may do with a listing. The server decides this and sends it with every listing.
enum ListingAction { edit, publish, unpublish, archive, restore, delete }

/// Licensed photos bundled with the app (docs/image-sources.md) that an owner may use as an illustrative cover.
const coverImageChoices = [
  'leisure_sunset_sailboat.jpg',
  'leisure_yacht_marina.jpg',
  'fishing_trawler_open_sea.jpg',
  'fishing_boat_offshore.jpg',
  'diving_boats_island.jpg',
  'diving_reef_yacht.jpg',
];

/// "17:00:00" from the API, or null.
TimeOfDay? parseApiTime(Object? value) {
  if (value == null) {
    return null;
  }
  final parts = (value as String).split(':');
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

String _formatApiTime(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

/// A listing as its owner sees it, from `GET /owner/listings`.
class OwnerListing {
  OwnerListing.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        title = json['title'] as String,
        description = json['description'] as String?,
        boatDetails = json['boat_details'] as String?,
        amenities = Amenity.listFromJson(json['amenities']),
        category = TripCategory.fromApi(json['trip_type'] as String),
        bookingType = BookingType.fromApi(json['booking_type'] as String?),
        price = json['price_sar'] as String,
        capacity = json['capacity'] as int,
        marinaId = json['marina_id'] as int?,
        marinaName = json['marina_name'] as String,
        marinaNameEn = json['marina_name_en'] as String?,
        marinaMapsUrl = json['marina_maps_url'] as String?,
        boatId = json['boat_id'] as int?,
        captainId = json['captain_id'] as int?,
        startTime = parseApiTime(json['start_time']),
        endTime = parseApiTime(json['end_time']),
        durationMinutes = json['duration_minutes'] as int?,
        coverImage = json['cover_image'] as String?,
        status = ListingStatus.fromApi(json['status'] as String),
        isShowcase = json['is_showcase'] as bool,
        updatedAt = DateTime.parse(json['updated_at'] as String),
        allowedActions = {
          for (final name in json['allowed_actions'] as List) ListingAction.values.byName(name as String),
        },
        moderationNote = json['moderation_note'] as String?,
        publishBlockers = [for (final code in json['publish_blockers'] as List) PublishBlocker.fromApi(code as String)];

  final int id;
  final String title;
  final String? description;
  final String? boatDetails;
  final List<Amenity> amenities;
  final TripCategory category;
  final BookingType? bookingType;

  /// Exact decimal text from the server, for example "150.00".
  final String price;
  final int capacity;

  /// The registered marina, or null for a listing whose marina was typed before the marina registry.
  final int? marinaId;
  final String marinaName;
  final String? marinaNameEn;
  final String? marinaMapsUrl;
  final int? boatId;
  final int? captainId;
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final int? durationMinutes;
  final String? coverImage;
  final ListingStatus status;
  final bool isShowcase;
  final DateTime updatedAt;
  final Set<ListingAction> allowedActions;

  /// Why an administrator suspended the listing.
  final String? moderationNote;

  /// What must be completed or verified before the listing can be published or booked.
  final List<PublishBlocker> publishBlockers;

  num get priceSar => num.parse(price);

  String? get imageAsset => coverImage == null ? null : 'assets/images/$coverImage';

  bool can(ListingAction action) => allowedActions.contains(action);

  String localizedMarina(String languageCode) => localized(marinaName, marinaNameEn, languageCode);
}

/// A departure marina owners can choose, from `GET /owner/marinas`.
class RegisteredMarina {
  RegisteredMarina.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        name = json['name'] as String,
        nameEn = json['name_en'] as String;

  final int id;
  final String name;
  final String nameEn;

  String localizedName(String languageCode) => localized(name, nameEn, languageCode);
}

/// What the owner types in the listing form. Sent unchanged to create (`POST`) or edit (`PUT`) a listing.
class ListingDraft {
  const ListingDraft({
    required this.title,
    required this.description,
    this.boatDetails,
    this.amenities = const [],
    required this.category,
    required this.bookingType,
    required this.price,
    required this.capacity,
    required this.marinaId,
    this.boatId,
    this.captainId,
    required this.startTime,
    required this.endTime,
    this.coverImage,
  });

  final String title;
  final String description;
  final String? boatDetails;
  final List<Amenity> amenities;
  final TripCategory category;
  final BookingType bookingType;
  final String price;
  final int capacity;
  final int marinaId;
  final int? boatId;
  final int? captainId;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final String? coverImage;

  Map<String, Object?> toJson() => {
        'title': title,
        'description': description,
        'boat_details': boatDetails,
        'amenities': [for (final amenity in amenities) amenity.apiValue],
        'trip_type': category.apiValue,
        'booking_type': bookingType.apiValue,
        'price_sar': price,
        'capacity': capacity,
        'marina_id': marinaId,
        'boat_id': boatId,
        'captain_id': captainId,
        'start_time': _formatApiTime(startTime),
        'end_time': _formatApiTime(endTime),
        'cover_image': coverImage,
      };
}
