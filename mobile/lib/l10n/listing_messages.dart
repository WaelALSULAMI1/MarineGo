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

/// Server `detail` texts for the 409 responses of the owner listing endpoints (backend/app/routers/owner.py).
const showcaseReadOnlyDetail = 'Showcase listings cannot be changed';
const hasBookingsDetail = 'Listings with bookings cannot be deleted; archive it instead';
const incompleteDetail = 'Complete the listing details and upload every required document before submitting';
const documentsLockedDetail = 'Documents can only be changed while the listing is a draft or rejected';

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
      case 409 when error.detail == documentsLockedDetail:
        return l10n.documentsLockedNotice;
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
    ListingInputError.invalidMapsUrl => l10n.errorMapsUrl,
    ListingInputError.endBeforeStart => l10n.errorEndBeforeStart,
    ListingInputError.durationTooShort => l10n.errorDurationTooShort(ListingLimits.durationMinMinutes),
    ListingInputError.durationTooLong => l10n.errorDurationTooLong(ListingLimits.durationMaxMinutes ~/ 60),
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
    409 when error.detail == incompleteDetail => l10n.listingIncompleteNotice,
    409 => l10n.listingActionConflict,
    422 => l10n.listingRejectedByServer,
    _ => l10n.authErrorUnavailable,
  };
}
