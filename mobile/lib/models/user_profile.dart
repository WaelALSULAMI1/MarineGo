import 'verification.dart';

enum UserRole {
  customer('customer'),
  boatOwner('boat_owner'),
  administrator('administrator');

  const UserRole(this.apiValue);

  final String apiValue;

  static UserRole fromApi(String value) {
    return values.firstWhere(
      (role) => role.apiValue == value,
      orElse: () => throw FormatException('Unknown role: $value'),
    );
  }
}

/// What a new user types about themselves at sign-up. Sent to `POST /me` once the Firebase account exists.
class ProfileDraft {
  const ProfileDraft({required this.fullName, required this.role, this.businessName});

  final String fullName;
  final UserRole role;
  final String? businessName;

  Map<String, Object?> toJson() => {
        'full_name': fullName,
        'role': role.apiValue,
        if (businessName != null) 'business_name': businessName,
      };
}

class UserProfile {
  UserProfile.fromJson(Map<String, dynamic> json)
      : fullName = json['full_name'] as String,
        email = json['email'] as String,
        role = UserRole.fromApi(json['role'] as String),
        emailVerified = json['email_verified'] as bool,
        businessName = json['business_name'] as String?,
        verifiedOperator = json['verified_operator'] as bool?;

  final String fullName;
  final String email;
  final UserRole role;
  final bool emailVerified;
  final String? businessName;
  final bool? verifiedOperator;

  /// The first part of the full name, for short greetings. The stored full name itself is not changed.
  String get firstName => fullName.trim().split(RegExp(r'\s+')).first;
}

/// One of the signed-in user's in-app notifications (Issue #13).
class AppNotification {
  AppNotification.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        type = json['type'] as String,
        message = json['message'] as String,
        bookingId = json['booking_id'] as int?,
        sentAt = DateTime.parse(json['sent_at'] as String),
        read = json['read'] as bool,
        reason = json['reason'] as String?,
        refunded = json['refunded'] as bool?;

  final int id;

  /// The server's notification type, such as `booking_confirmation`; the app shows a localized text for it.
  final String type;

  /// The server's text, in English; shown only for notifications the app has no text of its own for.
  final String message;
  final int? bookingId;
  final DateTime sentAt;
  final bool read;

  /// The boat owner's reason for cancelling the user's booking, exactly as they wrote it; null otherwise.
  final String? reason;

  /// With [reason]: whether a held payment was refunded.
  final bool? refunded;
}

/// The user's latest notifications and how many of all their notifications are unread, from `/me/notifications`.
class NotificationInbox {
  NotificationInbox.fromJson(Map<String, dynamic> json)
      : unreadCount = json['unread_count'] as int,
        notifications = [
          for (final item in json['notifications'] as List) AppNotification.fromJson(item as Map<String, dynamic>),
        ];

  final int unreadCount;
  final List<AppNotification> notifications;
}

class OwnerSummary {
  OwnerSummary.fromJson(Map<String, dynamic> json)
      : verifiedOperator = json['verified_operator'] as bool,
        verificationStatus = OwnerStatus.fromApi(json['verification_status'] as String),
        listingCounts = (json['listing_counts'] as Map<String, dynamic>).cast<String, int>();

  final bool verifiedOperator;
  final OwnerStatus verificationStatus;
  final Map<String, int> listingCounts;
}

/// Counts for the administrator dashboard, from `GET /admin/summary`.
class AdminSummary {
  AdminSummary.fromJson(Map<String, dynamic> json)
      : usersByRole = (json['users_by_role'] as Map<String, dynamic>).cast<String, int>(),
        verificationRequests = json['verification_requests'] as int,
        verifiedOwners = json['verified_owners'] as int,
        suspendedOwners = json['suspended_owners'] as int,
        registeredBoats = json['registered_boats'] as int,
        boatsAwaitingApproval = json['boats_awaiting_approval'] as int,
        publishedListings = json['published_listings'] as int,
        suspendedListings = json['suspended_listings'] as int;

  final Map<String, int> usersByRole;
  final int verificationRequests;
  final int verifiedOwners;
  final int suspendedOwners;
  final int registeredBoats;
  final int boatsAwaitingApproval;
  final int publishedListings;
  final int suspendedListings;
}
