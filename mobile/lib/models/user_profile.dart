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
}

class OwnerSummary {
  OwnerSummary.fromJson(Map<String, dynamic> json)
      : verifiedOperator = json['verified_operator'] as bool,
        listingCounts = (json['listing_counts'] as Map<String, dynamic>).cast<String, int>();

  final bool verifiedOperator;
  final Map<String, int> listingCounts;
}

class AdminSummary {
  AdminSummary.fromJson(Map<String, dynamic> json)
      : usersByRole = (json['users_by_role'] as Map<String, dynamic>).cast<String, int>(),
        listingsPendingReview = json['listings_pending_review'] as int,
        documentsPendingReview = json['documents_pending_review'] as int;

  final Map<String, int> usersByRole;
  final int listingsPendingReview;
  final int documentsPendingReview;
}
