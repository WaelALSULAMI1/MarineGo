import 'package:material_ui/material_ui.dart';

import '../models/owner_listing.dart';
import '../models/trip.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/document_files.dart';
import '../services/listing_validators.dart';
import 'app_localizations.dart';
import 'auth_messages.dart';
import 'formatters.dart';

/// "SAR 150 per person", or just the price for listings created before the booking type existed.
String priceWithUnit(num price, BookingType? bookingType, AppLocalizations l10n) {
  final amount = l10n.priceSar(formatPrice(price, l10n.localeName));
  return bookingType == null ? amount : l10n.priceWithUnit(amount, bookingType.priceUnit(l10n));
}

String listingScheduleText(OwnerListing listing, AppLocalizations l10n) {
  final start = listing.startTime;
  final end = listing.endTime;
  if (start == null || end == null) {
    return l10n.scheduleNotSet;
  }
  return l10n.timeRange(formatTime(start, l10n), formatTime(end, l10n));
}

/// Price, how the trip is sold, capacity and schedule rows for a listing's fact card.
List<(IconData, String, String)> tripFacts(
  AppLocalizations l10n, {
  required num price,
  required BookingType? bookingType,
  required int capacity,
  required TimeOfDay? startTime,
  required TimeOfDay? endTime,
  required int? durationMinutes,
  required String? mapsUrl,
}) {
  return [
    (Icons.payments_outlined, l10n.priceLabel, priceWithUnit(price, bookingType, l10n)),
    if (bookingType != null) (Icons.groups_outlined, l10n.bookingTypeLabel, bookingType.label(l10n)),
    (Icons.people_outline, l10n.capacityLabel, l10n.passengers(capacity)),
    (Icons.login, l10n.startTimeLabel, startTime == null ? l10n.scheduleNotSet : formatTime(startTime, l10n)),
    (Icons.logout, l10n.endTimeLabel, endTime == null ? l10n.scheduleNotSet : formatTime(endTime, l10n)),
    if (durationMinutes != null) (Icons.timelapse, l10n.durationLabel, formatDuration(l10n, durationMinutes)),
    if (mapsUrl != null) (Icons.map_outlined, l10n.mapsUrlLabel, mapsUrl),
  ];
}

/// Server `detail` texts for the 409 responses of the owner listing endpoints (backend/app/routers/owner.py).
const showcaseReadOnlyDetail = 'Showcase listings cannot be changed';
const hasBookingsDetail = 'Listings with bookings cannot be deleted; archive it instead';
const notPublishableDetail = 'The listing cannot be published yet';
const bookedChangeDetail =
    'This trip has upcoming bookings: its times, booking type, trip type, marina, boat and captain cannot change, '
    'amenities can only be added, and its capacity cannot be lower than the seats already booked on a departure';

/// Server `detail` texts of the owner boat and captain endpoints.
const fleetDuplicateDetail = 'You already registered this';
const fleetInUseDetail =
    'A published listing or an upcoming booking uses it; unpublish the listing, or wait until its bookings are over';
const fleetCapacityBookedDetail =
    'The capacity cannot be lower than the seats already booked on an upcoming trip with this boat';

/// A message for a failed verification request: a document upload, or a boat or captain change.
String verificationFailureText(Object error, AppLocalizations l10n) {
  if (error is ApiException) {
    switch (error.statusCode) {
      case 409 when error.detail == fleetDuplicateDetail:
        return l10n.fleetDuplicate;
      case 409 when error.detail == fleetInUseDetail:
        return l10n.fleetInUse;
      case 409 when error.detail == fleetCapacityBookedDetail:
        return l10n.fleetCapacityBooked;
      case 404 when error.detail == 'Boat not found' || error.detail == 'Captain not found':
        return l10n.fleetNotFound;
      case 422 when error.detail == null:
        return l10n.listingRejectedByServer;
    }
  }
  return documentFailureText(error, l10n);
}

/// "340 KB" or "1.2 MB".
String formatFileSize(int bytes, AppLocalizations l10n) {
  if (bytes < 1024 * 1024) {
    return l10n.fileSizeKb((bytes / 1024).ceil());
  }
  return l10n.fileSizeMb((bytes / (1024 * 1024)).toStringAsFixed(1));
}

String documentFileErrorText(DocumentFileError error, AppLocalizations l10n) {
  return switch (error) {
    DocumentFileError.empty => l10n.documentErrorEmpty,
    DocumentFileError.tooLarge => l10n.documentErrorTooLarge(DocumentLimits.maxBytes ~/ (1024 * 1024)),
    DocumentFileError.unsupportedType => l10n.documentErrorUnsupported,
    DocumentFileError.contentMismatch => l10n.documentErrorContentMismatch,
  };
}

/// A message for a failed document request. Falls back to the listing messages for other errors.
String documentFailureText(Object error, AppLocalizations l10n) {
  if (error is ApiException) {
    switch (error.statusCode) {
      case 413:
        return documentFileErrorText(DocumentFileError.tooLarge, l10n);
      case 415:
        return l10n.documentErrorUnsupported;
      case 422:
        return l10n.documentErrorContentMismatch;
      case 503:
        return l10n.documentErrorStorage;
      case 404 when error.detail != 'Listing not found':
        return l10n.documentNotFound;
    }
  }
  return listingFailureText(error, l10n);
}

String listingInputErrorText(ListingInputError error, AppLocalizations l10n, {int min = 0, int max = 0}) {
  return switch (error) {
    ListingInputError.required => l10n.errorRequired,
    ListingInputError.tooShort => l10n.errorMinLength(min),
    ListingInputError.tooLong => l10n.errorMaxLength(max),
    ListingInputError.needsLetters => l10n.errorTextNeedsLetters,
    ListingInputError.invalidCharacters => l10n.errorInvalidCharacters,
    ListingInputError.invalidPrice => l10n.errorPriceInvalid,
    ListingInputError.priceTooHigh => l10n.errorPriceTooHigh(ListingLimits.priceMax),
    ListingInputError.invalidCapacity => l10n.errorCapacityInvalid,
    ListingInputError.capacityTooHigh => l10n.errorCapacityTooHigh(ListingLimits.capacityMax),
    ListingInputError.endBeforeStart => l10n.errorEndBeforeStart,
    ListingInputError.durationTooShort => l10n.errorDurationTooShort(ListingLimits.durationMinMinutes),
    ListingInputError.durationTooLong => l10n.errorDurationTooLong(ListingLimits.durationMaxMinutes ~/ 60),
    ListingInputError.invalidRegistration => l10n.errorRegistrationInvalid,
  };
}

/// Adapts a listing validator to the `validator` parameter of a TextFormField.
String? Function(String?) listingValidator(
  ListingInputError? Function(String?) validate,
  AppLocalizations l10n, {
  int min = 0,
  int max = 0,
}) {
  return (value) {
    final error = validate(value);
    return error == null ? null : listingInputErrorText(error, l10n, min: min, max: max);
  };
}

/// A message for a failed owner listing request.
String listingFailureText(Object error, AppLocalizations l10n) {
  if (error is AuthException) {
    return authFailureText(error.failure, l10n);
  }
  if (error is! ApiException) {
    return l10n.authErrorUnavailable;
  }
  return switch (error.statusCode) {
    null => l10n.authErrorNetwork,
    401 => l10n.sessionExpiredNotice,
    403 => l10n.ownerOnlyHint,
    404 => l10n.listingNotFound,
    409 when error.detail == showcaseReadOnlyDetail => l10n.showcaseReadOnly,
    409 when error.detail == hasBookingsDetail => l10n.listingHasBookings,
    409 when error.detail == notPublishableDetail => l10n.listingIncompleteNotice,
    409 when error.detail == bookedChangeDetail => l10n.listingBookedChange,
    409 => l10n.listingActionConflict,
    422 => l10n.listingRejectedByServer,
    _ => l10n.authErrorUnavailable,
  };
}

/// Server `detail` texts of the administrator endpoints (backend/app/admin_review.py, routers/admin.py).
const reviewChangedDetails = {
  'It changed since you opened it; reload it and review it again',
  'This decision does not apply to the current state; reload and review it again',
};
const checksFailedDetail = 'The document does not pass the file and date checks, so it cannot be approved';
const fileMissingDetail = 'The document file is missing; the owner must upload it again';
const fileDamagedDetail = 'The stored document file is damaged and cannot be opened';
const alreadySuspendedDetail = 'Already suspended with a different reason; restore it first';
const restoreBlockedPrefix = 'The listing cannot be restored until its requirements are met again';

/// A message for a failed administrator request.
String reviewFailureText(Object error, AppLocalizations l10n) {
  if (error is ApiException) {
    switch (error.statusCode) {
      case 403:
        return l10n.adminOnlyHint;
      case 404 when error.detail == fileMissingDetail:
        return l10n.reviewFileMissing;
      case 404:
        return l10n.reviewNotAvailable;
      case 409 when reviewChangedDetails.contains(error.detail):
        return l10n.reviewChanged;
      case 409 when error.detail == checksFailedDetail:
        return l10n.reviewChecksFailed;
      case 409 when error.detail == fileDamagedDetail:
        return l10n.reviewFileDamaged;
      case 409 when error.detail == alreadySuspendedDetail:
        return l10n.alreadySuspended;
      case 409 when error.detail?.startsWith(restoreBlockedPrefix) ?? false:
        return l10n.restoreBlocked;
      case 409:
        return l10n.reviewNotAvailable;
      case 422:
        return l10n.rejectionNoteRequired;
    }
  }
  return listingFailureText(error, l10n);
}
