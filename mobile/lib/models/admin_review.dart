import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'listing_document.dart';
import 'owner_listing.dart';
import 'trip.dart';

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

/// Why the server would refuse to approve a listing now.
enum ApprovalBlocker implements ApiValue {
  notPending('not_pending'),
  documentsMissing('documents_missing'),
  documentsNotApproved('documents_not_approved'),
  documentsFailedChecks('documents_failed_checks');

  const ApprovalBlocker(this.apiValue);

  @override
  final String apiValue;

  String label(AppLocalizations l10n) => switch (this) {
        ApprovalBlocker.notPending => l10n.blockerNotPending,
        ApprovalBlocker.documentsMissing => l10n.blockerDocumentsMissing,
        ApprovalBlocker.documentsNotApproved => l10n.blockerDocumentsNotApproved,
        ApprovalBlocker.documentsFailedChecks => l10n.blockerDocumentsFailedChecks,
      };
}

/// Listing statuses an administrator can see. Drafts and archived listings stay private to their owner.
const reviewableStatuses = [ListingStatus.pendingReview, ListingStatus.approved, ListingStatus.rejected];

/// The queue's document filter (`?documents=`).
enum DocumentFilter implements ApiValue {
  awaitingReview('awaiting_review'),
  rejected('rejected'),
  incomplete('incomplete'),
  allApproved('all_approved');

  const DocumentFilter(this.apiValue);

  @override
  final String apiValue;

  String label(AppLocalizations l10n) => switch (this) {
        DocumentFilter.awaitingReview => l10n.filterAwaitingReview,
        DocumentFilter.rejected => l10n.filterRejectedDocuments,
        DocumentFilter.incomplete => l10n.filterIncomplete,
        DocumentFilter.allApproved => l10n.filterAllApproved,
      };
}

/// The status wording used on administrator screens. It never claims a government verification.
String adminDocumentStatus(DocumentReviewStatus? status, AppLocalizations l10n) => switch (status) {
      null => l10n.documentNotUploaded,
      DocumentReviewStatus.pendingReview => l10n.adminDocPending,
      DocumentReviewStatus.approved => l10n.adminDocApproved,
      DocumentReviewStatus.rejected => l10n.adminDocRejected,
      DocumentReviewStatus.formatInvalid => l10n.adminDocFormatInvalid,
    };

class DocumentCheck {
  DocumentCheck.fromJson(Map<String, dynamic> json)
      : code = fromApiValue(CheckCode.values, json['code'] as String),
        result = fromApiValue(CheckResult.values, json['result'] as String);

  final CheckCode code;
  final CheckResult result;
}

/// One required document as the administrator sees it, from `GET /admin/listings/{id}`.
class AdminDocument {
  AdminDocument.fromJson(Map<String, dynamic> json)
      : type = DocumentType.fromApi(json['document_type'] as String),
        hasFile = json['has_file'] as bool,
        fileName = json['file_name'] as String?,
        contentType = json['content_type'] as String?,
        sizeBytes = json['size_bytes'] as int?,
        expiryDate = _date(json['expiry_date']),
        status = json['validation_status'] == null
            ? null
            : DocumentReviewStatus.fromApi(json['validation_status'] as String),
        reviewNote = json['review_note'] as String?,
        uploadedAt = _date(json['uploaded_at']),
        reviewedAt = _date(json['reviewed_at']),
        reviewerName = json['reviewer_name'] as String?,
        version = json['version'] as int?,
        expiryState = fromApiValue(ExpiryState.values, json['expiry_state'] as String),
        checks = [for (final item in json['checks'] as List) DocumentCheck.fromJson(item as Map<String, dynamic>)],
        formatChecks = fromApiValue(CheckResult.values, json['format_checks'] as String);

  final DocumentType type;
  final bool hasFile;
  final String? fileName;
  final String? contentType;
  final int? sizeBytes;
  final DateTime? expiryDate;

  /// Null when the owner never uploaded this document.
  final DocumentReviewStatus? status;
  final String? reviewNote;
  final DateTime? uploadedAt;
  final DateTime? reviewedAt;
  final String? reviewerName;

  /// Sent back with a decision, so the server can refuse it if the document changed in the meantime.
  final int? version;
  final ExpiryState expiryState;
  final List<DocumentCheck> checks;
  final CheckResult formatChecks;

  bool get isImage => hasFile && contentType != 'application/pdf';
}

/// A row of the review queue, from `GET /admin/listings`.
class QueueItem {
  QueueItem.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        title = json['title'] as String,
        titleEn = json['title_en'] as String?,
        category = TripCategory.fromApi(json['trip_type'] as String),
        marinaName = json['marina_name'] as String,
        marinaNameEn = json['marina_name_en'] as String?,
        status = ListingStatus.fromApi(json['status'] as String),
        businessName = json['business_name'] as String,
        businessNameEn = json['business_name_en'] as String?,
        ownerName = json['owner_name'] as String,
        submittedAt = _date(json['submitted_at']),
        updatedAt = DateTime.parse(json['updated_at'] as String),
        reviewedAt = _date(json['reviewed_at']),
        documentsApproved = json['documents_approved'] as int,
        documentsPending = json['documents_pending_review'] as int,
        documentsRejected = json['documents_rejected'] as int,
        documentsMissing = json['documents_missing'] as int;

  final int id;
  final String title;
  final String? titleEn;
  final TripCategory category;
  final String marinaName;
  final String? marinaNameEn;
  final ListingStatus status;
  final String businessName;
  final String? businessNameEn;
  final String ownerName;
  final DateTime? submittedAt;
  final DateTime updatedAt;
  final DateTime? reviewedAt;
  final int documentsApproved;
  final int documentsPending;
  final int documentsRejected;
  final int documentsMissing;
}

class LastReview {
  LastReview.fromJson(Map<String, dynamic> json)
      : decision = ReviewDecision.fromApi(json['decision'] as String)!,
        note = json['note'] as String?,
        reviewedAt = DateTime.parse(json['reviewed_at'] as String),
        reviewerName = json['reviewer_name'] as String;

  final ReviewDecision decision;
  final String? note;
  final DateTime reviewedAt;
  final String reviewerName;
}

class ReviewEvent {
  ReviewEvent.fromJson(Map<String, dynamic> json)
      : documentType = json['document_type'] == null ? null : DocumentType.fromApi(json['document_type'] as String),
        documentUploadedAt = _date(json['document_uploaded_at']),
        decision = ReviewDecision.fromApi(json['decision'] as String)!,
        note = json['note'] as String?,
        reviewerName = json['reviewer_name'] as String,
        createdAt = DateTime.parse(json['created_at'] as String);

  /// Null for a decision on the whole listing.
  final DocumentType? documentType;
  final DateTime? documentUploadedAt;
  final ReviewDecision decision;
  final String? note;
  final String reviewerName;
  final DateTime createdAt;
}

/// A submitted listing with everything needed to review it, from `GET /admin/listings/{id}`.
class AdminListing {
  AdminListing.fromJson(Map<String, dynamic> json)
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
        marinaName = json['marina_name'] as String,
        marinaNameEn = json['marina_name_en'] as String?,
        marinaMapsUrl = json['marina_maps_url'] as String?,
        startTime = parseApiTime(json['start_time']),
        endTime = parseApiTime(json['end_time']),
        durationMinutes = json['duration_minutes'] as int?,
        status = ListingStatus.fromApi(json['status'] as String),
        version = json['version'] as int,
        submittedAt = _date(json['submitted_at']),
        businessName = (json['operator'] as Map<String, dynamic>)['business_name'] as String,
        businessNameEn = (json['operator'] as Map<String, dynamic>)['business_name_en'] as String?,
        ownerName = (json['operator'] as Map<String, dynamic>)['owner_name'] as String,
        contactNumber = (json['operator'] as Map<String, dynamic>)['contact_number'] as String?,
        lastReview =
            json['last_review'] == null ? null : LastReview.fromJson(json['last_review'] as Map<String, dynamic>),
        documents = [for (final item in json['documents'] as List) AdminDocument.fromJson(item as Map<String, dynamic>)],
        history = [for (final item in json['history'] as List) ReviewEvent.fromJson(item as Map<String, dynamic>)],
        approvalBlockers = [
          for (final item in json['approval_blockers'] as List) fromApiValue(ApprovalBlocker.values, item as String),
        ];

  final int id;
  final String title;
  final String? titleEn;
  final String? description;
  final String? descriptionEn;
  final String? boatDetails;
  final TripCategory category;
  final BookingType? bookingType;
  final String price;
  final int capacity;
  final String marinaName;
  final String? marinaNameEn;
  final String? marinaMapsUrl;
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final int? durationMinutes;
  final ListingStatus status;
  final int version;
  final DateTime? submittedAt;
  final String businessName;
  final String? businessNameEn;
  final String ownerName;
  final String? contactNumber;
  final LastReview? lastReview;
  final List<AdminDocument> documents;
  final List<ReviewEvent> history;
  final List<ApprovalBlocker> approvalBlockers;

  num get priceSar => num.parse(price);

  bool get isPending => status == ListingStatus.pendingReview;

  bool get canApprove => approvalBlockers.isEmpty;
}
