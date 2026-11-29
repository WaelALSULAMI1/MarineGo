import 'dart:typed_data';

import '../l10n/app_localizations.dart';

/// Document types defined by the database schema (`documents.document_type`).
enum DocumentType {
  ownerId('owner_id'),
  captainLicense('captain_license'),
  boatLicense('boat_license'),
  boatRegistration('boat_registration');

  const DocumentType(this.apiValue);

  final String apiValue;

  static DocumentType fromApi(String value) {
    return values.firstWhere(
      (type) => type.apiValue == value,
      orElse: () => throw FormatException('Unknown document type: $value'),
    );
  }

  String label(AppLocalizations l10n) => switch (this) {
        DocumentType.ownerId => l10n.documentOwnerId,
        DocumentType.captainLicense => l10n.documentCaptainLicense,
        DocumentType.boatLicense => l10n.documentBoatLicense,
        DocumentType.boatRegistration => l10n.documentBoatRegistration,
      };
}

/// The manual administrator review of a document (Issue #7). Not a government verification.
enum DocumentReviewStatus {
  formatInvalid('format_invalid'),
  pendingReview('pending_review'),
  approved('approved'),
  rejected('rejected');

  const DocumentReviewStatus(this.apiValue);

  final String apiValue;

  static DocumentReviewStatus fromApi(String value) {
    return values.firstWhere(
      (status) => status.apiValue == value,
      orElse: () => throw FormatException('Unknown document status: $value'),
    );
  }

  String label(AppLocalizations l10n) => switch (this) {
        DocumentReviewStatus.formatInvalid => l10n.documentStatusFormatInvalid,
        DocumentReviewStatus.pendingReview => l10n.documentStatusPendingReview,
        DocumentReviewStatus.approved => l10n.documentStatusApproved,
        DocumentReviewStatus.rejected => l10n.documentStatusRejected,
      };

  /// Refused documents must be replaced before the listing can be submitted again.
  bool get needsReplacement => this == formatInvalid || this == rejected;
}

/// "2027-03-31", the date format the API uses.
String formatApiDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Metadata of an uploaded document, from `GET /owner/listings/{id}/documents`. The file itself is never included.
class ListingDocument {
  ListingDocument.fromJson(Map<String, dynamic> json)
      : type = DocumentType.fromApi(json['document_type'] as String),
        fileName = json['file_name'] as String?,
        contentType = json['content_type'] as String?,
        sizeBytes = json['size_bytes'] as int?,
        expiryDate = json['expiry_date'] == null ? null : DateTime.parse(json['expiry_date'] as String),
        status = DocumentReviewStatus.fromApi(json['validation_status'] as String),
        reviewNote = json['review_note'] as String?,
        uploadedAt = DateTime.parse(json['uploaded_at'] as String),
        hasFile = json['has_file'] as bool;

  final DocumentType type;
  final String? fileName;
  final String? contentType;
  final int? sizeBytes;
  final DateTime? expiryDate;
  final DocumentReviewStatus status;

  /// The administrator's note on the current file, for example why it was rejected.
  final String? reviewNote;
  final DateTime uploadedAt;
  final bool hasFile;
}

/// A file chosen on the device, read into memory (at most [DocumentLimits.maxBytes]) before it is sent.
class PickedDocument {
  const PickedDocument({required this.name, required this.bytes, required this.contentType});

  final String name;
  final Uint8List bytes;

  /// Detected from the file's own bytes, not from its name.
  final String contentType;
}
