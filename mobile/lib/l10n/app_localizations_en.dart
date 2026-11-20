// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'MarineGo';

  @override
  String get homeTagline => 'Discover safe and trusted marine trips';

  @override
  String welcomeGreeting(String name) {
    return 'Welcome, $name 👋';
  }

  @override
  String get searchHint => 'Search trips or marinas...';

  @override
  String get categoryAll => 'All';

  @override
  String get categoryLeisure => 'Leisure';

  @override
  String get categoryFishing => 'Fishing';

  @override
  String get categoryDiving => 'Diving';

  @override
  String get categoryWaterSports => 'Water sports';

  @override
  String get categorySeaTransport => 'Sea transport';

  @override
  String get loadingTrips => 'Loading trips...';

  @override
  String get tripsLoadFailed => 'Could not load trips';

  @override
  String get tripsLoadFailedHint =>
      'Check the connection to the server, then try again.';

  @override
  String get tripLoadFailed => 'Could not load trip details';

  @override
  String get noTripsAvailable => 'No trips are available right now';

  @override
  String get noTripsAvailableHint =>
      'Trips will appear here once they are approved.';

  @override
  String get showcaseBadge => 'Showcase';

  @override
  String get showcaseNotice =>
      'These trips are showcase content for demonstration. They are not real offers and cannot be booked.';

  @override
  String get showcaseTripNotice =>
      'This is a showcase trip for demonstration only and cannot be booked.';

  @override
  String tripsFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trips',
      one: '1 trip',
      zero: 'No trips',
    );
    return '$_temp0';
  }

  @override
  String get noTripsFound => 'No trips match your search.';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String priceSar(String price) {
    return 'SAR $price';
  }

  @override
  String passengers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count passengers',
      one: '1 passenger',
    );
    return '$_temp0';
  }

  @override
  String hours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String minutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String hoursAndMinutes(String hours, String minutes) {
    return '$hours $minutes';
  }

  @override
  String get timeAm => 'AM';

  @override
  String get timePm => 'PM';

  @override
  String timeRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get priceLabel => 'Price';

  @override
  String get capacityLabel => 'Capacity';

  @override
  String get startTimeLabel => 'Departs';

  @override
  String get endTimeLabel => 'Returns';

  @override
  String get durationLabel => 'Duration';

  @override
  String get operatorLabel => 'Operator';

  @override
  String get scheduleNote =>
      'Typical schedule in Saudi Arabia time (UTC+3). Not live availability.';

  @override
  String get aboutTrip => 'About this trip';

  @override
  String get weatherTitle => 'Smart weather assistant';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get weatherPlaceholder =>
      'Marine weather recommendations will appear here before each trip. No live weather data is shown in this version.';

  @override
  String get bookingUnavailable => 'Booking not available yet';

  @override
  String get bookingUnavailableHint =>
      'Online booking and protected payment will be added in a later release.';

  @override
  String get locationTitle => 'Marina location';

  @override
  String get openInGoogleMaps => 'Open in Google Maps';

  @override
  String get locationLinkUnavailable => 'Location link not available.';

  @override
  String get mapOpenFailed => 'Could not open Google Maps.';

  @override
  String get serverChecking => 'Checking server connection...';

  @override
  String get serverConnected => 'Server connected';

  @override
  String get serverUnavailable => 'Server unavailable';

  @override
  String get serverUnavailableHint =>
      'Make sure the backend is running, then try again.';

  @override
  String get retry => 'Retry';

  @override
  String get switchLanguage => 'عربي';

  @override
  String get switchLanguageTooltip => 'Switch to Arabic';

  @override
  String get imageUnavailable => 'Image unavailable';

  @override
  String get account => 'Account';

  @override
  String get signIn => 'Sign in';

  @override
  String get signInTitle => 'Sign in to MarineGo';

  @override
  String get createAccount => 'Create account';

  @override
  String get createAccountTitle => 'Create your MarineGo account';

  @override
  String get noAccountPrompt => 'New to MarineGo? Create an account';

  @override
  String get haveAccountPrompt => 'Already have an account? Sign in';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get confirmPasswordLabel => 'Confirm password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String passwordPolicyHint(int min) {
    return 'At least $min characters, including a letter and a number.';
  }

  @override
  String get fullNameLabel => 'Full name';

  @override
  String get businessNameLabel => 'Business name';

  @override
  String get accountTypeLabel => 'Account type';

  @override
  String get roleCustomer => 'Customer';

  @override
  String get roleBoatOwner => 'Boat owner';

  @override
  String get roleAdministrator => 'Administrator';

  @override
  String get profileSetupTitle => 'Complete your profile';

  @override
  String get profileSetupHint =>
      'Choose how you will use MarineGo. Administrator accounts are assigned by the MarineGo team only.';

  @override
  String get boatOwnerSetupHint =>
      'A boat owner account can offer trips only after an administrator approves the listing documents.';

  @override
  String get saveProfile => 'Save profile';

  @override
  String get profileSaveFailedNotice =>
      'Your account was created, but your details could not be saved yet. Check them and try again.';

  @override
  String get signOut => 'Sign out';

  @override
  String get useAnotherAccount => 'Use another account';

  @override
  String get refreshVerificationStatus =>
      'I\'ve verified my email – refresh status';

  @override
  String get resendVerificationEmail => 'Resend verification email';

  @override
  String verificationEmailSent(String email) {
    return 'A verification email was sent to $email. Check your inbox and spam folder. You can request another one in a minute.';
  }

  @override
  String get emailStillNotVerified =>
      'Still not verified. Open the link in the email we sent you, then refresh the status again.';

  @override
  String get loadingAccount => 'Loading your account...';

  @override
  String get profileLoadFailed => 'Could not load your profile';

  @override
  String get authNotConfigured => 'Sign-in is not available in this version';

  @override
  String get authNotConfiguredHint =>
      'Sign-in has not been set up for this build. You can still browse trips.';

  @override
  String get sessionExpiredNotice =>
      'Your session has expired. Please sign in again.';

  @override
  String get emailVerified => 'Email verified';

  @override
  String get emailNotVerified =>
      'Email not verified yet. Check your inbox for the verification link.';

  @override
  String get ownerAreaTitle => 'Boat owner area';

  @override
  String get operatorVerified =>
      'Verified operator: an administrator has approved at least one of your listings.';

  @override
  String get operatorNotVerified =>
      'Not verified yet: your trips appear to customers only after an administrator approves their documents.';

  @override
  String get listingsApproved => 'Approved';

  @override
  String get listingsPendingReview => 'Pending review';

  @override
  String get listingsDraft => 'Drafts';

  @override
  String get listingsRejected => 'Rejected';

  @override
  String get ownerToolsComingSoon =>
      'Creating and managing listings will be added in a later release.';

  @override
  String get adminAreaTitle => 'Administration';

  @override
  String get adminCustomers => 'Customers';

  @override
  String get adminBoatOwners => 'Boat owners';

  @override
  String get adminAdministrators => 'Administrators';

  @override
  String get adminListingsPending => 'Listings awaiting review';

  @override
  String get adminDocumentsPending => 'Documents awaiting review';

  @override
  String get adminToolsComingSoon =>
      'Document review tools will be added in a later release.';

  @override
  String get customerAreaHint =>
      'Trip booking will be available in a later release.';

  @override
  String get sectionLoadFailed => 'Could not load this section.';

  @override
  String get errorRequired => 'This field is required';

  @override
  String get errorInvalidEmail =>
      'Enter a valid email address, for example name@example.com';

  @override
  String get errorNameNeedsLetters => 'The name must contain letters';

  @override
  String get errorInvalidName =>
      'The name contains characters that are not allowed';

  @override
  String errorMinLength(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Enter at least $count characters',
      one: 'Enter at least 1 character',
    );
    return '$_temp0';
  }

  @override
  String errorMaxLength(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Use at most $count characters',
      one: 'Use at most 1 character',
    );
    return '$_temp0';
  }

  @override
  String get errorPasswordNeedsLetterAndNumber =>
      'Include at least one letter and one number';

  @override
  String get errorPasswordMismatch => 'Passwords do not match';

  @override
  String get authErrorInvalidEmail => 'This email address is not valid.';

  @override
  String get authErrorInvalidCredentials => 'Incorrect email or password.';

  @override
  String get authErrorEmailInUse =>
      'This email cannot be used to create a new account. If it is yours, try signing in.';

  @override
  String get authErrorWeakPassword =>
      'This password is too weak. Choose a stronger one.';

  @override
  String get authErrorAccountDisabled =>
      'This account has been disabled. Contact MarineGo support.';

  @override
  String get authErrorTooManyAttempts =>
      'Too many attempts. Wait a few minutes, then try again.';

  @override
  String get authErrorNetwork =>
      'No connection. Check your internet connection and try again.';

  @override
  String get authErrorProfileExists =>
      'A profile already exists for this account or email.';

  @override
  String get authErrorUnavailable =>
      'Something went wrong. Please try again later.';
}
