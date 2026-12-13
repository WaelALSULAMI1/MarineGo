import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../models/booking.dart';
import '../services/api_client.dart';
import 'app_localizations.dart';
import 'formatters.dart';

/// Server `detail` texts of `backend/app/routers/bookings.py` for departures that cannot take a booking.
const unavailableDetails = {
  'This departure is sold out': UnavailableReason.soldOut,
  'Not enough seats are left on this departure': UnavailableReason.notEnoughSeats,
  'This departure has been chartered': UnavailableReason.chartered,
  'This departure already has passengers and cannot be chartered': UnavailableReason.hasSharedBookings,
};
const notBookableDetail = 'This trip cannot be booked';

/// Server `detail` (backend/app/escrow.py) when an unpaid booking's time to pay has run out.
const holdExpiredDetail = 'The time to pay for this booking has run out and its seats were released';

/// Server `detail` (backend/app/escrow.py) when a trip cannot be confirmed because it, its owner or its
/// boat is suspended.
const tripSuspendedDetail =
    'This trip is on hold under MarineGo review, so it cannot be confirmed now; the simulated payment stays held';

String sar(num amount, AppLocalizations l10n) => l10n.priceSar(formatPrice(amount, l10n.localeName));

/// "Friday, 4 December 2026" in the app language, for a calendar date.
String formatDay(DateTime day, AppLocalizations l10n) => DateFormat.yMMMMEEEEd(l10n.localeName).format(day);

/// The Saudi calendar date of an instant, such as a departure.
String formatSaudiDay(DateTime moment, AppLocalizations l10n) => formatDay(saudiWallTime(moment), l10n);

/// The Saudi wall-clock time of an instant, whatever the device's time zone.
String formatSaudiTime(DateTime moment, AppLocalizations l10n) {
  final local = saudiWallTime(moment);
  return formatTime(TimeOfDay(hour: local.hour, minute: local.minute), l10n);
}

/// Why a booking request failed, and whether choosing another date or party size could help.
class BookingFailure {
  const BookingFailure(this.message, {this.unavailable = false, this.retryable = false});

  final String message;

  /// The departure cannot take the booking: the customer should pick another date or fewer seats.
  final bool unavailable;

  /// Sending the same request again may work. The request ID stays the same, so it never books twice.
  final bool retryable;
}

BookingFailure bookingFailure(Object error, AppLocalizations l10n) {
  if (error is! ApiException) {
    return BookingFailure(l10n.bookingNetworkError, retryable: true);
  }
  final reason = unavailableDetails[error.detail];
  return switch (error.statusCode) {
    null => BookingFailure(l10n.bookingNetworkError, retryable: true),
    401 => BookingFailure(l10n.sessionExpiredNotice),
    403 => BookingFailure(l10n.customersOnlyBooking),
    404 => BookingFailure(l10n.tripNotBookable, unavailable: true),
    409 when reason != null => BookingFailure(reason.label(l10n), unavailable: true),
    409 when error.detail == notBookableDetail => BookingFailure(l10n.tripNotBookable, unavailable: true),
    422 => BookingFailure(l10n.tryAnotherDate, unavailable: true),
    _ when error.statusCode! >= 500 => BookingFailure(l10n.authErrorUnavailable, retryable: true),
    _ => BookingFailure(l10n.bookingFailed),
  };
}
