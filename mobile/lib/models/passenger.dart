import 'booking.dart';
import 'trip.dart';

/// One saved passenger of the customer's booking, from `/bookings/{id}/passengers`.
class Passenger {
  Passenger.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        fullName = json['full_name'] as String,
        idNumber = json['id_number'] as String;

  final int id;
  final String fullName;
  final String idNumber;
}

/// A booking's passenger list as its customer sees it. The seat count, type and status come from the server.
class BookingPassengers {
  BookingPassengers.fromJson(Map<String, dynamic> json)
      : bookingId = json['booking_id'] as int,
        tripTitle = json['trip_title'] as String,
        bookingType = BookingType.fromApi(json['booking_type'] as String)!,
        status = BookingStatus.fromApi(json['status'] as String),
        departureAt = DateTime.parse(json['departure_at'] as String),
        seatCount = json['seat_count'] as int,
        submitted = json['submitted'] as int,
        remaining = json['remaining'] as int,
        complete = json['complete'] as bool,
        canEdit = json['can_edit'] as bool,
        version = json['version'] as int,
        passengers = [
          for (final item in json['passengers'] as List) Passenger.fromJson(item as Map<String, dynamic>),
        ];

  final int bookingId;
  final String tripTitle;
  final BookingType bookingType;
  final BookingStatus status;
  final DateTime departureAt;
  final int seatCount;
  final int submitted;
  final int remaining;
  final bool complete;
  final bool canEdit;
  final int version;
  final List<Passenger> passengers;

}

/// What the app sends for one passenger. [id] is set for a passenger that is already saved.
class PassengerDraft {
  const PassengerDraft({this.id, required this.fullName, required this.idNumber});

  final int? id;
  final String fullName;
  final String idNumber;

  Map<String, Object?> toJson() => {
        if (id != null) 'id': id,
        'full_name': fullName,
        'id_number': idNumber,
      };
}

class ManifestPassenger {
  ManifestPassenger.fromJson(Map<String, dynamic> json)
      : fullName = json['full_name'] as String,
        idNumberLast4 = json['id_number_last4'] as String;

  final String fullName;
  final String idNumberLast4;
}

class ManifestBooking {
  ManifestBooking.fromJson(Map<String, dynamic> json)
      : bookingId = json['booking_id'] as int,
        bookingType = BookingType.fromApi(json['booking_type'] as String)!,
        status = BookingStatus.fromApi(json['status'] as String),
        seatCount = json['seat_count'] as int,
        submitted = json['submitted'] as int,
        complete = json['complete'] as bool,
        passengers = [
          for (final item in json['passengers'] as List) ManifestPassenger.fromJson(item as Map<String, dynamic>),
        ],
        payment = json['payment'] == null ? null : SimulatedPayment.fromJson(json['payment'] as Map<String, dynamic>),
        canConfirmCompletion = json['can_confirm_completion'] as bool,
        canCancel = json['can_cancel'] as bool;

  final int bookingId;
  final BookingType bookingType;
  final BookingStatus status;
  final int seatCount;
  final int submitted;
  final bool complete;
  final List<ManifestPassenger> passengers;

  /// The simulated payment as the owner sees it: no amount, no customer details.
  final SimulatedPayment? payment;
  final bool canConfirmCompletion;
  final bool canCancel;

  int get missing => seatCount > submitted ? seatCount - submitted : 0;
}

class ManifestDeparture {
  ManifestDeparture.fromJson(Map<String, dynamic> json)
      : departureAt = DateTime.parse(json['departure_at'] as String),
        reserved = json['reserved'] as int,
        submitted = json['submitted'] as int,
        complete = json['complete'] as bool,
        bookings = [
          for (final item in json['bookings'] as List) ManifestBooking.fromJson(item as Map<String, dynamic>),
        ];

  final DateTime departureAt;
  final int reserved;
  final int submitted;
  final bool complete;
  final List<ManifestBooking> bookings;
}

/// The boat owner's read-only passenger list for one of their listings, from `/owner/listings/{id}/manifest`.
class PassengerManifest {
  PassengerManifest.fromJson(Map<String, dynamic> json)
      : listingId = json['listing_id'] as int,
        title = json['title'] as String,
        departures = [
          for (final item in json['departures'] as List) ManifestDeparture.fromJson(item as Map<String, dynamic>),
        ];

  final int listingId;
  final String title;
  final List<ManifestDeparture> departures;

}
