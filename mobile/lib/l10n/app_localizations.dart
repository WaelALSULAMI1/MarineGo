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
  /// **'Booking not available yet'**
  String get bookingUnavailable;

  /// No description provided for @bookingUnavailableHint.
  ///
  /// In en, this message translates to:
  /// **'Online booking and protected payment will be added in a later release.'**
  String get bookingUnavailableHint;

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
  /// **'Business name'**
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

  /// No description provided for @ownerToolsComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Creating and managing listings will be added in a later release.'**
  String get ownerToolsComingSoon;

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

  /// No description provided for @adminToolsComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Document review tools will be added in a later release.'**
  String get adminToolsComingSoon;

  /// No description provided for @customerAreaHint.
  ///
  /// In en, this message translates to:
  /// **'Trip booking will be available in a later release.'**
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
