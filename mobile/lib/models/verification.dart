import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import 'listing_document.dart';

T _fromApi<T extends Enum>(List<T> values, String value, String Function(T) apiValue) {
  return values.firstWhere(
    (item) => apiValue(item) == value,
    orElse: () => throw FormatException('Unknown value: $value'),
  );
}

DateTime? _date(Object? value) => value == null ? null : DateTime.parse(value as String);

/// An owner's verification, worked out by the server from their identity document (backend/app/eligibility.py).
/// It is MarineGo's own check, not a government certification.
enum OwnerStatus {
  unverified('unverified'),
  pending('pending'),
  verified('verified'),
  expired('expired'),
  rejected('rejected'),
  suspended('suspended');

  const OwnerStatus(this.apiValue);

  final String apiValue;

  static OwnerStatus fromApi(String value) => _fromApi(values, value, (status) => status.apiValue);

  String label(AppLocalizations l10n) => switch (this) {
        OwnerStatus.unverified => l10n.verificationUnverified,
        OwnerStatus.pending => l10n.verificationPending,
        OwnerStatus.verified => l10n.verificationVerified,
        OwnerStatus.expired => l10n.verificationExpired,
        OwnerStatus.rejected => l10n.verificationRejected,
        OwnerStatus.suspended => l10n.verificationSuspended,
      };

  (IconData, Color) get style => verificationStyle(apiValue);
}

enum BoatStatus {
  verified('verified'),
  pending('pending'),
  rejected('rejected'),
  incomplete('incomplete'),
  suspended('suspended'),
  archived('archived');

  const BoatStatus(this.apiValue);

  final String apiValue;

  static BoatStatus fromApi(String value) => _fromApi(values, value, (status) => status.apiValue);

  String label(AppLocalizations l10n) => switch (this) {
        BoatStatus.verified => l10n.verificationVerified,
        BoatStatus.pending => l10n.verificationPending,
        BoatStatus.rejected => l10n.verificationRejected,
        BoatStatus.incomplete => l10n.verificationIncomplete,
        BoatStatus.suspended => l10n.verificationSuspended,
        BoatStatus.archived => l10n.statusArchived,
      };

  (IconData, Color) get style => verificationStyle(apiValue);
}

/// The state of one document of an owner, boat or captain; also a captain's status.
enum DocumentState {
  verified('verified'),
  pending('pending'),
  expired('expired'),
  rejected('rejected'),
  missing('missing'),
  archived('archived');

  const DocumentState(this.apiValue);

  final String apiValue;

  static DocumentState fromApi(String value) => _fromApi(values, value, (state) => state.apiValue);

  String label(AppLocalizations l10n) => switch (this) {
        DocumentState.verified => l10n.verificationVerified,
        DocumentState.pending => l10n.verificationPending,
        DocumentState.expired => l10n.verificationExpired,
        DocumentState.rejected => l10n.verificationRejected,
        DocumentState.missing => l10n.documentNotUploaded,
        DocumentState.archived => l10n.statusArchived,
      };

  (IconData, Color) get style => verificationStyle(apiValue);
}

/// One icon and colour per verification word, so every screen shows the same state the same way.
(IconData, Color) verificationStyle(String state) => switch (state) {
      'verified' => (Icons.verified_outlined, AppColors.success),
      'pending' => (Icons.hourglass_top, AppColors.gold),
      'suspended' || 'rejected' || 'expired' => (Icons.error_outline, AppColors.error),
      _ => (Icons.upload_file, AppColors.muted),
    };

/// Why a listing cannot be published or booked yet (`publish_blockers`).
enum PublishBlocker {
  ownerNotVerified('owner_not_verified'),
  ownerSuspended('owner_suspended'),
  boatMissing('boat_missing'),
  boatNotVerified('boat_not_verified'),
  capacityExceedsBoat('capacity_exceeds_boat'),
  captainMissing('captain_missing'),
  captainNotVerified('captain_not_verified'),
  marinaMissing('marina_missing'),
  detailsIncomplete('details_incomplete');

  const PublishBlocker(this.apiValue);

  final String apiValue;

  static PublishBlocker fromApi(String value) => _fromApi(values, value, (blocker) => blocker.apiValue);

  String label(AppLocalizations l10n) => switch (this) {
        PublishBlocker.ownerNotVerified => l10n.blockerOwnerNotVerified,
        PublishBlocker.ownerSuspended => l10n.blockerOwnerSuspended,
        PublishBlocker.boatMissing => l10n.blockerBoatMissing,
        PublishBlocker.boatNotVerified => l10n.blockerBoatNotVerified,
        PublishBlocker.capacityExceedsBoat => l10n.blockerCapacityExceedsBoat,
        PublishBlocker.captainMissing => l10n.blockerCaptainMissing,
        PublishBlocker.captainNotVerified => l10n.blockerCaptainNotVerified,
        PublishBlocker.marinaMissing => l10n.blockerMarinaMissing,
        PublishBlocker.detailsIncomplete => l10n.blockerDetailsIncomplete,
      };

  /// Blockers the owner fixes on the verification screen rather than in the trip form.
  bool get needsVerification => switch (this) {
        PublishBlocker.ownerNotVerified ||
        PublishBlocker.boatNotVerified ||
        PublishBlocker.captainNotVerified ||
        PublishBlocker.boatMissing ||
        PublishBlocker.captainMissing =>
          true,
        _ => false,
      };
}

/// What the operator says is available on board. Shown to customers; it never changes the price.
enum Amenity {
  meals('meals', Icons.restaurant_outlined),
  drinks('drinks', Icons.local_cafe_outlined),
  snacks('snacks', Icons.cookie_outlined),
  fishingEquipment('fishing_equipment', Icons.phishing_outlined),
  snorkelingEquipment('snorkeling_equipment', Icons.scuba_diving_outlined),
  shadedSeating('shaded_seating', Icons.beach_access_outlined),
  toilet('toilet', Icons.wc_outlined),
  audioSystem('audio_system', Icons.speaker_outlined);

  const Amenity(this.apiValue, this.icon);

  final String apiValue;
  final IconData icon;

  static Amenity fromApi(String value) => _fromApi(values, value, (amenity) => amenity.apiValue);

  static List<Amenity> listFromJson(Object? json) => [for (final value in json as List) fromApi(value as String)];

  String label(AppLocalizations l10n) => switch (this) {
        Amenity.meals => l10n.amenityMeals,
        Amenity.drinks => l10n.amenityDrinks,
        Amenity.snacks => l10n.amenitySnacks,
        Amenity.fishingEquipment => l10n.amenityFishingEquipment,
        Amenity.snorkelingEquipment => l10n.amenitySnorkelingEquipment,
        Amenity.shadedSeating => l10n.amenityShadedSeating,
        Amenity.toilet => l10n.amenityToilet,
        Amenity.audioSystem => l10n.amenityAudioSystem,
      };
}

/// One version of the owner's identity, boat or captain document, from `GET /owner/documents`.
class OwnerDocument {
  OwnerDocument.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        type = DocumentType.fromApi(json['document_type'] as String),
        boatId = json['boat_id'] as int?,
        captainId = json['captain_id'] as int?,
        fileName = json['file_name'] as String,
        contentType = json['content_type'] as String,
        expiryDate = _date(json['expiry_date']),
        status = DocumentReviewStatus.fromApi(json['validation_status'] as String),
        reviewNote = json['review_note'] as String?,
        uploadedAt = DateTime.parse(json['uploaded_at'] as String);

  final int id;
  final DocumentType type;
  final int? boatId;
  final int? captainId;
  final String fileName;
  final String contentType;
  final DateTime? expiryDate;
  final DocumentReviewStatus status;

  /// The administrator's note, for example why the file was rejected.
  final String? reviewNote;
  final DateTime uploadedAt;

  bool belongsTo({int? boatId, int? captainId}) => this.boatId == boatId && this.captainId == captainId;
}

class Boat {
  Boat.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        name = json['name'] as String,
        registrationNumber = json['registration_number'] as String,
        capacity = json['capacity'] as int,
        details = json['details'] as String?,
        status = BoatStatus.fromApi(json['status'] as String),
        detailsPending = json['review_status'] == 'pending_review',
        reviewNote = json['review_note'] as String?,
        suspensionNote = json['suspension_note'] as String?,
        licenseState = DocumentState.fromApi(json['license_state'] as String),
        registrationState = DocumentState.fromApi(json['registration_state'] as String),
        version = json['version'] as int;

  final int id;
  final String name;
  final String registrationNumber;
  final int capacity;
  final String? details;
  final BoatStatus status;

  /// The name, registration number and capacity wait for an administrator.
  final bool detailsPending;

  /// The administrator's note on the boat's details, for example why they were rejected.
  final String? reviewNote;
  final String? suspensionNote;
  final DocumentState licenseState;
  final DocumentState registrationState;
  final int version;
}

/// What the owner enters for a boat (`POST /owner/boats`, `PUT /owner/boats/{id}`).
class BoatDraft {
  const BoatDraft({required this.name, required this.registrationNumber, required this.capacity, this.details});

  final String name;
  final String registrationNumber;
  final int capacity;
  final String? details;

  Map<String, Object?> toJson() =>
      {'name': name, 'registration_number': registrationNumber, 'capacity': capacity, 'details': details};
}

class Captain {
  Captain.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        fullName = json['full_name'] as String,
        isOwner = json['is_owner'] as bool,
        status = DocumentState.fromApi(json['status'] as String);

  final int id;
  final String fullName;
  final bool isOwner;

  /// The state of the captain's license.
  final DocumentState status;
}
