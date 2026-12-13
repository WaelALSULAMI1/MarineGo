import 'dart:math';

import '../l10n/app_localizations.dart';
import 'trip.dart';

/// Departure dates and times are Saudi Arabia local time (UTC+03:00, no daylight saving), whatever the
/// device's time zone. The server sends ISO times with the offset; this turns them into Saudi wall time.
const saudiOffset = Duration(hours: 3);

/// A DateTime whose fields (year, hour, …) are the Saudi local time of [moment]. Format it as is.
DateTime saudiWallTime(DateTime moment) => moment.toUtc().add(saudiOffset);

/// A calendar date without a time, as the API expects it: `YYYY-MM-DD`.
String apiDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

DateTime parseApiDate(String value) {
  final parts = value.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

/// A random version 4 UUID. Generated once per booking attempt and sent again on retries, so the server
/// returns the first booking instead of creating a second one if a response was lost.
String newRequestId([Random? random]) {
  final source = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => source.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}

enum PricingUnit {
  perSeat('per_seat'),
  perBoat('per_boat');

  const PricingUnit(this.apiValue);

  final String apiValue;

  static PricingUnit fromApi(String value) => values.firstWhere(
        (unit) => unit.apiValue == value,
        orElse: () => throw FormatException('Unknown pricing unit: $value'),
      );
}

/// Why a departure cannot take a booking right now.
enum UnavailableReason {
  soldOut('sold_out'),
  notEnoughSeats('not_enough_seats'),
  chartered('chartered'),
  hasSharedBookings('has_shared_bookings');

  const UnavailableReason(this.apiValue);

  final String apiValue;

  static UnavailableReason? fromApi(String? value) =>
      value == null ? null : values.firstWhere((reason) => reason.apiValue == value);

  String label(AppLocalizations l10n) => switch (this) {
        UnavailableReason.soldOut => l10n.departureSoldOut,
        UnavailableReason.notEnoughSeats => l10n.departureNotEnoughSeats,
        UnavailableReason.chartered => l10n.departureChartered,
        UnavailableReason.hasSharedBookings => l10n.departureHasPassengers,
      };
}

class Quote {
  Quote.fromJson(Map<String, dynamic> json)
      : seatCount = json['seat_count'] as int,
        totalPriceSar = num.parse(json['total_price_sar'] as String),
        canBook = json['can_book'] as bool;

  final int seatCount;
  final num totalPriceSar;
  final bool canBook;
}

/// Seats left on one departure, from `GET /trips/{id}/availability`. Informative: the server checks again when
/// the booking is made.
class DepartureAvailability {
  DepartureAvailability.fromJson(Map<String, dynamic> json)
      : tripId = json['trip_id'] as int,
        date = parseApiDate(json['date'] as String),
        departureAt = DateTime.parse(json['departure_at'] as String),
        returnAt = DateTime.parse(json['return_at'] as String),
        bookingType = BookingType.fromApi(json['booking_type'] as String)!,
        pricingUnit = PricingUnit.fromApi(json['pricing_unit'] as String),
        unitPriceSar = num.parse(json['unit_price_sar'] as String),
        capacity = json['capacity'] as int,
        available = json['available'] as bool,
        remainingSeats = json['remaining_seats'] as int,
        maxPartySize = json['max_party_size'] as int,
        unavailableReason = UnavailableReason.fromApi(json['unavailable_reason'] as String?),
        bookableFrom = parseApiDate(json['bookable_from'] as String),
        bookableUntil = parseApiDate(json['bookable_until'] as String),
        quote = json['quote'] == null ? null : Quote.fromJson(json['quote'] as Map<String, dynamic>);

  final int tripId;
  final DateTime date;
  final DateTime departureAt;
  final DateTime returnAt;
  final BookingType bookingType;
  final PricingUnit pricingUnit;
  final num unitPriceSar;
  final int capacity;
  final bool available;
  final int remainingSeats;
  final int maxPartySize;
  final UnavailableReason? unavailableReason;
  final DateTime bookableFrom;
  final DateTime bookableUntil;
  final Quote? quote;
}

enum BookingStatus {
  pending('pending'),
  confirmed('confirmed'),
  cancelled('cancelled'),
  completed('completed');

  const BookingStatus(this.apiValue);

  final String apiValue;

  static BookingStatus fromApi(String value) => values.firstWhere(
        (status) => status.apiValue == value,
        orElse: () => throw FormatException('Unknown booking status: $value'),
      );

  String label(AppLocalizations l10n) => switch (this) {
        BookingStatus.pending => l10n.bookingStatusPending,
        BookingStatus.confirmed => l10n.bookingStatusConfirmed,
        BookingStatus.cancelled => l10n.bookingStatusCancelled,
        BookingStatus.completed => l10n.bookingStatusCompleted,
      };

  String explanation(AppLocalizations l10n) => switch (this) {
        BookingStatus.pending => l10n.bookingStatusPendingHint,
        BookingStatus.confirmed => l10n.bookingStatusConfirmedHint,
        BookingStatus.cancelled => l10n.bookingStatusCancelledHint,
        BookingStatus.completed => l10n.bookingStatusCompletedHint,
      };
}

/// The state of a booking's simulated payment (Issue #11). Prototype only: no real money is ever involved.
enum PaymentStatus {
  pending('pending'),
  held('held'),
  released('released'),
  refunded('refunded'),
  cancelled('cancelled');

  const PaymentStatus(this.apiValue);

  final String apiValue;

  static PaymentStatus fromApi(String value) => values.firstWhere(
        (status) => status.apiValue == value,
        orElse: () => throw FormatException('Unknown payment status: $value'),
      );

  String label(AppLocalizations l10n) => switch (this) {
        PaymentStatus.pending => l10n.paymentStatusPending,
        PaymentStatus.held => l10n.paymentStatusHeld,
        PaymentStatus.released => l10n.paymentStatusReleased,
        PaymentStatus.refunded => l10n.paymentStatusRefunded,
        PaymentStatus.cancelled => l10n.paymentStatusCancelled,
      };
}

/// A booking's simulated payment protection. The customer's view also has the amount; the boat owner's view (in
/// the passenger list) has only the state, the trip's end, their own confirmation and whether it is disputed.
class SimulatedPayment {
  SimulatedPayment.fromJson(Map<String, dynamic> json)
      : status = PaymentStatus.fromApi(json['status'] as String),
        amountSar = json['amount_sar'] == null ? null : num.parse(json['amount_sar'] as String),
        tripEndsAt = json['trip_ends_at'] == null ? null : DateTime.parse(json['trip_ends_at'] as String),
        ownerConfirmed = json['owner_confirmed_at'] != null,
        disputed = json['disputed'] as bool? ?? json['disputed_at'] != null;

  final PaymentStatus status;
  final num? amountSar;

  /// Completion can be confirmed from this time on.
  final DateTime? tripEndsAt;
  final bool ownerConfirmed;
  final bool disputed;
}

/// One of the signed-in customer's bookings, from `/bookings`.
class Booking {
  Booking.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        tripId = json['trip_id'] as int,
        tripTitle = json['trip_title'] as String,
        marinaName = json['marina_name'] as String,
        marinaNameEn = json['marina_name_en'] as String?,
        coverImage = json['cover_image'] as String?,
        bookingType = BookingType.fromApi(json['booking_type'] as String)!,
        pricingUnit = PricingUnit.fromApi(json['pricing_unit'] as String),
        departureAt = DateTime.parse(json['departure_at'] as String),
        returnAt = json['return_at'] == null ? null : DateTime.parse(json['return_at'] as String),
        seatCount = json['seat_count'] as int,
        unitPriceSar = json['unit_price_sar'] == null ? null : num.parse(json['unit_price_sar'] as String),
        totalPriceSar = json['total_price_sar'] == null ? null : num.parse(json['total_price_sar'] as String),
        status = BookingStatus.fromApi(json['status'] as String),
        createdAt = DateTime.parse(json['created_at'] as String),
        cancelledAt = json['cancelled_at'] == null ? null : DateTime.parse(json['cancelled_at'] as String),
        canCancel = json['can_cancel'] as bool,
        passengersSubmitted = json['passengers_submitted'] as int,
        canEditPassengers = json['can_edit_passengers'] as bool,
        payment = json['payment'] == null ? null : SimulatedPayment.fromJson(json['payment'] as Map<String, dynamic>),
        canPay = json['can_pay'] as bool,
        canConfirmCompletion = json['can_confirm_completion'] as bool,
        canDispute = json['can_dispute'] as bool,
        rating = json['rating'] as int?,
        canRate = json['can_rate'] as bool? ?? false,
        holdLeft = json['hold_seconds_left'] == null ? null : Duration(seconds: json['hold_seconds_left'] as int),
        holdExpired = json['hold_expired'] as bool? ?? false,
        tripVerified = json['trip_verified'] as bool? ?? true,
        completionOnHold = json['completion_on_hold'] as bool? ?? false;

  final int id;
  final int tripId;
  final String tripTitle;
  final String marinaName;
  final String? marinaNameEn;
  final String? coverImage;
  final BookingType bookingType;
  final PricingUnit pricingUnit;
  final DateTime departureAt;
  final DateTime? returnAt;
  final int seatCount;
  final num? unitPriceSar;
  final num? totalPriceSar;
  final BookingStatus status;
  final DateTime createdAt;
  final DateTime? cancelledAt;
  final bool canCancel;

  /// Passenger details saved so far, out of [seatCount].
  final int passengersSubmitted;
  final bool canEditPassengers;

  /// The simulated payment protection; null only for bookings made before it existed.
  final SimulatedPayment? payment;

  /// What the server allows now. The server checks again when the action is sent.
  final bool canPay;
  final bool canConfirmCompletion;
  final bool canDispute;

  /// The customer's 1-5 stars for this completed trip (Issue #12); [canRate] is the server's decision.
  final int? rating;
  final bool canRate;

  /// While the booking is unpaid: the time left to pay, by the server's clock when this booking was received. The
  /// countdown measures the time since then itself, so neither the device clock nor reopening the screen changes it.
  final Duration? holdLeft;

  /// The server cancelled the booking because it was not paid in time.
  final bool holdExpired;

  /// The trip still meets MarineGo's verification requirements; when it does not, an upcoming booking shows a
  /// warning (the reason is not shown to customers).
  final bool tripVerified;

  /// The trip, its owner or its boat is under review, so the trip cannot be confirmed and the payment stays held.
  final bool completionOnHold;

  bool get passengersComplete => passengersSubmitted >= seatCount;

  String? get imageAsset => coverImage == null ? null : 'assets/images/$coverImage';

  String localizedMarina(String languageCode) => localized(marinaName, marinaNameEn, languageCode);

  /// Upcoming bookings still hold seats; the rest are history.
  bool isUpcoming(DateTime now) =>
      departureAt.isAfter(now) && (status == BookingStatus.pending || status == BookingStatus.confirmed);
}

/// What the customer asks to book. The server decides the price and the status.
class BookingDraft {
  BookingDraft({
    required this.tripId,
    required this.departureDate,
    required this.seatCount,
    required this.bookingType,
    String? requestId,
  }) : requestId = requestId ?? newRequestId();

  final int tripId;
  final DateTime departureDate;
  final int seatCount;
  final BookingType bookingType;
  final String requestId;

  Map<String, Object?> toJson() => {
        'trip_id': tripId,
        'departure_date': apiDate(departureDate),
        'seat_count': seatCount,
        'booking_type': bookingType.apiValue,
        'request_id': requestId,
      };
}

/// The browse filters, sent to `GET /trips` as query parameters. The server does the filtering.
class TripFilters {
  const TripFilters({
    this.query = '',
    this.category,
    this.marina,
    this.bookingType,
    this.minPrice,
    this.maxPrice,
    this.minCapacity,
  });

  final String query;
  final TripCategory? category;
  final String? marina;
  final BookingType? bookingType;
  final num? minPrice;
  final num? maxPrice;
  final int? minCapacity;

  bool get hasPriceRange => minPrice != null || maxPrice != null;

  /// Whether anything narrows the results, so "clear all" has something to clear.
  bool get isEmpty =>
      query.trim().isEmpty &&
      category == null &&
      marina == null &&
      bookingType == null &&
      !hasPriceRange &&
      minCapacity == null;

  /// Filters from the filter sheet; the search text and category are set on the browse screen itself.
  int get sheetFilterCount =>
      [marina != null, bookingType != null, hasPriceRange, minCapacity != null].where((set) => set).length;

  Map<String, String> toQuery() => {
        if (query.trim().isNotEmpty) 'q': query.trim(),
        if (category != null) 'trip_type': category!.apiValue,
        if (marina != null) 'marina': marina!,
        if (bookingType != null) 'booking_type': bookingType!.apiValue,
        if (minPrice != null) 'min_price': minPrice!.toString(),
        if (maxPrice != null) 'max_price': maxPrice!.toString(),
        if (minCapacity != null) 'min_capacity': minCapacity!.toString(),
      };

  TripFilters copyWith({
    String? query,
    TripCategory? Function()? category,
    String? Function()? marina,
    BookingType? Function()? bookingType,
    (num?, num?)? priceRange,
    int? Function()? minCapacity,
  }) {
    return TripFilters(
      query: query ?? this.query,
      category: category == null ? this.category : category(),
      marina: marina == null ? this.marina : marina(),
      bookingType: bookingType == null ? this.bookingType : bookingType(),
      minPrice: priceRange == null ? minPrice : priceRange.$1,
      maxPrice: priceRange == null ? maxPrice : priceRange.$2,
      minCapacity: minCapacity == null ? this.minCapacity : minCapacity(),
    );
  }
}

class MarinaOption {
  MarinaOption.fromJson(Map<String, dynamic> json)
      : name = json['name'] as String,
        nameEn = json['name_en'] as String?;

  final String name;
  final String? nameEn;

  String localizedName(String languageCode) => localized(name, nameEn, languageCode);
}

/// What the filters can offer, from `GET /trips/filters`.
class TripFilterOptions {
  TripFilterOptions.fromJson(Map<String, dynamic> json)
      : marinas = [for (final item in json['marinas'] as List) MarinaOption.fromJson(item as Map<String, dynamic>)],
        tripTypes = [for (final item in json['trip_types'] as List) TripCategory.fromApi(item as String)],
        minPriceSar = json['min_price_sar'] == null ? null : num.parse(json['min_price_sar'] as String),
        maxPriceSar = json['max_price_sar'] == null ? null : num.parse(json['max_price_sar'] as String),
        maxCapacity = json['max_capacity'] as int?;

  final List<MarinaOption> marinas;
  final List<TripCategory> tripTypes;
  final num? minPriceSar;
  final num? maxPriceSar;
  final int? maxCapacity;
}
