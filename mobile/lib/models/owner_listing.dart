import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'listing_document.dart';
import 'trip.dart';

enum ListingStatus {
  draft('draft'),
  pendingReview('pending_review'),
  approved('approved'),
  rejected('rejected'),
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
        ListingStatus.pendingReview => l10n.statusPendingReview,
        ListingStatus.approved => l10n.statusApproved,
        ListingStatus.rejected => l10n.statusRejected,
        ListingStatus.archived => l10n.statusArchived,
      };

  /// Plural heading for the dashboard counters.
  String countLabel(AppLocalizations l10n) => switch (this) {
        ListingStatus.draft => l10n.listingsDraft,
        ListingStatus.pendingReview => l10n.listingsPendingReview,
        ListingStatus.approved => l10n.listingsApproved,
        ListingStatus.rejected => l10n.listingsRejected,
        ListingStatus.archived => l10n.listingsArchived,
      };

  String explanation(AppLocalizations l10n) => switch (this) {
        ListingStatus.draft => l10n.statusDraftHint,
        ListingStatus.pendingReview => l10n.statusPendingReviewHint,
        ListingStatus.approved => l10n.statusApprovedHint,
        ListingStatus.rejected => l10n.statusRejectedHint,
        ListingStatus.archived => l10n.statusArchivedHint,
      };
}

/// An administrator's decision on a listing or a document (Issue #7). Not a government verification.
enum ReviewDecision {
  approved('approved'),
  rejected('rejected');

  const ReviewDecision(this.apiValue);

  final String apiValue;

  static ReviewDecision? fromApi(String? value) {
    if (value == null) {
      return null;
    }
    return values.firstWhere(
      (decision) => decision.apiValue == value,
      orElse: () => throw FormatException('Unknown review decision: $value'),
    );
  }

  String label(AppLocalizations l10n) => switch (this) {
        ReviewDecision.approved => l10n.decisionApproved,
        ReviewDecision.rejected => l10n.decisionRejected,
      };
}

/// What the owner may do with a listing. The server decides this and sends it with every listing.
enum ListingAction { edit, submit, withdraw, archive, restore, delete }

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
        titleEn = json['title_en'] as String?,
        description = json['description'] as String?,
        descriptionEn = json['description_en'] as String?,
        boatDetails = json['boat_details'] as String?,
        category = TripCategory.fromApi(json['trip_type'] as String),
        bookingType = BookingType.fromApi(json['booking_type'] as String?),
        price = json['price_sar'] as String,
        capacity = json['capacity'] as int,
        marinaId = json['marina_id'] as int?,
        marinaName = json['marina_name'] as String,
        marinaNameEn = json['marina_name_en'] as String?,
        marinaMapsUrl = json['marina_maps_url'] as String?,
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
        missingDocuments = [
          for (final type in json['missing_documents'] as List) DocumentType.fromApi(type as String),
        ],
        reviewDecision = ReviewDecision.fromApi(json['review_decision'] as String?),
        reviewNote = json['review_note'] as String?,
        reviewedAt = json['reviewed_at'] == null ? null : DateTime.parse(json['reviewed_at'] as String);

  final int id;
  final String title;
  final String? titleEn;
  final String? description;
  final String? descriptionEn;
  final String? boatDetails;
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
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final int? durationMinutes;
  final String? coverImage;
  final ListingStatus status;
  final bool isShowcase;
  final DateTime updatedAt;
  final Set<ListingAction> allowedActions;

  /// Required documents not uploaded yet, or refused and waiting to be replaced. Submitting needs none missing.
  final List<DocumentType> missingDocuments;

  /// The latest administrator decision and its reason. Kept after the owner edits or resubmits the listing.
  final ReviewDecision? reviewDecision;
  final String? reviewNote;
  final DateTime? reviewedAt;

  /// The reason of a rejection the owner still has to act on: shown while the listing is rejected or being
  /// corrected as a draft, but not once it is waiting for a new review or has been decided again.
  String? get rejectionToAddress =>
      reviewDecision == ReviewDecision.rejected && (status == ListingStatus.rejected || status == ListingStatus.draft)
          ? reviewNote
          : null;

  num get priceSar => num.parse(price);

  String? get imageAsset => coverImage == null ? null : 'assets/images/$coverImage';

  bool can(ListingAction action) => allowedActions.contains(action);

  String localizedTitle(String languageCode) => localized(title, titleEn, languageCode);

  String localizedMarina(String languageCode) => localized(marinaName, marinaNameEn, languageCode);

  String? localizedDescription(String languageCode) =>
      description == null ? null : localized(description!, descriptionEn, languageCode);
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
    this.titleEn,
    required this.description,
    this.descriptionEn,
    this.boatDetails,
    required this.category,
    required this.bookingType,
    required this.price,
    required this.capacity,
    required this.marinaId,
    required this.startTime,
    required this.endTime,
    this.coverImage,
  });

  final String title;
  final String? titleEn;
  final String description;
  final String? descriptionEn;
  final String? boatDetails;
  final TripCategory category;
  final BookingType bookingType;
  final String price;
  final int capacity;
  final int marinaId;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final String? coverImage;

  Map<String, Object?> toJson() => {
        'title': title,
        'title_en': titleEn,
        'description': description,
        'description_en': descriptionEn,
        'boat_details': boatDetails,
        'trip_type': category.apiValue,
        'booking_type': bookingType.apiValue,
        'price_sar': price,
        'capacity': capacity,
        'marina_id': marinaId,
        'start_time': _formatApiTime(startTime),
        'end_time': _formatApiTime(endTime),
        'cover_image': coverImage,
      };
}
