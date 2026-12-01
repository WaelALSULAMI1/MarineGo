import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'MarineGo'**
  String get appTitle;

  /// No description provided for @homeTagline.
  ///
  /// In en, this message translates to:
  /// **'Discover safe and trusted marine trips'**
  String get homeTagline;

  /// No description provided for @welcomeGreeting.
  ///
  /// In en, this message translates to:
  /// **'Welcome, {name} 👋'**
  String welcomeGreeting(String name);

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search trips or marinas...'**
  String get searchHint;

  /// No description provided for @categoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get categoryAll;

  /// No description provided for @categoryLeisure.
  ///
  /// In en, this message translates to:
  /// **'Leisure'**
  String get categoryLeisure;

  /// No description provided for @categoryFishing.
  ///
  /// In en, this message translates to:
  /// **'Fishing'**
  String get categoryFishing;

  /// No description provided for @categoryDiving.
  ///
  /// In en, this message translates to:
  /// **'Diving'**
  String get categoryDiving;

  /// No description provided for @categoryWaterSports.
  ///
  /// In en, this message translates to:
  /// **'Water sports'**
  String get categoryWaterSports;

  /// No description provided for @categorySeaTransport.
  ///
  /// In en, this message translates to:
  /// **'Sea transport'**
  String get categorySeaTransport;

  /// No description provided for @loadingTrips.
  ///
  /// In en, this message translates to:
  /// **'Loading trips...'**
  String get loadingTrips;

  /// No description provided for @tripsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load trips'**
  String get tripsLoadFailed;

  /// No description provided for @tripsLoadFailedHint.
  ///
  /// In en, this message translates to:
  /// **'Check the connection to the server, then try again.'**
  String get tripsLoadFailedHint;

  /// No description provided for @tripLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load trip details'**
  String get tripLoadFailed;

  /// No description provided for @noTripsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No trips are available right now'**
  String get noTripsAvailable;

  /// No description provided for @noTripsAvailableHint.
  ///
  /// In en, this message translates to:
  /// **'Trips will appear here once they are approved.'**
  String get noTripsAvailableHint;

  /// No description provided for @showcaseBadge.
  ///
  /// In en, this message translates to:
  /// **'Showcase'**
  String get showcaseBadge;

  /// No description provided for @showcaseNotice.
  ///
  /// In en, this message translates to:
  /// **'These trips are showcase content for demonstration. They are not real offers and cannot be booked.'**
  String get showcaseNotice;

  /// No description provided for @showcaseTripNotice.
  ///
  /// In en, this message translates to:
  /// **'This is a showcase trip for demonstration only and cannot be booked.'**
  String get showcaseTripNotice;

  /// No description provided for @tripsFound.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No trips} =1{1 trip} other{{count} trips}}'**
  String tripsFound(int count);

  /// No description provided for @noTripsFound.
  ///
  /// In en, this message translates to:
  /// **'No trips match your search.'**
  String get noTripsFound;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @priceSar.
  ///
  /// In en, this message translates to:
  /// **'SAR {price}'**
  String priceSar(String price);

  /// No description provided for @passengers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 passenger} other{{count} passengers}}'**
  String passengers(int count);

  /// No description provided for @hours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String hours(int count);

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String minutes(int count);

  /// No description provided for @hoursAndMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} {minutes}'**
  String hoursAndMinutes(String hours, String minutes);

  /// No description provided for @timeAm.
  ///
  /// In en, this message translates to:
  /// **'AM'**
  String get timeAm;

  /// No description provided for @timePm.
  ///
  /// In en, this message translates to:
  /// **'PM'**
  String get timePm;

  /// No description provided for @timeRange.
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}'**
  String timeRange(String start, String end);

  /// No description provided for @priceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get priceLabel;

  /// No description provided for @capacityLabel.
  ///
  /// In en, this message translates to:
  /// **'Capacity'**
  String get capacityLabel;

  /// No description provided for @startTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Departs'**
  String get startTimeLabel;

  /// No description provided for @endTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Returns'**
  String get endTimeLabel;

  /// No description provided for @durationLabel.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get durationLabel;

  /// No description provided for @operatorLabel.
  ///
  /// In en, this message translates to:
  /// **'Operator'**
  String get operatorLabel;

  /// No description provided for @scheduleNote.
  ///
  /// In en, this message translates to:
  /// **'Typical schedule in Saudi Arabia time (UTC+3). Not live availability.'**
  String get scheduleNote;

  /// No description provided for @aboutTrip.
  ///
  /// In en, this message translates to:
  /// **'About this trip'**
  String get aboutTrip;

  /// No description provided for @weatherTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart weather assistant'**
  String get weatherTitle;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;

  /// No description provided for @weatherPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Marine weather recommendations will appear here before each trip. No live weather data is shown in this version.'**
  String get weatherPlaceholder;

  /// No description provided for @bookingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not available for booking'**
  String get bookingUnavailable;

  /// No description provided for @locationTitle.
  ///
  /// In en, this message translates to:
  /// **'Marina location'**
  String get locationTitle;

  /// No description provided for @openInGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Google Maps'**
  String get openInGoogleMaps;

  /// No description provided for @locationLinkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Location link not available.'**
  String get locationLinkUnavailable;

  /// No description provided for @mapOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open Google Maps.'**
  String get mapOpenFailed;

  /// No description provided for @serverChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking server connection...'**
  String get serverChecking;

  /// No description provided for @serverConnected.
  ///
  /// In en, this message translates to:
  /// **'Server connected'**
  String get serverConnected;

  /// No description provided for @serverUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Server unavailable'**
  String get serverUnavailable;

  /// No description provided for @serverUnavailableHint.
  ///
  /// In en, this message translates to:
  /// **'Make sure the backend is running, then try again.'**
  String get serverUnavailableHint;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @switchLanguage.
  ///
  /// In en, this message translates to:
  /// **'عربي'**
  String get switchLanguage;

  /// No description provided for @switchLanguageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Switch to Arabic'**
  String get switchLanguageTooltip;

  /// No description provided for @imageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Image unavailable'**
  String get imageUnavailable;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to MarineGo'**
  String get signInTitle;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @createAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your MarineGo account'**
  String get createAccountTitle;

  /// No description provided for @noAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'New to MarineGo? Create an account'**
  String get noAccountPrompt;

  /// No description provided for @haveAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get haveAccountPrompt;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPasswordLabel;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @passwordPolicyHint.
  ///
  /// In en, this message translates to:
  /// **'At least {min} characters, including a letter and a number.'**
  String passwordPolicyHint(int min);

  /// No description provided for @fullNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullNameLabel;

  /// No description provided for @businessNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get businessNameLabel;

  /// No description provided for @accountTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Account type'**
  String get accountTypeLabel;

  /// No description provided for @roleCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get roleCustomer;

  /// No description provided for @roleBoatOwner.
  ///
  /// In en, this message translates to:
  /// **'Boat owner'**
  String get roleBoatOwner;

  /// No description provided for @roleAdministrator.
  ///
  /// In en, this message translates to:
  /// **'Administrator'**
  String get roleAdministrator;

  /// No description provided for @profileSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Complete your profile'**
  String get profileSetupTitle;

  /// No description provided for @profileSetupHint.
  ///
  /// In en, this message translates to:
  /// **'Choose how you will use MarineGo. Administrator accounts are assigned by the MarineGo team only.'**
  String get profileSetupHint;

  /// No description provided for @boatOwnerSetupHint.
  ///
  /// In en, this message translates to:
  /// **'A boat owner account can offer trips only after an administrator approves the listing documents.'**
  String get boatOwnerSetupHint;

  /// No description provided for @saveProfile.
  ///
  /// In en, this message translates to:
  /// **'Save profile'**
  String get saveProfile;

  /// No description provided for @profileSaveFailedNotice.
  ///
  /// In en, this message translates to:
  /// **'Your account was created, but your details could not be saved yet. Check them and try again.'**
  String get profileSaveFailedNotice;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @useAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'Use another account'**
  String get useAnotherAccount;

  /// No description provided for @refreshVerificationStatus.
  ///
  /// In en, this message translates to:
  /// **'I\'ve verified my email – refresh status'**
  String get refreshVerificationStatus;

  /// No description provided for @resendVerificationEmail.
  ///
  /// In en, this message translates to:
  /// **'Resend verification email'**
  String get resendVerificationEmail;

  /// No description provided for @verificationEmailSent.
  ///
  /// In en, this message translates to:
  /// **'A verification email was sent to {email}. Check your inbox and spam folder. You can request another one in a minute.'**
  String verificationEmailSent(String email);

  /// No description provided for @emailStillNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Still not verified. Open the link in the email we sent you, then refresh the status again.'**
  String get emailStillNotVerified;

  /// No description provided for @loadingAccount.
  ///
  /// In en, this message translates to:
  /// **'Loading your account...'**
  String get loadingAccount;

  /// No description provided for @profileLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load your profile'**
  String get profileLoadFailed;

  /// No description provided for @authNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Sign-in is not available in this version'**
  String get authNotConfigured;

  /// No description provided for @authNotConfiguredHint.
  ///
  /// In en, this message translates to:
  /// **'Sign-in has not been set up for this build. You can still browse trips.'**
  String get authNotConfiguredHint;

  /// No description provided for @sessionExpiredNotice.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get sessionExpiredNotice;

  /// No description provided for @emailVerified.
  ///
  /// In en, this message translates to:
  /// **'Email verified'**
  String get emailVerified;

  /// No description provided for @emailNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Email not verified yet. Check your inbox for the verification link.'**
  String get emailNotVerified;

  /// No description provided for @ownerAreaTitle.
  ///
  /// In en, this message translates to:
  /// **'Boat owner area'**
  String get ownerAreaTitle;

  /// No description provided for @operatorVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified operator: an administrator has approved at least one of your listings.'**
  String get operatorVerified;

  /// No description provided for @operatorNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Not verified yet: your trips appear to customers only after an administrator approves their documents.'**
  String get operatorNotVerified;

  /// No description provided for @listingsApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get listingsApproved;

  /// No description provided for @listingsPendingReview.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get listingsPendingReview;

  /// No description provided for @listingsDraft.
  ///
  /// In en, this message translates to:
  /// **'Drafts'**
  String get listingsDraft;

  /// No description provided for @listingsRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get listingsRejected;

  /// No description provided for @listingsArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get listingsArchived;

  /// No description provided for @listingsTotal.
  ///
  /// In en, this message translates to:
  /// **'All listings'**
  String get listingsTotal;

  /// No description provided for @openOwnerDashboard.
  ///
  /// In en, this message translates to:
  /// **'Manage my listings'**
  String get openOwnerDashboard;

  /// No description provided for @adminAreaTitle.
  ///
  /// In en, this message translates to:
  /// **'Administration'**
  String get adminAreaTitle;

  /// No description provided for @adminCustomers.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get adminCustomers;

  /// No description provided for @adminBoatOwners.
  ///
  /// In en, this message translates to:
  /// **'Boat owners'**
  String get adminBoatOwners;

  /// No description provided for @adminAdministrators.
  ///
  /// In en, this message translates to:
  /// **'Administrators'**
  String get adminAdministrators;

  /// No description provided for @adminListingsPending.
  ///
  /// In en, this message translates to:
  /// **'Listings awaiting review'**
  String get adminListingsPending;

  /// No description provided for @adminDocumentsPending.
  ///
  /// In en, this message translates to:
  /// **'Documents awaiting review'**
  String get adminDocumentsPending;

  /// No description provided for @customerAreaHint.
  ///
  /// In en, this message translates to:
  /// **'Your trips are listed under My bookings.'**
  String get customerAreaHint;

  /// No description provided for @sectionLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this section.'**
  String get sectionLoadFailed;

  /// No description provided for @errorRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get errorRequired;

  /// No description provided for @errorInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address, for example name@example.com'**
  String get errorInvalidEmail;

  /// No description provided for @errorNameNeedsLetters.
  ///
  /// In en, this message translates to:
  /// **'The name must contain letters'**
  String get errorNameNeedsLetters;

  /// No description provided for @errorInvalidName.
  ///
  /// In en, this message translates to:
  /// **'The name contains characters that are not allowed'**
  String get errorInvalidName;

  /// No description provided for @errorMinLength.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Enter at least 1 character} other{Enter at least {count} characters}}'**
  String errorMinLength(int count);

  /// No description provided for @errorMaxLength.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Use at most 1 character} other{Use at most {count} characters}}'**
  String errorMaxLength(int count);

  /// No description provided for @errorPasswordNeedsLetterAndNumber.
  ///
  /// In en, this message translates to:
  /// **'Include at least one letter and one number'**
  String get errorPasswordNeedsLetterAndNumber;

  /// No description provided for @errorPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get errorPasswordMismatch;

  /// No description provided for @authErrorInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'This email address is not valid.'**
  String get authErrorInvalidEmail;

  /// No description provided for @authErrorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Incorrect email or password.'**
  String get authErrorInvalidCredentials;

  /// No description provided for @authErrorEmailInUse.
  ///
  /// In en, this message translates to:
  /// **'This email cannot be used to create a new account. If it is yours, try signing in.'**
  String get authErrorEmailInUse;

  /// No description provided for @authErrorWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'This password is too weak. Choose a stronger one.'**
  String get authErrorWeakPassword;

  /// No description provided for @authErrorAccountDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled. Contact MarineGo support.'**
  String get authErrorAccountDisabled;

  /// No description provided for @authErrorTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes, then try again.'**
  String get authErrorTooManyAttempts;

  /// No description provided for @authErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet connection and try again.'**
  String get authErrorNetwork;

  /// No description provided for @authErrorProfileExists.
  ///
  /// In en, this message translates to:
  /// **'A profile already exists for this account or email.'**
  String get authErrorProfileExists;

  /// No description provided for @authErrorUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again later.'**
  String get authErrorUnavailable;

  /// No description provided for @ownerDashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Owner dashboard'**
  String get ownerDashboardTitle;

  /// No description provided for @ownerOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'This page is for boat owners'**
  String get ownerOnlyTitle;

  /// No description provided for @ownerOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in with a boat owner account to manage trip listings.'**
  String get ownerOnlyHint;

  /// No description provided for @backToTrips.
  ///
  /// In en, this message translates to:
  /// **'Back to trips'**
  String get backToTrips;

  /// No description provided for @myListings.
  ///
  /// In en, this message translates to:
  /// **'My listings'**
  String get myListings;

  /// No description provided for @newListing.
  ///
  /// In en, this message translates to:
  /// **'New listing'**
  String get newListing;

  /// No description provided for @loadingListings.
  ///
  /// In en, this message translates to:
  /// **'Loading your listings...'**
  String get loadingListings;

  /// No description provided for @listingsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load your listings'**
  String get listingsLoadFailed;

  /// No description provided for @noListingsYet.
  ///
  /// In en, this message translates to:
  /// **'You have no listings yet'**
  String get noListingsYet;

  /// No description provided for @noListingsYetHint.
  ///
  /// In en, this message translates to:
  /// **'Create your first trip listing. It stays a private draft until you submit it for review.'**
  String get noListingsYetHint;

  /// No description provided for @createFirstListing.
  ///
  /// In en, this message translates to:
  /// **'Create a listing'**
  String get createFirstListing;

  /// No description provided for @statusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusDraft;

  /// No description provided for @statusPendingReview.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get statusPendingReview;

  /// No description provided for @statusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get statusApproved;

  /// No description provided for @statusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statusRejected;

  /// No description provided for @statusArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get statusArchived;

  /// No description provided for @statusDraftHint.
  ///
  /// In en, this message translates to:
  /// **'Only you can see this draft. Submit it for review when it is ready.'**
  String get statusDraftHint;

  /// No description provided for @statusPendingReviewHint.
  ///
  /// In en, this message translates to:
  /// **'A MarineGo administrator will review this listing. Customers cannot see it yet. Withdraw it if you need to make changes.'**
  String get statusPendingReviewHint;

  /// No description provided for @statusApprovedHint.
  ///
  /// In en, this message translates to:
  /// **'Approved by a MarineGo administrator and visible to customers. Approved listings cannot be edited; archive it to remove it from the app.'**
  String get statusApprovedHint;

  /// No description provided for @statusRejectedHint.
  ///
  /// In en, this message translates to:
  /// **'An administrator did not approve this listing. Update it, then submit it again.'**
  String get statusRejectedHint;

  /// No description provided for @statusArchivedHint.
  ///
  /// In en, this message translates to:
  /// **'Archived listings are hidden from customers. Restore it as a draft to use it again; it will need a new review.'**
  String get statusArchivedHint;

  /// No description provided for @listingStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Listing status'**
  String get listingStatusTitle;

  /// No description provided for @listingIncompleteNotice.
  ///
  /// In en, this message translates to:
  /// **'This listing is missing details customers need. Edit it before submitting it for review.'**
  String get listingIncompleteNotice;

  /// No description provided for @showcaseReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Showcase listings are demonstration content and cannot be changed.'**
  String get showcaseReadOnly;

  /// No description provided for @lastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated {date}'**
  String lastUpdated(String date);

  /// No description provided for @englishVersion.
  ///
  /// In en, this message translates to:
  /// **'English version'**
  String get englishVersion;

  /// No description provided for @boatDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'About the boat'**
  String get boatDetailsTitle;

  /// No description provided for @scheduleNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get scheduleNotSet;

  /// No description provided for @bookingShared.
  ///
  /// In en, this message translates to:
  /// **'Shared seats'**
  String get bookingShared;

  /// No description provided for @bookingFullCharter.
  ///
  /// In en, this message translates to:
  /// **'Full charter'**
  String get bookingFullCharter;

  /// No description provided for @bookingSharedHint.
  ///
  /// In en, this message translates to:
  /// **'Customers book individual seats. The price is per person.'**
  String get bookingSharedHint;

  /// No description provided for @bookingFullCharterHint.
  ///
  /// In en, this message translates to:
  /// **'One customer books the whole boat. The price is for the whole trip.'**
  String get bookingFullCharterHint;

  /// No description provided for @pricePerPerson.
  ///
  /// In en, this message translates to:
  /// **'per person'**
  String get pricePerPerson;

  /// No description provided for @pricePerTrip.
  ///
  /// In en, this message translates to:
  /// **'for the whole boat'**
  String get pricePerTrip;

  /// No description provided for @priceWithUnit.
  ///
  /// In en, this message translates to:
  /// **'{price} {unit}'**
  String priceWithUnit(String price, String unit);

  /// No description provided for @createListingTitle.
  ///
  /// In en, this message translates to:
  /// **'New trip listing'**
  String get createListingTitle;

  /// No description provided for @editListingTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit listing'**
  String get editListingTitle;

  /// No description provided for @draftSaveNote.
  ///
  /// In en, this message translates to:
  /// **'Saving keeps the listing as a private draft. Customers see it only after you submit it for review and an administrator approves it.'**
  String get draftSaveNote;

  /// No description provided for @sectionBasics.
  ///
  /// In en, this message translates to:
  /// **'Trip information'**
  String get sectionBasics;

  /// No description provided for @sectionBoatPricing.
  ///
  /// In en, this message translates to:
  /// **'Boat, price and capacity'**
  String get sectionBoatPricing;

  /// No description provided for @sectionMarinaSchedule.
  ///
  /// In en, this message translates to:
  /// **'Marina and schedule'**
  String get sectionMarinaSchedule;

  /// No description provided for @sectionCoverPhoto.
  ///
  /// In en, this message translates to:
  /// **'Cover photo'**
  String get sectionCoverPhoto;

  /// No description provided for @listingTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Trip title'**
  String get listingTitleLabel;

  /// No description provided for @titleEnLabel.
  ///
  /// In en, this message translates to:
  /// **'English title (optional)'**
  String get titleEnLabel;

  /// No description provided for @tripTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Trip type'**
  String get tripTypeLabel;

  /// No description provided for @descriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get descriptionLabel;

  /// No description provided for @descriptionHelper.
  ///
  /// In en, this message translates to:
  /// **'What customers will do and what is included.'**
  String get descriptionHelper;

  /// No description provided for @descriptionEnLabel.
  ///
  /// In en, this message translates to:
  /// **'English description (optional)'**
  String get descriptionEnLabel;

  /// No description provided for @bookingTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'How the trip is sold'**
  String get bookingTypeLabel;

  /// No description provided for @priceFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Price (SAR)'**
  String get priceFieldLabel;

  /// No description provided for @capacityFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Passenger capacity'**
  String get capacityFieldLabel;

  /// No description provided for @boatDetailsLabel.
  ///
  /// In en, this message translates to:
  /// **'Boat details (optional)'**
  String get boatDetailsLabel;

  /// No description provided for @boatDetailsHelper.
  ///
  /// In en, this message translates to:
  /// **'For example the boat type and length, facilities and safety equipment on board.'**
  String get boatDetailsHelper;

  /// No description provided for @marinaLabel.
  ///
  /// In en, this message translates to:
  /// **'Departure marina'**
  String get marinaLabel;

  /// No description provided for @marinaEnLabel.
  ///
  /// In en, this message translates to:
  /// **'Marina name in English (optional)'**
  String get marinaEnLabel;

  /// No description provided for @mapsUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Google Maps link (optional)'**
  String get mapsUrlLabel;

  /// No description provided for @mapsUrlHelper.
  ///
  /// In en, this message translates to:
  /// **'Share link starting with https://maps.app.goo.gl/'**
  String get mapsUrlHelper;

  /// No description provided for @departureTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Departs'**
  String get departureTimeLabel;

  /// No description provided for @returnTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Returns'**
  String get returnTimeLabel;

  /// No description provided for @chooseTime.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get chooseTime;

  /// No description provided for @scheduleHelper.
  ///
  /// In en, this message translates to:
  /// **'Usual daily schedule in Saudi Arabia time (UTC+3), returning the same day. The trip date is chosen when booking.'**
  String get scheduleHelper;

  /// No description provided for @coverPhotoNote.
  ///
  /// In en, this message translates to:
  /// **'These are illustrative stock photos and do not show your boat. Uploading your own photos will be added later.'**
  String get coverPhotoNote;

  /// No description provided for @noCoverPhoto.
  ///
  /// In en, this message translates to:
  /// **'No photo'**
  String get noCoverPhoto;

  /// No description provided for @coverPhotoNumber.
  ///
  /// In en, this message translates to:
  /// **'Photo {number}'**
  String coverPhotoNumber(int number);

  /// No description provided for @saveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get saveDraft;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @listingSaved.
  ///
  /// In en, this message translates to:
  /// **'Listing saved as a draft.'**
  String get listingSaved;

  /// No description provided for @formHasErrors.
  ///
  /// In en, this message translates to:
  /// **'Some fields need your attention. Check the messages above.'**
  String get formHasErrors;

  /// No description provided for @actionEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get actionEdit;

  /// No description provided for @actionSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit for review'**
  String get actionSubmit;

  /// No description provided for @actionWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw from review'**
  String get actionWithdraw;

  /// No description provided for @actionArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get actionArchive;

  /// No description provided for @actionRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore as draft'**
  String get actionRestore;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete draft'**
  String get actionDelete;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirmSubmitTitle.
  ///
  /// In en, this message translates to:
  /// **'Submit for review?'**
  String get confirmSubmitTitle;

  /// No description provided for @confirmSubmitBody.
  ///
  /// In en, this message translates to:
  /// **'A MarineGo administrator will review the listing. You cannot edit it during the review unless you withdraw it.'**
  String get confirmSubmitBody;

  /// No description provided for @confirmArchiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive this listing?'**
  String get confirmArchiveTitle;

  /// No description provided for @confirmArchiveBody.
  ///
  /// In en, this message translates to:
  /// **'Customers will no longer see it. You can restore it later as a draft, which must be reviewed again.'**
  String get confirmArchiveBody;

  /// No description provided for @confirmDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this draft?'**
  String get confirmDeleteTitle;

  /// No description provided for @confirmDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The draft will be deleted permanently. This cannot be undone.'**
  String get confirmDeleteBody;

  /// No description provided for @listingSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Listing submitted for review.'**
  String get listingSubmitted;

  /// No description provided for @listingWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Listing moved back to drafts.'**
  String get listingWithdrawn;

  /// No description provided for @listingArchived.
  ///
  /// In en, this message translates to:
  /// **'Listing archived.'**
  String get listingArchived;

  /// No description provided for @listingRestored.
  ///
  /// In en, this message translates to:
  /// **'Listing restored as a draft.'**
  String get listingRestored;

  /// No description provided for @listingDeleted.
  ///
  /// In en, this message translates to:
  /// **'Draft deleted.'**
  String get listingDeleted;

  /// No description provided for @listingNotFound.
  ///
  /// In en, this message translates to:
  /// **'This listing no longer exists.'**
  String get listingNotFound;

  /// No description provided for @listingActionConflict.
  ///
  /// In en, this message translates to:
  /// **'This action is not available for the listing\'s current status. The listing has been refreshed.'**
  String get listingActionConflict;

  /// No description provided for @listingHasBookings.
  ///
  /// In en, this message translates to:
  /// **'This listing has bookings and cannot be deleted. Archive it instead.'**
  String get listingHasBookings;

  /// No description provided for @listingRejectedByServer.
  ///
  /// In en, this message translates to:
  /// **'The server did not accept some of the values. Check the form and try again.'**
  String get listingRejectedByServer;

  /// No description provided for @errorTextNeedsLetters.
  ///
  /// In en, this message translates to:
  /// **'Must contain letters'**
  String get errorTextNeedsLetters;

  /// No description provided for @errorInvalidCharacters.
  ///
  /// In en, this message translates to:
  /// **'Contains characters that are not allowed'**
  String get errorInvalidCharacters;

  /// No description provided for @errorPriceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a price greater than 0, with at most 2 decimal places'**
  String get errorPriceInvalid;

  /// No description provided for @errorPriceTooHigh.
  ///
  /// In en, this message translates to:
  /// **'The price cannot be more than {max} SAR'**
  String errorPriceTooHigh(int max);

  /// No description provided for @errorCapacityInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number of passengers, at least 1'**
  String get errorCapacityInvalid;

  /// No description provided for @errorCapacityTooHigh.
  ///
  /// In en, this message translates to:
  /// **'Capacity cannot be more than {max} passengers'**
  String errorCapacityTooHigh(int max);

  /// No description provided for @errorMapsUrl.
  ///
  /// In en, this message translates to:
  /// **'Use a Google Maps share link starting with https://maps.app.goo.gl/'**
  String get errorMapsUrl;

  /// No description provided for @errorEndBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'The return time must be later than the departure time on the same day'**
  String get errorEndBeforeStart;

  /// No description provided for @errorDurationTooShort.
  ///
  /// In en, this message translates to:
  /// **'The trip must last at least {minutes} minutes'**
  String errorDurationTooShort(int minutes);

  /// No description provided for @errorDurationTooLong.
  ///
  /// In en, this message translates to:
  /// **'The trip cannot last more than {hours} hours'**
  String errorDurationTooLong(int hours);

  /// No description provided for @listSeparator.
  ///
  /// In en, this message translates to:
  /// **', '**
  String get listSeparator;

  /// No description provided for @documentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documentsTitle;

  /// No description provided for @documentsReviewNote.
  ///
  /// In en, this message translates to:
  /// **'MarineGo administrators review these documents manually. This is not an official government verification.'**
  String get documentsReviewNote;

  /// No description provided for @documentsFormatsHint.
  ///
  /// In en, this message translates to:
  /// **'PDF, JPEG or PNG files up to {maxMb} MB. All four documents are needed before submitting for review.'**
  String documentsFormatsHint(int maxMb);

  /// No description provided for @documentsLockedNotice.
  ///
  /// In en, this message translates to:
  /// **'Documents can only be changed while the listing is a draft or rejected. Withdraw it from review, or restore it as a draft, to change them.'**
  String get documentsLockedNotice;

  /// No description provided for @documentsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the documents.'**
  String get documentsLoadFailed;

  /// No description provided for @documentOwnerId.
  ///
  /// In en, this message translates to:
  /// **'Owner ID (national ID or Iqama)'**
  String get documentOwnerId;

  /// No description provided for @documentCaptainLicense.
  ///
  /// In en, this message translates to:
  /// **'Captain licence'**
  String get documentCaptainLicense;

  /// No description provided for @documentBoatLicense.
  ///
  /// In en, this message translates to:
  /// **'Boat licence'**
  String get documentBoatLicense;

  /// No description provided for @documentBoatRegistration.
  ///
  /// In en, this message translates to:
  /// **'Boat registration'**
  String get documentBoatRegistration;

  /// No description provided for @documentStatusFormatInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid format – replace it'**
  String get documentStatusFormatInvalid;

  /// No description provided for @documentStatusPendingReview.
  ///
  /// In en, this message translates to:
  /// **'Awaiting review'**
  String get documentStatusPendingReview;

  /// No description provided for @documentStatusApproved.
  ///
  /// In en, this message translates to:
  /// **'Accepted by an administrator'**
  String get documentStatusApproved;

  /// No description provided for @documentStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Not accepted – replace it'**
  String get documentStatusRejected;

  /// No description provided for @documentNotUploaded.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded'**
  String get documentNotUploaded;

  /// No description provided for @documentUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get documentUpload;

  /// No description provided for @documentReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get documentReplace;

  /// No description provided for @documentView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get documentView;

  /// No description provided for @documentDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get documentDownload;

  /// No description provided for @documentDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get documentDelete;

  /// No description provided for @documentExpiryLabel.
  ///
  /// In en, this message translates to:
  /// **'Expiry date on the document (optional)'**
  String get documentExpiryLabel;

  /// No description provided for @documentChooseExpiry.
  ///
  /// In en, this message translates to:
  /// **'Choose date'**
  String get documentChooseExpiry;

  /// No description provided for @documentReplaceNote.
  ///
  /// In en, this message translates to:
  /// **'The new file replaces the current one and will be reviewed again.'**
  String get documentReplaceNote;

  /// No description provided for @documentExpires.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String documentExpires(String date);

  /// No description provided for @documentUploadedOn.
  ///
  /// In en, this message translates to:
  /// **'Uploaded {date}'**
  String documentUploadedOn(String date);

  /// No description provided for @documentUploaded.
  ///
  /// In en, this message translates to:
  /// **'Document uploaded.'**
  String get documentUploaded;

  /// No description provided for @documentReplaced.
  ///
  /// In en, this message translates to:
  /// **'Document replaced. It will be reviewed again.'**
  String get documentReplaced;

  /// No description provided for @documentDeleted.
  ///
  /// In en, this message translates to:
  /// **'Document deleted.'**
  String get documentDeleted;

  /// No description provided for @documentSaved.
  ///
  /// In en, this message translates to:
  /// **'Document saved.'**
  String get documentSaved;

  /// No description provided for @confirmDocumentDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this document?'**
  String get confirmDocumentDeleteTitle;

  /// No description provided for @confirmDocumentDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The uploaded file for \"{type}\" will be deleted permanently.'**
  String confirmDocumentDeleteBody(String type);

  /// No description provided for @missingDocumentsNotice.
  ///
  /// In en, this message translates to:
  /// **'Upload these documents before submitting for review: {documents}.'**
  String missingDocumentsNotice(String documents);

  /// No description provided for @documentErrorEmpty.
  ///
  /// In en, this message translates to:
  /// **'The file is empty.'**
  String get documentErrorEmpty;

  /// No description provided for @documentErrorTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file is too large. The maximum size is {maxMb} MB.'**
  String documentErrorTooLarge(int maxMb);

  /// No description provided for @documentErrorUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Only PDF, JPEG and PNG files can be uploaded.'**
  String get documentErrorUnsupported;

  /// No description provided for @documentErrorContentMismatch.
  ///
  /// In en, this message translates to:
  /// **'The file is damaged or is not really a PDF, JPEG or PNG file.'**
  String get documentErrorContentMismatch;

  /// No description provided for @documentErrorStorage.
  ///
  /// In en, this message translates to:
  /// **'The document could not be stored right now. Please try again later.'**
  String get documentErrorStorage;

  /// No description provided for @documentNotFound.
  ///
  /// In en, this message translates to:
  /// **'This document is no longer available.'**
  String get documentNotFound;

  /// No description provided for @documentPreviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This image cannot be shown here. Download it to open it.'**
  String get documentPreviewUnavailable;

  /// No description provided for @fileSizeKb.
  ///
  /// In en, this message translates to:
  /// **'{size} KB'**
  String fileSizeKb(int size);

  /// No description provided for @fileSizeMb.
  ///
  /// In en, this message translates to:
  /// **'{size} MB'**
  String fileSizeMb(String size);

  /// No description provided for @documentReviewNote.
  ///
  /// In en, this message translates to:
  /// **'Administrator note: {note}'**
  String documentReviewNote(String note);

  /// No description provided for @rejectionReasonTitle.
  ///
  /// In en, this message translates to:
  /// **'Reason given by the administrator'**
  String get rejectionReasonTitle;

  /// No description provided for @previousReviewFeedback.
  ///
  /// In en, this message translates to:
  /// **'Feedback from the review on {date}'**
  String previousReviewFeedback(String date);

  /// No description provided for @adminOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'This page is for administrators'**
  String get adminOnlyTitle;

  /// No description provided for @adminOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in with an administrator account to review listings.'**
  String get adminOnlyHint;

  /// No description provided for @adminDashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Review dashboard'**
  String get adminDashboardTitle;

  /// No description provided for @openReviewDashboard.
  ///
  /// In en, this message translates to:
  /// **'Open review dashboard'**
  String get openReviewDashboard;

  /// No description provided for @adminConsoleLabel.
  ///
  /// In en, this message translates to:
  /// **'Administration'**
  String get adminConsoleLabel;

  /// No description provided for @navBrowseTrips.
  ///
  /// In en, this message translates to:
  /// **'Browse trips'**
  String get navBrowseTrips;

  /// No description provided for @adminWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome, {name}'**
  String adminWelcome(String name);

  /// No description provided for @adminSubtitleDefault.
  ///
  /// In en, this message translates to:
  /// **'Here is what needs your attention today.'**
  String get adminSubtitleDefault;

  /// No description provided for @priorityTitle.
  ///
  /// In en, this message translates to:
  /// **'Requests that need your review'**
  String get priorityTitle;

  /// No description provided for @startReviewing.
  ///
  /// In en, this message translates to:
  /// **'Start review'**
  String get startReviewing;

  /// No description provided for @nextRequest.
  ///
  /// In en, this message translates to:
  /// **'Next: {title}'**
  String nextRequest(String title);

  /// No description provided for @heroAllClear.
  ///
  /// In en, this message translates to:
  /// **'Nothing is waiting for your review right now.'**
  String get heroAllClear;

  /// No description provided for @pendingLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the waiting requests.'**
  String get pendingLoadFailed;

  /// No description provided for @chartTitle.
  ///
  /// In en, this message translates to:
  /// **'Listings by status'**
  String get chartTitle;

  /// No description provided for @chartHint.
  ///
  /// In en, this message translates to:
  /// **'Select a status to filter the review queue. Select it again to show all.'**
  String get chartHint;

  /// No description provided for @chartTotal.
  ///
  /// In en, this message translates to:
  /// **'Total listings'**
  String get chartTotal;

  /// No description provided for @chartEmpty.
  ///
  /// In en, this message translates to:
  /// **'No listings have been submitted yet.'**
  String get chartEmpty;

  /// No description provided for @chartPercent.
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String chartPercent(int value);

  /// No description provided for @chartShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get chartShowAll;

  /// No description provided for @chartSemantics.
  ///
  /// In en, this message translates to:
  /// **'Listings by status: {pending} awaiting review, {approved} published, {rejected} rejected, out of {total}.'**
  String chartSemantics(int pending, int approved, int rejected, int total);

  /// No description provided for @metricOwnersHint.
  ///
  /// In en, this message translates to:
  /// **'Registered boat owner accounts'**
  String get metricOwnersHint;

  /// No description provided for @metricCustomersHint.
  ///
  /// In en, this message translates to:
  /// **'Registered customer accounts'**
  String get metricCustomersHint;

  /// No description provided for @filtersTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter requests'**
  String get filtersTitle;

  /// No description provided for @overviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get overviewTitle;

  /// No description provided for @overviewHint.
  ///
  /// In en, this message translates to:
  /// **'Select a number to filter the queue.'**
  String get overviewHint;

  /// No description provided for @summaryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the overview.'**
  String get summaryLoadFailed;

  /// No description provided for @reviewDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Automatic checks cover only the file format and dates. Approval is an administrative decision by MarineGo, not a government verification.'**
  String get reviewDisclaimer;

  /// No description provided for @adminCountPending.
  ///
  /// In en, this message translates to:
  /// **'Requests awaiting review'**
  String get adminCountPending;

  /// No description provided for @adminCountApproved.
  ///
  /// In en, this message translates to:
  /// **'Published listings'**
  String get adminCountApproved;

  /// No description provided for @adminCountRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected listings'**
  String get adminCountRejected;

  /// No description provided for @adminCountDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents awaiting a decision'**
  String get adminCountDocuments;

  /// No description provided for @metricDocumentsHint.
  ///
  /// In en, this message translates to:
  /// **'Uploaded by owners and not yet approved or rejected'**
  String get metricDocumentsHint;

  /// No description provided for @metricApprovedHint.
  ///
  /// In en, this message translates to:
  /// **'Approved and visible to customers'**
  String get metricApprovedHint;

  /// No description provided for @metricRejectedHint.
  ///
  /// In en, this message translates to:
  /// **'Returned to owners for changes'**
  String get metricRejectedHint;

  /// No description provided for @reviewQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Review queue'**
  String get reviewQueueTitle;

  /// No description provided for @queueResultCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No requests} =1{1 request} other{{count} requests}}'**
  String queueResultCount(int count);

  /// No description provided for @filterListingStatus.
  ///
  /// In en, this message translates to:
  /// **'Request status'**
  String get filterListingStatus;

  /// No description provided for @filterDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get filterDocuments;

  /// No description provided for @filterAwaitingReview.
  ///
  /// In en, this message translates to:
  /// **'Awaiting a decision'**
  String get filterAwaitingReview;

  /// No description provided for @filterRejectedDocuments.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get filterRejectedDocuments;

  /// No description provided for @filterIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get filterIncomplete;

  /// No description provided for @filterAllApproved.
  ///
  /// In en, this message translates to:
  /// **'All approved'**
  String get filterAllApproved;

  /// No description provided for @loadingQueue.
  ///
  /// In en, this message translates to:
  /// **'Loading requests…'**
  String get loadingQueue;

  /// No description provided for @queueLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the requests. Please try again.'**
  String get queueLoadFailed;

  /// No description provided for @queueEmpty.
  ///
  /// In en, this message translates to:
  /// **'No requests match these filters'**
  String get queueEmpty;

  /// No description provided for @queueEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Try another status or show all requests.'**
  String get queueEmptyHint;

  /// No description provided for @queueAllCaughtUp.
  ///
  /// In en, this message translates to:
  /// **'You\'re all caught up'**
  String get queueAllCaughtUp;

  /// No description provided for @queueAllCaughtUpHint.
  ///
  /// In en, this message translates to:
  /// **'New requests appear here as soon as owners submit them.'**
  String get queueAllCaughtUpHint;

  /// No description provided for @reviewRequest.
  ///
  /// In en, this message translates to:
  /// **'Review request'**
  String get reviewRequest;

  /// No description provided for @viewRequest.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get viewRequest;

  /// No description provided for @queueDocsApproved.
  ///
  /// In en, this message translates to:
  /// **'Documents approved: {approved} of {total}'**
  String queueDocsApproved(int approved, int total);

  /// No description provided for @queueDocsPending.
  ///
  /// In en, this message translates to:
  /// **'{count} awaiting'**
  String queueDocsPending(int count);

  /// No description provided for @queueDocsRejected.
  ///
  /// In en, this message translates to:
  /// **'{count} rejected'**
  String queueDocsRejected(int count);

  /// No description provided for @queueDocsMissing.
  ///
  /// In en, this message translates to:
  /// **'{count} missing'**
  String queueDocsMissing(int count);

  /// No description provided for @submittedOn.
  ///
  /// In en, this message translates to:
  /// **'Submitted {date}'**
  String submittedOn(String date);

  /// No description provided for @reviewedOn.
  ///
  /// In en, this message translates to:
  /// **'Reviewed {date}'**
  String reviewedOn(String date);

  /// No description provided for @loadingReview.
  ///
  /// In en, this message translates to:
  /// **'Loading the request…'**
  String get loadingReview;

  /// No description provided for @reviewLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this request'**
  String get reviewLoadFailed;

  /// No description provided for @operatorTitle.
  ///
  /// In en, this message translates to:
  /// **'Operator'**
  String get operatorTitle;

  /// No description provided for @ownerNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get ownerNameLabel;

  /// No description provided for @contactNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Contact number'**
  String get contactNumberLabel;

  /// No description provided for @tripDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip details'**
  String get tripDetailsTitle;

  /// No description provided for @requiredDocumentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Required documents'**
  String get requiredDocumentsTitle;

  /// No description provided for @requiredDocumentsHint.
  ///
  /// In en, this message translates to:
  /// **'Open each document and check it, then approve it or reject it with a reason.'**
  String get requiredDocumentsHint;

  /// No description provided for @adminDocPending.
  ///
  /// In en, this message translates to:
  /// **'Awaiting review'**
  String get adminDocPending;

  /// No description provided for @adminDocApproved.
  ///
  /// In en, this message translates to:
  /// **'Administratively approved'**
  String get adminDocApproved;

  /// No description provided for @adminDocRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected — waiting for the owner'**
  String get adminDocRejected;

  /// No description provided for @adminDocFormatInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid file — waiting for the owner'**
  String get adminDocFormatInvalid;

  /// No description provided for @formatChecksPassed.
  ///
  /// In en, this message translates to:
  /// **'Automatic file checks passed'**
  String get formatChecksPassed;

  /// No description provided for @formatChecksWarning.
  ///
  /// In en, this message translates to:
  /// **'File checks passed with notes'**
  String get formatChecksWarning;

  /// No description provided for @formatChecksFailed.
  ///
  /// In en, this message translates to:
  /// **'Automatic file checks failed'**
  String get formatChecksFailed;

  /// No description provided for @checkFileStored.
  ///
  /// In en, this message translates to:
  /// **'File stored'**
  String get checkFileStored;

  /// No description provided for @checkFileMissing.
  ///
  /// In en, this message translates to:
  /// **'File missing — the owner must upload it again'**
  String get checkFileMissing;

  /// No description provided for @checkTypeMatches.
  ///
  /// In en, this message translates to:
  /// **'Content matches the file type'**
  String get checkTypeMatches;

  /// No description provided for @checkTypeMismatch.
  ///
  /// In en, this message translates to:
  /// **'Content does not match the file type — the file may be damaged'**
  String get checkTypeMismatch;

  /// No description provided for @checkSizeOk.
  ///
  /// In en, this message translates to:
  /// **'Size within the limit'**
  String get checkSizeOk;

  /// No description provided for @checkSizeMismatch.
  ///
  /// In en, this message translates to:
  /// **'Size does not match the upload'**
  String get checkSizeMismatch;

  /// No description provided for @expiryNotProvided.
  ///
  /// In en, this message translates to:
  /// **'No expiry date entered — check the document itself'**
  String get expiryNotProvided;

  /// No description provided for @expiryRequired.
  ///
  /// In en, this message translates to:
  /// **'An expiry date is required for this document'**
  String get expiryRequired;

  /// No description provided for @expiryValid.
  ///
  /// In en, this message translates to:
  /// **'Valid until {date}'**
  String expiryValid(String date);

  /// No description provided for @expiryExpiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Expires soon: {date}'**
  String expiryExpiringSoon(String date);

  /// No description provided for @expiryExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired on {date}'**
  String expiryExpired(String date);

  /// No description provided for @reviewedByOn.
  ///
  /// In en, this message translates to:
  /// **'Reviewed by {name} on {date}'**
  String reviewedByOn(String name, String date);

  /// No description provided for @actionApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get actionApprove;

  /// No description provided for @actionReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get actionReject;

  /// No description provided for @confirmDocumentApproveTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve this document?'**
  String get confirmDocumentApproveTitle;

  /// No description provided for @confirmDocumentApproveBody.
  ///
  /// In en, this message translates to:
  /// **'{document} will be marked as administratively approved. This is not a government verification.'**
  String confirmDocumentApproveBody(String document);

  /// No description provided for @optionalNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note for the owner (optional)'**
  String get optionalNoteLabel;

  /// No description provided for @rejectDocumentTitle.
  ///
  /// In en, this message translates to:
  /// **'Reject {document}'**
  String rejectDocumentTitle(String document);

  /// No description provided for @rejectionNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'What needs to be corrected?'**
  String get rejectionNoteLabel;

  /// No description provided for @rejectionDialogHint.
  ///
  /// In en, this message translates to:
  /// **'The owner will see this note so they can fix the issue.'**
  String get rejectionDialogHint;

  /// No description provided for @rejectionNoteRequired.
  ///
  /// In en, this message translates to:
  /// **'Please explain the reason in at least 5 characters.'**
  String get rejectionNoteRequired;

  /// No description provided for @documentApprovedMessage.
  ///
  /// In en, this message translates to:
  /// **'Document approved.'**
  String get documentApprovedMessage;

  /// No description provided for @documentRejectedMessage.
  ///
  /// In en, this message translates to:
  /// **'Document rejected. The owner will see your note.'**
  String get documentRejectedMessage;

  /// No description provided for @decisionTitle.
  ///
  /// In en, this message translates to:
  /// **'Final decision'**
  String get decisionTitle;

  /// No description provided for @decisionReady.
  ///
  /// In en, this message translates to:
  /// **'All documents are approved. You can approve and publish this listing.'**
  String get decisionReady;

  /// No description provided for @decisionBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Before you can approve'**
  String get decisionBlockedTitle;

  /// No description provided for @approveListing.
  ///
  /// In en, this message translates to:
  /// **'Approve and publish'**
  String get approveListing;

  /// No description provided for @rejectListing.
  ///
  /// In en, this message translates to:
  /// **'Reject request'**
  String get rejectListing;

  /// No description provided for @confirmApproveListingTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve and publish this listing?'**
  String get confirmApproveListingTitle;

  /// No description provided for @confirmApproveListingBody.
  ///
  /// In en, this message translates to:
  /// **'Customers will see it in the app. All required documents are administratively approved.'**
  String get confirmApproveListingBody;

  /// No description provided for @rejectListingTitle.
  ///
  /// In en, this message translates to:
  /// **'Reject this request'**
  String get rejectListingTitle;

  /// No description provided for @rejectionReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason shown to the owner'**
  String get rejectionReasonLabel;

  /// No description provided for @listingApprovedMessage.
  ///
  /// In en, this message translates to:
  /// **'Request approved. The trip is now published.'**
  String get listingApprovedMessage;

  /// No description provided for @listingRejectedMessage.
  ///
  /// In en, this message translates to:
  /// **'Request rejected. The owner can update it and submit it again.'**
  String get listingRejectedMessage;

  /// No description provided for @blockerNotPending.
  ///
  /// In en, this message translates to:
  /// **'Only requests waiting for review can be decided.'**
  String get blockerNotPending;

  /// No description provided for @blockerDocumentsMissing.
  ///
  /// In en, this message translates to:
  /// **'Some required documents have not been uploaded.'**
  String get blockerDocumentsMissing;

  /// No description provided for @blockerDocumentsNotApproved.
  ///
  /// In en, this message translates to:
  /// **'Approve every document first.'**
  String get blockerDocumentsNotApproved;

  /// No description provided for @blockerDocumentsFailedChecks.
  ///
  /// In en, this message translates to:
  /// **'Some documents failed the file or date checks.'**
  String get blockerDocumentsFailedChecks;

  /// No description provided for @lastReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Latest decision'**
  String get lastReviewTitle;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Review history'**
  String get historyTitle;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No decisions have been made yet.'**
  String get historyEmpty;

  /// No description provided for @historyWholeListing.
  ///
  /// In en, this message translates to:
  /// **'Whole listing'**
  String get historyWholeListing;

  /// No description provided for @historyUpload.
  ///
  /// In en, this message translates to:
  /// **'{document} (upload of {date})'**
  String historyUpload(String document, String date);

  /// No description provided for @decisionApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get decisionApproved;

  /// No description provided for @decisionRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get decisionRejected;

  /// No description provided for @reviewChanged.
  ///
  /// In en, this message translates to:
  /// **'This item changed since you opened it. It has been reloaded; please review it again.'**
  String get reviewChanged;

  /// No description provided for @reviewNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'This request is no longer waiting for review.'**
  String get reviewNotAvailable;

  /// No description provided for @reviewFileMissing.
  ///
  /// In en, this message translates to:
  /// **'The document file is missing. Reject the document so the owner uploads it again.'**
  String get reviewFileMissing;

  /// No description provided for @reviewFileDamaged.
  ///
  /// In en, this message translates to:
  /// **'The stored file is damaged and cannot be opened.'**
  String get reviewFileDamaged;

  /// No description provided for @filtersButton.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filtersButton;

  /// No description provided for @filterSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter trips'**
  String get filterSheetTitle;

  /// No description provided for @filterMarina.
  ///
  /// In en, this message translates to:
  /// **'Marina'**
  String get filterMarina;

  /// No description provided for @filterAnyMarina.
  ///
  /// In en, this message translates to:
  /// **'Any marina'**
  String get filterAnyMarina;

  /// No description provided for @filterBookingType.
  ///
  /// In en, this message translates to:
  /// **'Booking type'**
  String get filterBookingType;

  /// No description provided for @filterPrice.
  ///
  /// In en, this message translates to:
  /// **'Price (SAR)'**
  String get filterPrice;

  /// No description provided for @filterPriceNote.
  ///
  /// In en, this message translates to:
  /// **'Shared trips are priced per person; full charters are priced for the whole boat.'**
  String get filterPriceNote;

  /// No description provided for @filterMinCapacity.
  ///
  /// In en, this message translates to:
  /// **'Minimum passengers'**
  String get filterMinCapacity;

  /// No description provided for @filterAnyCapacity.
  ///
  /// In en, this message translates to:
  /// **'Any size'**
  String get filterAnyCapacity;

  /// No description provided for @filterApply.
  ///
  /// In en, this message translates to:
  /// **'Show results'**
  String get filterApply;

  /// No description provided for @filterReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get filterReset;

  /// No description provided for @clearAllFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAllFilters;

  /// No description provided for @removeFilter.
  ///
  /// In en, this message translates to:
  /// **'Remove filter'**
  String get removeFilter;

  /// No description provided for @chipPriceRange.
  ///
  /// In en, this message translates to:
  /// **'{min}–{max} SAR'**
  String chipPriceRange(String min, String max);

  /// No description provided for @chipMinCapacity.
  ///
  /// In en, this message translates to:
  /// **'{count}+ passengers'**
  String chipMinCapacity(int count);

  /// No description provided for @chipSearch.
  ///
  /// In en, this message translates to:
  /// **'“{query}”'**
  String chipSearch(String query);

  /// No description provided for @filterOptionsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the filters. Please try again.'**
  String get filterOptionsFailed;

  /// No description provided for @myBookings.
  ///
  /// In en, this message translates to:
  /// **'My bookings'**
  String get myBookings;

  /// No description provided for @bookTitle.
  ///
  /// In en, this message translates to:
  /// **'Book this trip'**
  String get bookTitle;

  /// No description provided for @departureDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Departure date'**
  String get departureDateLabel;

  /// No description provided for @changeDate.
  ///
  /// In en, this message translates to:
  /// **'Change date'**
  String get changeDate;

  /// No description provided for @seatsLabel.
  ///
  /// In en, this message translates to:
  /// **'Seats'**
  String get seatsLabel;

  /// No description provided for @partySizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Party size'**
  String get partySizeLabel;

  /// No description provided for @seatsHint.
  ///
  /// In en, this message translates to:
  /// **'The price is per person.'**
  String get seatsHint;

  /// No description provided for @partySizeHint.
  ///
  /// In en, this message translates to:
  /// **'One price for the whole boat, for up to {capacity} passengers.'**
  String partySizeHint(int capacity);

  /// No description provided for @fewerSeats.
  ///
  /// In en, this message translates to:
  /// **'Fewer'**
  String get fewerSeats;

  /// No description provided for @moreSeats.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreSeats;

  /// No description provided for @seatsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No seats left} =1{1 seat left} other{{count} seats left}}'**
  String seatsLeft(int count);

  /// No description provided for @boatAvailable.
  ///
  /// In en, this message translates to:
  /// **'The whole boat is available on this date.'**
  String get boatAvailable;

  /// No description provided for @departureSoldOut.
  ///
  /// In en, this message translates to:
  /// **'Sold out on this date.'**
  String get departureSoldOut;

  /// No description provided for @departureNotEnoughSeats.
  ///
  /// In en, this message translates to:
  /// **'Not enough seats are left for this many passengers.'**
  String get departureNotEnoughSeats;

  /// No description provided for @departureChartered.
  ///
  /// In en, this message translates to:
  /// **'The whole boat is booked on this date.'**
  String get departureChartered;

  /// No description provided for @departureHasPassengers.
  ///
  /// In en, this message translates to:
  /// **'Seats are already booked on this date, so the boat cannot be chartered.'**
  String get departureHasPassengers;

  /// No description provided for @tryAnotherDate.
  ///
  /// In en, this message translates to:
  /// **'Try another date.'**
  String get tryAnotherDate;

  /// No description provided for @priceTimesSeats.
  ///
  /// In en, this message translates to:
  /// **'{price} × {count}'**
  String priceTimesSeats(String price, int count);

  /// No description provided for @priceWholeBoat.
  ///
  /// In en, this message translates to:
  /// **'Whole boat'**
  String get priceWholeBoat;

  /// No description provided for @totalLabel.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get totalLabel;

  /// No description provided for @continueBooking.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueBooking;

  /// No description provided for @signInToBook.
  ///
  /// In en, this message translates to:
  /// **'Sign in to book'**
  String get signInToBook;

  /// No description provided for @signInToBookHint.
  ///
  /// In en, this message translates to:
  /// **'You will come back to this trip after signing in.'**
  String get signInToBookHint;

  /// No description provided for @customersOnlyBooking.
  ///
  /// In en, this message translates to:
  /// **'Booking is available to customer accounts.'**
  String get customersOnlyBooking;

  /// No description provided for @tripNotBookable.
  ///
  /// In en, this message translates to:
  /// **'This trip is not open for booking.'**
  String get tripNotBookable;

  /// No description provided for @availabilityLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check availability.'**
  String get availabilityLoadFailed;

  /// No description provided for @saudiTimeNote.
  ///
  /// In en, this message translates to:
  /// **'All times are Saudi Arabia time.'**
  String get saudiTimeNote;

  /// No description provided for @availabilityRecheckNote.
  ///
  /// In en, this message translates to:
  /// **'Seats are checked again when you confirm.'**
  String get availabilityRecheckNote;

  /// No description provided for @confirmBookingTitle.
  ///
  /// In en, this message translates to:
  /// **'Review your booking'**
  String get confirmBookingTitle;

  /// No description provided for @confirmBookingButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm booking'**
  String get confirmBookingButton;

  /// No description provided for @bookingSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Booking…'**
  String get bookingSubmitting;

  /// No description provided for @bookingNoPaymentNote.
  ///
  /// In en, this message translates to:
  /// **'No payment is taken now. Your seats are held as a pending booking; passenger details and payment will be requested in a later step.'**
  String get bookingNoPaymentNote;

  /// No description provided for @bookingFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the booking.'**
  String get bookingFailed;

  /// No description provided for @bookingNetworkError.
  ///
  /// In en, this message translates to:
  /// **'We could not reach MarineGo. Try again: if the booking was already saved, you will not be booked twice.'**
  String get bookingNetworkError;

  /// No description provided for @departureNoLongerAvailable.
  ///
  /// In en, this message translates to:
  /// **'This departure is no longer available'**
  String get departureNoLongerAvailable;

  /// No description provided for @chooseAnotherDate.
  ///
  /// In en, this message translates to:
  /// **'Choose another date'**
  String get chooseAnotherDate;

  /// No description provided for @bookingCreatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking received'**
  String get bookingCreatedTitle;

  /// No description provided for @bookingCreatedBody.
  ///
  /// In en, this message translates to:
  /// **'Your seats are reserved. No payment has been taken.'**
  String get bookingCreatedBody;

  /// No description provided for @bookingDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking details'**
  String get bookingDetailsTitle;

  /// No description provided for @bookingNumber.
  ///
  /// In en, this message translates to:
  /// **'Booking #{id}'**
  String bookingNumber(int id);

  /// No description provided for @bookingStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get bookingStatusPending;

  /// No description provided for @bookingStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get bookingStatusConfirmed;

  /// No description provided for @bookingStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get bookingStatusCancelled;

  /// No description provided for @bookingStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get bookingStatusCompleted;

  /// No description provided for @bookingStatusPendingHint.
  ///
  /// In en, this message translates to:
  /// **'Your seats are reserved. Passenger details and payment will be requested later; nothing has been charged.'**
  String get bookingStatusPendingHint;

  /// No description provided for @bookingStatusConfirmedHint.
  ///
  /// In en, this message translates to:
  /// **'Your booking is confirmed.'**
  String get bookingStatusConfirmedHint;

  /// No description provided for @bookingStatusCancelledHint.
  ///
  /// In en, this message translates to:
  /// **'This booking was cancelled and its seats were released.'**
  String get bookingStatusCancelledHint;

  /// No description provided for @bookingStatusCompletedHint.
  ///
  /// In en, this message translates to:
  /// **'This trip has taken place.'**
  String get bookingStatusCompletedHint;

  /// No description provided for @cancelBooking.
  ///
  /// In en, this message translates to:
  /// **'Cancel booking'**
  String get cancelBooking;

  /// No description provided for @confirmCancelTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this booking?'**
  String get confirmCancelTitle;

  /// No description provided for @confirmCancelBody.
  ///
  /// In en, this message translates to:
  /// **'Your seats will be released for other customers. This cannot be undone.'**
  String get confirmCancelBody;

  /// No description provided for @keepBooking.
  ///
  /// In en, this message translates to:
  /// **'Keep booking'**
  String get keepBooking;

  /// No description provided for @bookingCancelledMessage.
  ///
  /// In en, this message translates to:
  /// **'Booking cancelled.'**
  String get bookingCancelledMessage;

  /// No description provided for @cancelFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel the booking.'**
  String get cancelFailed;

  /// No description provided for @cannotCancelAnymore.
  ///
  /// In en, this message translates to:
  /// **'This booking can no longer be cancelled.'**
  String get cannotCancelAnymore;

  /// No description provided for @loadingBookings.
  ///
  /// In en, this message translates to:
  /// **'Loading your bookings…'**
  String get loadingBookings;

  /// No description provided for @bookingsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load your bookings.'**
  String get bookingsLoadFailed;

  /// No description provided for @bookingLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this booking.'**
  String get bookingLoadFailed;

  /// No description provided for @myBookingsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bookings yet'**
  String get myBookingsEmpty;

  /// No description provided for @myBookingsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Browse trips and book your first sea trip.'**
  String get myBookingsEmptyHint;

  /// No description provided for @browseTrips.
  ///
  /// In en, this message translates to:
  /// **'Browse trips'**
  String get browseTrips;

  /// No description provided for @upcomingBookings.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get upcomingBookings;

  /// No description provided for @pastBookings.
  ///
  /// In en, this message translates to:
  /// **'Past and cancelled'**
  String get pastBookings;

  /// No description provided for @viewMyBookings.
  ///
  /// In en, this message translates to:
  /// **'View my bookings'**
  String get viewMyBookings;

  /// No description provided for @bookedOn.
  ///
  /// In en, this message translates to:
  /// **'Booked {date}'**
  String bookedOn(String date);

  /// No description provided for @cancelledOn.
  ///
  /// In en, this message translates to:
  /// **'Cancelled {date}'**
  String cancelledOn(String date);

  /// No description provided for @priceNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get priceNotRecorded;

  /// No description provided for @customerOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'This page is for customers'**
  String get customerOnlyTitle;

  /// No description provided for @customerOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in with a customer account to see bookings.'**
  String get customerOnlyHint;

  /// No description provided for @passengerDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Passenger details'**
  String get passengerDetailsTitle;

  /// No description provided for @addPassengerDetails.
  ///
  /// In en, this message translates to:
  /// **'Add passenger details'**
  String get addPassengerDetails;

  /// No description provided for @editPassengerDetails.
  ///
  /// In en, this message translates to:
  /// **'Edit passenger details'**
  String get editPassengerDetails;

  /// No description provided for @viewPassengerDetails.
  ///
  /// In en, this message translates to:
  /// **'View passenger details'**
  String get viewPassengerDetails;

  /// No description provided for @passengersProgress.
  ///
  /// In en, this message translates to:
  /// **'Details added: {submitted} of {total}'**
  String passengersProgress(int submitted, int total);

  /// No description provided for @passengersRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{All passenger details are added} =1{1 passenger\'s details left} other{{count} passengers\' details left}}'**
  String passengersRemaining(int count);

  /// No description provided for @passengersNeededHint.
  ///
  /// In en, this message translates to:
  /// **'Add the details of everyone travelling before the trip. You can save some now and finish later.'**
  String get passengersNeededHint;

  /// No description provided for @yourDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your details'**
  String get yourDetailsTitle;

  /// No description provided for @sharedPassengersIntro.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Enter the details of the person travelling on this seat.} other{Enter the details of each person travelling on the {count} seats you booked.}}'**
  String sharedPassengersIntro(int count);

  /// No description provided for @groupPassengersTitle.
  ///
  /// In en, this message translates to:
  /// **'Your group'**
  String get groupPassengersTitle;

  /// No description provided for @charterPassengersIntro.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Add the person travelling on this private trip.} other{Add everyone in your group, up to {count} people.}}'**
  String charterPassengersIntro(int count);

  /// No description provided for @passengerNumber.
  ///
  /// In en, this message translates to:
  /// **'Passenger {number}'**
  String passengerNumber(int number);

  /// No description provided for @passengerNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get passengerNameLabel;

  /// No description provided for @demoIdLabel.
  ///
  /// In en, this message translates to:
  /// **'ID number (demo)'**
  String get demoIdLabel;

  /// No description provided for @demoIdHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. DEMO482913'**
  String get demoIdHint;

  /// No description provided for @demoIdNotice.
  ///
  /// In en, this message translates to:
  /// **'This is a demo: use a made-up ID that starts with DEMO. Never enter a real ID, iqama or passport number.'**
  String get demoIdNotice;

  /// No description provided for @passengerPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Only you and the boat operator can see these details. The operator sees each name and only the last 4 characters of the ID.'**
  String get passengerPrivacyNote;

  /// No description provided for @errorDemoIdNumber.
  ///
  /// In en, this message translates to:
  /// **'Use a demo ID: DEMO followed by letters or numbers'**
  String get errorDemoIdNumber;

  /// No description provided for @errorDuplicateIdNumber.
  ///
  /// In en, this message translates to:
  /// **'Each passenger needs a different ID number'**
  String get errorDuplicateIdNumber;

  /// No description provided for @addPassenger.
  ///
  /// In en, this message translates to:
  /// **'Add passenger'**
  String get addPassenger;

  /// No description provided for @removePassenger.
  ///
  /// In en, this message translates to:
  /// **'Remove passenger {number}'**
  String removePassenger(int number);

  /// No description provided for @clearPassenger.
  ///
  /// In en, this message translates to:
  /// **'Clear passenger {number}'**
  String clearPassenger(int number);

  /// No description provided for @savePassengers.
  ///
  /// In en, this message translates to:
  /// **'Save details'**
  String get savePassengers;

  /// No description provided for @passengersSaved.
  ///
  /// In en, this message translates to:
  /// **'Passenger details saved'**
  String get passengersSaved;

  /// No description provided for @passengersSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the details. Check your connection and try again.'**
  String get passengersSaveFailed;

  /// No description provided for @passengersCheckDetails.
  ///
  /// In en, this message translates to:
  /// **'Some details need fixing. Check the highlighted fields.'**
  String get passengersCheckDetails;

  /// No description provided for @passengersOutdated.
  ///
  /// In en, this message translates to:
  /// **'These details were changed on another device, so we loaded the latest version. Review them and save again.'**
  String get passengersOutdated;

  /// No description provided for @passengersLocked.
  ///
  /// In en, this message translates to:
  /// **'Passenger details can no longer be changed for this booking.'**
  String get passengersLocked;

  /// No description provided for @passengersLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the passenger details'**
  String get passengersLoadFailed;

  /// No description provided for @loadingPassengers.
  ///
  /// In en, this message translates to:
  /// **'Loading passenger details…'**
  String get loadingPassengers;

  /// No description provided for @noPassengersAdded.
  ///
  /// In en, this message translates to:
  /// **'No passenger details were added.'**
  String get noPassengersAdded;

  /// No description provided for @unsavedChanges.
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get unsavedChanges;

  /// No description provided for @discardChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave without saving?'**
  String get discardChangesTitle;

  /// No description provided for @discardChangesBody.
  ///
  /// In en, this message translates to:
  /// **'The passenger details you entered haven\'t been saved.'**
  String get discardChangesBody;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @discardChanges.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get discardChanges;

  /// No description provided for @passengerListTitle.
  ///
  /// In en, this message translates to:
  /// **'Passenger list'**
  String get passengerListTitle;

  /// No description provided for @viewPassengerList.
  ///
  /// In en, this message translates to:
  /// **'View passenger list'**
  String get viewPassengerList;

  /// No description provided for @passengerListHint.
  ///
  /// In en, this message translates to:
  /// **'See who is travelling on your upcoming departures.'**
  String get passengerListHint;

  /// No description provided for @manifestIntro.
  ///
  /// In en, this message translates to:
  /// **'Upcoming departures and their passengers. Only you can see this list; cancelled bookings are not shown.'**
  String get manifestIntro;

  /// No description provided for @manifestEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No upcoming bookings yet'**
  String get manifestEmptyTitle;

  /// No description provided for @manifestEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Passengers will appear here once customers book this trip.'**
  String get manifestEmptyBody;

  /// No description provided for @manifestLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the passenger list'**
  String get manifestLoadFailed;

  /// No description provided for @loadingManifest.
  ///
  /// In en, this message translates to:
  /// **'Loading the passenger list…'**
  String get loadingManifest;

  /// No description provided for @manifestDepartureSummary.
  ///
  /// In en, this message translates to:
  /// **'Booked: {reserved} · Details received: {submitted}'**
  String manifestDepartureSummary(int reserved, int submitted);

  /// No description provided for @manifestMissing.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 passenger\'s details not added yet} other{{count} passengers\' details not added yet}}'**
  String manifestMissing(int count);

  /// No description provided for @idEndingWith.
  ///
  /// In en, this message translates to:
  /// **'ID ending {last4}'**
  String idEndingWith(String last4);

  /// No description provided for @detailsComplete.
  ///
  /// In en, this message translates to:
  /// **'Details complete'**
  String get detailsComplete;

  /// No description provided for @detailsIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Details incomplete'**
  String get detailsIncomplete;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
