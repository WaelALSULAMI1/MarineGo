import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'listing_document.dart';
import 'owner_listing.dart';
import 'trip.dart';
import 'verification.dart';

/// Values the API sends as snake_case strings.
abstract interface class ApiValue {
  String get apiValue;
}

T fromApiValue<T extends ApiValue>(List<T> values, String value) {
  return values.firstWhere(
    (item) => item.apiValue == value,
    orElse: () => throw FormatException('Unknown value: $value'),
  );
}

DateTime? _date(Object? value) => value == null ? null : DateTime.parse(value as String);

List<T> _list<T>(Object? json, T Function(Map<String, dynamic>) parse) =>
    [for (final item in json as List) parse(item as Map<String, dynamic>)];

/// Result of one automatic check. "passed" only means the file and dates look right; it proves nothing
/// about the document being genuine.
enum CheckResult implements ApiValue {
  passed('passed'),
  warning('warning'),
  failed('failed');

  const CheckResult(this.apiValue);

  @override
  final String apiValue;

  String summary(AppLocalizations l10n) => switch (this) {
        CheckResult.passed => l10n.formatChecksPassed,
        CheckResult.warning => l10n.formatChecksWarning,
        CheckResult.failed => l10n.formatChecksFailed,
      };
}

enum CheckCode implements ApiValue {
  filePresent('file_present'),
  fileType('file_type'),
  fileSize('file_size'),
  expiryDate('expiry_date');

  const CheckCode(this.apiValue);

  @override
  final String apiValue;
}

enum ExpiryState implements ApiValue {
  notProvided('not_provided'),
  valid('valid'),
  expiringSoon('expiring_soon'),
  expired('expired');

  const ExpiryState(this.apiValue);

  @override
  final String apiValue;
}

/// An administrator decision, as recorded in the review history. Not a government verification.
enum ReviewDecision implements ApiValue {
  approved('approved'),
  rejected('rejected'),
  revoked('revoked'),
  suspended('suspended'),
  restored('restored');

  const ReviewDecision(this.apiValue);

  @override
  final String apiValue;

  String label(AppLocalizations l10n) => switch (this) {
        ReviewDecision.approved => l10n.decisionApproved,
        ReviewDecision.rejected => l10n.decisionRejected,
        ReviewDecision.revoked => l10n.decisionRevoked,
        ReviewDecision.suspended => l10n.decisionSuspended,
        ReviewDecision.restored => l10n.decisionRestored,
      };

  bool get isPositive => this == approved || this == restored;
}

/// What a verification request is about.
enum RequestKind implements ApiValue {
  ownerIdentity('owner_identity'),
  captainLicense('captain_license'),
  boat('boat'),
  boatDocument('boat_document');

  const RequestKind(this.apiValue);

  @override
  final String apiValue;

  String label(AppLocalizations l10n) => switch (this) {
        RequestKind.ownerIdentity => l10n.requestOwnerIdentity,
        RequestKind.captainLicense => l10n.requestCaptainLicense,
        RequestKind.boat => l10n.requestBoat,
        RequestKind.boatDocument => l10n.requestBoatDocument,
      };

  IconData get icon => switch (this) {
        RequestKind.ownerIdentity => Icons.badge_outlined,
        RequestKind.captainLicense => Icons.person_pin_outlined,
        RequestKind.boat => Icons.directions_boat_outlined,
        RequestKind.boatDocument => Icons.description_outlined,
      };
}

/// The status wording used on administrator screens. It never claims a government verification.
String adminDocumentStatus(DocumentReviewStatus status, AppLocalizations l10n) => switch (status) {
      DocumentReviewStatus.pendingReview => l10n.adminDocPending,
      DocumentReviewStatus.approved => l10n.adminDocApproved,
      DocumentReviewStatus.rejected => l10n.adminDocRejected,
      DocumentReviewStatus.formatInvalid => l10n.adminDocFormatInvalid,
      DocumentReviewStatus.revoked => l10n.documentStatusRevoked,
      DocumentReviewStatus.superseded => l10n.documentStatusSuperseded,
    };

class DocumentCheck {
  DocumentCheck.fromJson(Map<String, dynamic> json)
      : code = fromApiValue(CheckCode.values, json['code'] as String),
        result = fromApiValue(CheckResult.values, json['result'] as String);

  final CheckCode code;
  final CheckResult result;
}

/// One document version as the administrator sees it, from `GET /admin/documents/{id}`.
class AdminDocument {
  AdminDocument.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        type = DocumentType.fromApi(json['document_type'] as String),
        boatId = json['boat_id'] as int?,
        boatName = json['boat_name'] as String?,
        captainId = json['captain_id'] as int?,
        captainName = json['captain_name'] as String?,
        listingId = json['listing_id'] as int?,
        fileName = json['file_name'] as String?,
        contentType = json['content_type'] as String?,
        sizeBytes = json['size_bytes'] as int?,
        expiryDate = _date(json['expiry_date']),
        status = DocumentReviewStatus.fromApi(json['validation_status'] as String),
        reviewNote = json['review_note'] as String?,
        uploadedAt = DateTime.parse(json['uploaded_at'] as String),
        reviewedAt = _date(json['reviewed_at']),
        reviewerName = json['reviewer_name'] as String?,
        version = json['version'] as int,
        isRenewal = json['is_renewal'] as bool,
        expiryState = fromApiValue(ExpiryState.values, json['expiry_state'] as String),
        checks = _list(json['checks'], DocumentCheck.fromJson),
        formatChecks = fromApiValue(CheckResult.values, json['format_checks'] as String);

  final int id;
  final DocumentType type;
  final int? boatId;
  final String? boatName;
  final int? captainId;
  final String? captainName;

  /// Set for documents uploaded per listing before the verification workflow; history only.
  final int? listingId;
  final String? fileName;
  final String? contentType;
  final int? sizeBytes;
  final DateTime? expiryDate;
  final DocumentReviewStatus status;
  final String? reviewNote;
  final DateTime uploadedAt;
  final DateTime? reviewedAt;
  final String? reviewerName;

  /// Sent back with a decision, so the server can refuse it if the document changed in the meantime.
  final int version;
  final bool isRenewal;
  final ExpiryState expiryState;
  final List<DocumentCheck> checks;
  final CheckResult formatChecks;

  bool get hasFile => fileName != null;

  bool get isImage => hasFile && contentType != 'application/pdf';
}

/// A document version or boat waiting for a decision, from `GET /admin/verification-requests`.
class VerificationRequest {
  VerificationRequest.fromJson(Map<String, dynamic> json)
      : kind = fromApiValue(RequestKind.values, json['kind'] as String),
        ownerId = json['owner_id'] as int,
        businessName = json['business_name'] as String,
        ownerName = json['owner_name'] as String,
        boatName = json['boat_name'] as String?,
        captainName = json['captain_name'] as String?,
        documentId = json['document_id'] as int?,
        documentType = json['document_type'] == null ? null : DocumentType.fromApi(json['document_type'] as String),
        isRenewal = json['is_renewal'] as bool,
        submittedAt = DateTime.parse(json['submitted_at'] as String);

  final RequestKind kind;
  final int ownerId;
  final String businessName;
  final String ownerName;
  final String? boatName;
  final String? captainName;

  /// The waiting document version; null when the request is a boat's details.
  final int? documentId;
  final DocumentType? documentType;
  final bool isRenewal;
  final DateTime submittedAt;
}

class ReviewEvent {
  ReviewEvent.fromJson(Map<String, dynamic> json)
      : decision = fromApiValue(ReviewDecision.values, json['decision'] as String),
        note = json['note'] as String?,
        reviewerName = json['reviewer_name'] as String,
        createdAt = DateTime.parse(json['created_at'] as String),
        listingId = json['listing_id'] as int?,
        boatId = json['boat_id'] as int?,
        documentId = json['document_id'] as int?,
        documentType = json['document_type'] == null ? null : DocumentType.fromApi(json['document_type'] as String);

  final ReviewDecision decision;
  final String? note;
  final String reviewerName;
  final DateTime createdAt;
  final int? listingId;
  final int? boatId;
  final int? documentId;

  /// Null for a decision on an owner, a boat's details or a listing.
  final DocumentType? documentType;
}

/// A boat owner account, from `GET /admin/owners`.
class OwnerOverview {
  OwnerOverview.fromJson(Map<String, dynamic> json)
      : id = json['owner_id'] as int,
        businessName = json['business_name'] as String,
        businessNameEn = json['business_name_en'] as String?,
        ownerName = json['owner_name'] as String,
        contactNumber = json['contact_number'] as String?,
        status = OwnerStatus.fromApi(json['verification_status'] as String),
        suspensionNote = json['suspension_note'] as String?,
        boats = json['boats'] as int,
        captains = json['captains'] as int,
        publishedListings = json['published_listings'] as int;

  final int id;
  final String businessName;
  final String? businessNameEn;
  final String ownerName;
  final String? contactNumber;
  final OwnerStatus status;
  final String? suspensionNote;
  final int boats;
  final int captains;
  final int publishedListings;
}

/// An owner with their boats, captains, every document version and decision history.
class OwnerDetail extends OwnerOverview {
  OwnerDetail.fromJson(super.json)
      : registeredBoats = _list(json['registered_boats'], Boat.fromJson),
        registeredCaptains = _list(json['registered_captains'], Captain.fromJson),
        documents = _list(json['documents'], AdminDocument.fromJson),
        history = _list(json['history'], ReviewEvent.fromJson),
        super.fromJson();

  final List<Boat> registeredBoats;
  final List<Captain> registeredCaptains;
  final List<AdminDocument> documents;
  final List<ReviewEvent> history;

  List<AdminDocument> get waiting =>
      [for (final document in documents) if (document.status == DocumentReviewStatus.pendingReview) document];
}

/// A registered boat with its owner, from `GET /admin/boats`.
class AdminBoat extends Boat {
  AdminBoat.fromJson(super.json)
      : ownerId = json['owner_id'] as int,
        businessName = json['business_name'] as String,
        super.fromJson();

  final int ownerId;
  final String businessName;
}

/// An owner's listing for moderation, from `GET /admin/listings`.
class ModerationItem {
  ModerationItem.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        title = json['title'] as String,
        category = TripCategory.fromApi(json['trip_type'] as String),
        status = ListingStatus.fromApi(json['status'] as String),
        ownerId = json['owner_id'] as int,
        businessName = json['business_name'] as String,
        boatName = json['boat_name'] as String?,
        captainName = json['captain_name'] as String?,
        moderationNote = json['moderation_note'] as String?,
        blockers = [for (final code in json['blockers'] as List) PublishBlocker.fromApi(code as String)],
        publishedAt = _date(json['published_at']),
        updatedAt = DateTime.parse(json['updated_at'] as String);

  final int id;
  final String title;
  final TripCategory category;
  final ListingStatus status;
  final int ownerId;
  final String businessName;
  final String? boatName;
  final String? captainName;
  final String? moderationNote;
  final List<PublishBlocker> blockers;
  final DateTime? publishedAt;
  final DateTime updatedAt;
}

/// One listing with its owner, boat and captain states, history and pre-verification documents.
class AdminListing extends ModerationItem {
  AdminListing.fromJson(super.json)
      : description = json['description'] as String?,
        amenities = Amenity.listFromJson(json['amenities']),
        bookingType = BookingType.fromApi(json['booking_type'] as String?),
        price = json['price_sar'] as String,
        capacity = json['capacity'] as int,
        marinaName = json['marina_name'] as String,
        marinaNameEn = json['marina_name_en'] as String?,
        startTime = parseApiTime(json['start_time']),
        endTime = parseApiTime(json['end_time']),
        durationMinutes = json['duration_minutes'] as int?,
        boatStatus = json['boat_status'] == null ? null : BoatStatus.fromApi(json['boat_status'] as String),
        captainStatus =
            json['captain_status'] == null ? null : DocumentState.fromApi(json['captain_status'] as String),
        ownerStatus = OwnerStatus.fromApi(json['owner_status'] as String),
        legacyDocuments = _list(json['legacy_documents'], AdminDocument.fromJson),
        history = _list(json['history'], ReviewEvent.fromJson),
        super.fromJson();

  final String? description;
  final List<Amenity> amenities;
  final BookingType? bookingType;
  final String price;
  final int capacity;
  final String marinaName;
  final String? marinaNameEn;
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final int? durationMinutes;
  final BoatStatus? boatStatus;
  final DocumentState? captainStatus;
  final OwnerStatus ownerStatus;
  final List<AdminDocument> legacyDocuments;
  final List<ReviewEvent> history;

  num get priceSar => num.parse(price);
}
