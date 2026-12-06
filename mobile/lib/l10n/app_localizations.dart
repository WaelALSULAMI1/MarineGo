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

  /// No description provided for @weatherExperimental.
  ///
  /// In en, this message translates to:
  /// **'Experimental AI assessment, not a guarantee of marine safety. Always follow the captain and official weather warnings.'**
  String get weatherExperimental;

  /// No description provided for @weatherForTrip.
  ///
  /// In en, this message translates to:
  /// **'Forecast for {day}, {from} – {to}'**
  String weatherForTrip(String day, String from, String to);

  /// No description provided for @weatherLoading.
  ///
  /// In en, this message translates to:
  /// **'Checking the marine forecast…'**
  String get weatherLoading;

  /// No description provided for @weatherWritingRecommendation.
  ///
  /// In en, this message translates to:
  /// **'Writing the AI recommendation…'**
  String get weatherWritingRecommendation;

  /// No description provided for @weatherLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'The weather assessment could not be loaded.'**
  String get weatherLoadFailed;

  /// No description provided for @weatherRiskLower.
  ///
  /// In en, this message translates to:
  /// **'Lower risk'**
  String get weatherRiskLower;

  /// No description provided for @weatherRiskCaution.
  ///
  /// In en, this message translates to:
  /// **'Caution'**
  String get weatherRiskCaution;

  /// No description provided for @weatherRiskHigh.
  ///
  /// In en, this message translates to:
  /// **'High risk'**
  String get weatherRiskHigh;

  /// No description provided for @weatherRiskUnknown.
  ///
  /// In en, this message translates to:
  /// **'Risk unknown'**
  String get weatherRiskUnknown;

  /// No description provided for @weatherTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get weatherTemperature;

  /// No description provided for @weatherWind.
  ///
  /// In en, this message translates to:
  /// **'Wind'**
  String get weatherWind;

  /// No description provided for @weatherWaves.
  ///
  /// In en, this message translates to:
  /// **'Waves'**
  String get weatherWaves;

  /// No description provided for @weatherGusts.
  ///
  /// In en, this message translates to:
  /// **'Gusts'**
  String get weatherGusts;

  /// No description provided for @weatherRain.
  ///
  /// In en, this message translates to:
  /// **'Rain'**
  String get weatherRain;

  /// No description provided for @weatherCelsius.
  ///
  /// In en, this message translates to:
  /// **'{value} °C'**
  String weatherCelsius(String value);

  /// No description provided for @weatherKmh.
  ///
  /// In en, this message translates to:
  /// **'{value} km/h'**
  String weatherKmh(String value);

  /// No description provided for @weatherMetres.
  ///
  /// In en, this message translates to:
  /// **'{value} m'**
  String weatherMetres(String value);

  /// No description provided for @weatherMillimetres.
  ///
  /// In en, this message translates to:
  /// **'{value} mm'**
  String weatherMillimetres(String value);

  /// No description provided for @weatherAdviceLower.
  ///
  /// In en, this message translates to:
  /// **'The AI assessment raises no particular concern for this forecast. Conditions can change, so follow the captain\'s instructions on board.'**
  String get weatherAdviceLower;

  /// No description provided for @weatherAdviceCaution.
  ///
  /// In en, this message translates to:
  /// **'The AI assessment advises caution for this forecast. Review the hourly wind and wave values, and follow the captain\'s instructions on board.'**
  String get weatherAdviceCaution;

  /// No description provided for @weatherAdviceHigh.
  ///
  /// In en, this message translates to:
  /// **'The AI assessment recommends postponing this trip or reviewing the departure with the captain.'**
  String get weatherAdviceHigh;

  /// No description provided for @weatherAdviceUnknown.
  ///
  /// In en, this message translates to:
  /// **'There is not enough information to assess the risk of this trip. Confirm the departure with the captain.'**
  String get weatherAdviceUnknown;

  /// No description provided for @weatherLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No weather forecast is available for this marina.'**
  String get weatherLocationUnavailable;

  /// No description provided for @weatherForecastUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The forecast does not reach this date yet. Forecasts cover about the next 7 days.'**
  String get weatherForecastUnavailable;

  /// No description provided for @weatherServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The weather service could not be reached. Try again later.'**
  String get weatherServiceUnavailable;

  /// No description provided for @weatherInsufficientData.
  ///
  /// In en, this message translates to:
  /// **'Wind or wave forecasts are missing for part of this trip, so the risk cannot be assessed.'**
  String get weatherInsufficientData;

  /// No description provided for @weatherAiUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The AI assessment is unavailable right now, so no risk level is shown.'**
  String get weatherAiUnavailable;

  /// No description provided for @weatherStale.
  ///
  /// In en, this message translates to:
  /// **'The weather provider could not be reached; this is an older forecast.'**
  String get weatherStale;

  /// No description provided for @weatherDetails.
  ///
  /// In en, this message translates to:
  /// **'Hourly forecast and source'**
  String get weatherDetails;

  /// No description provided for @weatherHourLabel.
  ///
  /// In en, this message translates to:
  /// **'Hour'**
  String get weatherHourLabel;

  /// No description provided for @weatherApproximate.
  ///
  /// In en, this message translates to:
  /// **'Forecast for {place}, the nearest reference point. Conditions at your marina may differ.'**
  String weatherApproximate(String place);

  /// No description provided for @weatherForecastPoint.
  ///
  /// In en, this message translates to:
  /// **'Forecast for the area of {place}.'**
  String weatherForecastPoint(String place);

  /// No description provided for @weatherRetrieved.
  ///
  /// In en, this message translates to:
  /// **'Retrieved {time}'**
  String weatherRetrieved(String time);

  /// No description provided for @weatherModel.
  ///
  /// In en, this message translates to:
  /// **'AI model: {model}'**
  String weatherModel(String model);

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
  /// **'Verified owner: MarineGo checked your national ID.'**
  String get operatorVerified;

  /// No description provided for @operatorNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Not verified yet: open My Verification and upload your national ID before publishing trips.'**
  String get operatorNotVerified;

  /// No description provided for @listingsDraft.
  ///
  /// In en, this message translates to:
  /// **'Drafts'**
  String get listingsDraft;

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

  /// No description provided for @statusArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get statusArchived;

  /// No description provided for @statusDraftHint.
  ///
  /// In en, this message translates to:
  /// **'Only you can see this draft. Publish it when it is ready.'**
  String get statusDraftHint;

  /// No description provided for @statusPublished.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get statusPublished;

  /// No description provided for @statusSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get statusSuspended;

  /// No description provided for @statusPublishedHint.
  ///
  /// In en, this message translates to:
  /// **'Customers can see and book this trip.'**
  String get statusPublishedHint;

  /// No description provided for @statusSuspendedHint.
  ///
  /// In en, this message translates to:
  /// **'MarineGo suspended this trip. Customers cannot see or book it; existing bookings are kept.'**
  String get statusSuspendedHint;

  /// No description provided for @listingsPublished.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get listingsPublished;

  /// No description provided for @listingsSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get listingsSuspended;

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
  /// **'Before publishing, complete the details and choose a verified boat and captain. Your account must be verified too.'**
  String get listingIncompleteNotice;

  /// No description provided for @listingHiddenNotice.
  ///
  /// In en, this message translates to:
  /// **'Customers cannot see or book this trip until your account, boat and captain are verified again. Existing bookings are kept.'**
  String get listingHiddenNotice;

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

  /// No description provided for @marinaHelper.
  ///
  /// In en, this message translates to:
  /// **'Choose from the marinas MarineGo supports. The marina also sets the weather area.'**
  String get marinaHelper;

  /// No description provided for @marinasLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the marinas.'**
  String get marinasLoadFailed;

  /// No description provided for @mapsUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Google Maps link'**
  String get mapsUrlLabel;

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

  /// No description provided for @actionPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get actionPublish;

  /// No description provided for @actionUnpublish.
  ///
  /// In en, this message translates to:
  /// **'Unpublish'**
  String get actionUnpublish;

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

  /// No description provided for @confirmPublishTitle.
  ///
  /// In en, this message translates to:
  /// **'Publish this trip?'**
  String get confirmPublishTitle;

  /// No description provided for @confirmPublishBody.
  ///
  /// In en, this message translates to:
  /// **'Customers can see and book it right away. It stays bookable while your account, boat and captain remain verified.'**
  String get confirmPublishBody;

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

  /// No description provided for @listingPublished.
  ///
  /// In en, this message translates to:
  /// **'Trip published.'**
  String get listingPublished;

  /// No description provided for @listingUnpublished.
  ///
  /// In en, this message translates to:
  /// **'Trip moved back to drafts.'**
  String get listingUnpublished;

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

  /// No description provided for @documentUploadedOn.
  ///
  /// In en, this message translates to:
  /// **'Uploaded {date}'**
  String documentUploadedOn(String date);

  /// No description provided for @documentSaved.
  ///
  /// In en, this message translates to:
  /// **'Document saved.'**
  String get documentSaved;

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

  /// No description provided for @moderationNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Suspended by MarineGo'**
  String get moderationNoteTitle;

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

  /// No description provided for @submittedOn.
  ///
  /// In en, this message translates to:
  /// **'Submitted {date}'**
  String submittedOn(String date);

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
  /// **'No payment is taken now. Your seats are held as a pending booking. After adding the passengers\' details you make a simulated payment (demo), which MarineGo holds until the trip is completed.'**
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
  /// **'Your seats are reserved. Add every passenger\'s details, then make the simulated payment to confirm. Nothing has been charged.'**
  String get bookingStatusPendingHint;

  /// No description provided for @bookingStatusConfirmedHint.
  ///
  /// In en, this message translates to:
  /// **'Your booking is confirmed and its simulated payment is held.'**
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
  /// **'Your seats will be released for other customers and a held simulated payment is refunded in full. This cannot be undone.'**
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
  /// **'Upcoming departures, and earlier trips waiting for completion, with their passengers. Only you can see this list; cancelled bookings are not shown.'**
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

  /// No description provided for @actionRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get actionRevoke;

  /// No description provided for @actionSuspend.
  ///
  /// In en, this message translates to:
  /// **'Suspend'**
  String get actionSuspend;

  /// No description provided for @addBoat.
  ///
  /// In en, this message translates to:
  /// **'Add boat'**
  String get addBoat;

  /// No description provided for @addCaptain.
  ///
  /// In en, this message translates to:
  /// **'Add captain'**
  String get addCaptain;

  /// No description provided for @adminSectionOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get adminSectionOverview;

  /// No description provided for @adminSectionRequests.
  ///
  /// In en, this message translates to:
  /// **'Verification requests'**
  String get adminSectionRequests;

  /// No description provided for @adminSectionOwners.
  ///
  /// In en, this message translates to:
  /// **'Boat owners'**
  String get adminSectionOwners;

  /// No description provided for @adminSectionBoats.
  ///
  /// In en, this message translates to:
  /// **'Registered boats'**
  String get adminSectionBoats;

  /// No description provided for @adminSectionTrips.
  ///
  /// In en, this message translates to:
  /// **'Trips management'**
  String get adminSectionTrips;

  /// No description provided for @alreadySuspended.
  ///
  /// In en, this message translates to:
  /// **'It is already suspended with another reason. Restore it first.'**
  String get alreadySuspended;

  /// No description provided for @amenitiesHelper.
  ///
  /// In en, this message translates to:
  /// **'Choose what is available on board. Customers see this list; it does not change the price.'**
  String get amenitiesHelper;

  /// No description provided for @amenitiesPriceNote.
  ///
  /// In en, this message translates to:
  /// **'Available on board as described by the operator. Not a list of extras included in the price.'**
  String get amenitiesPriceNote;

  /// No description provided for @amenitiesTitle.
  ///
  /// In en, this message translates to:
  /// **'On board'**
  String get amenitiesTitle;

  /// No description provided for @amenityMeals.
  ///
  /// In en, this message translates to:
  /// **'Meals'**
  String get amenityMeals;

  /// No description provided for @amenityDrinks.
  ///
  /// In en, this message translates to:
  /// **'Drinks'**
  String get amenityDrinks;

  /// No description provided for @amenitySnacks.
  ///
  /// In en, this message translates to:
  /// **'Snacks'**
  String get amenitySnacks;

  /// No description provided for @amenityFishingEquipment.
  ///
  /// In en, this message translates to:
  /// **'Fishing equipment'**
  String get amenityFishingEquipment;

  /// No description provided for @amenitySnorkelingEquipment.
  ///
  /// In en, this message translates to:
  /// **'Snorkeling equipment'**
  String get amenitySnorkelingEquipment;

  /// No description provided for @amenityShadedSeating.
  ///
  /// In en, this message translates to:
  /// **'Shaded seating'**
  String get amenityShadedSeating;

  /// No description provided for @amenityToilet.
  ///
  /// In en, this message translates to:
  /// **'Toilet'**
  String get amenityToilet;

  /// No description provided for @amenityAudioSystem.
  ///
  /// In en, this message translates to:
  /// **'Audio system'**
  String get amenityAudioSystem;

  /// No description provided for @anotherCaptain.
  ///
  /// In en, this message translates to:
  /// **'Another captain'**
  String get anotherCaptain;

  /// No description provided for @archiveFleetBody.
  ///
  /// In en, this message translates to:
  /// **'It is hidden from your lists and cannot be chosen for new trips. Its documents and history are kept.'**
  String get archiveFleetBody;

  /// No description provided for @archivedMessage.
  ///
  /// In en, this message translates to:
  /// **'Archived.'**
  String get archivedMessage;

  /// No description provided for @blockerOwnerNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Your identity is not verified yet.'**
  String get blockerOwnerNotVerified;

  /// No description provided for @blockerOwnerSuspended.
  ///
  /// In en, this message translates to:
  /// **'Your account is suspended by MarineGo.'**
  String get blockerOwnerSuspended;

  /// No description provided for @blockerBoatMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose a boat for this trip.'**
  String get blockerBoatMissing;

  /// No description provided for @blockerBoatNotVerified.
  ///
  /// In en, this message translates to:
  /// **'The chosen boat is not verified yet.'**
  String get blockerBoatNotVerified;

  /// No description provided for @blockerCapacityExceedsBoat.
  ///
  /// In en, this message translates to:
  /// **'The trip capacity is higher than the boat\'s capacity.'**
  String get blockerCapacityExceedsBoat;

  /// No description provided for @blockerCaptainMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose a captain for this trip.'**
  String get blockerCaptainMissing;

  /// No description provided for @blockerCaptainNotVerified.
  ///
  /// In en, this message translates to:
  /// **'The chosen captain\'s license is not verified yet.'**
  String get blockerCaptainNotVerified;

  /// No description provided for @blockerMarinaMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose a marina.'**
  String get blockerMarinaMissing;

  /// No description provided for @blockerDetailsIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Some trip details are missing.'**
  String get blockerDetailsIncomplete;

  /// No description provided for @blockersTitle.
  ///
  /// In en, this message translates to:
  /// **'Before this trip can be published'**
  String get blockersTitle;

  /// No description provided for @boatAddedMessage.
  ///
  /// In en, this message translates to:
  /// **'Boat added. Upload its license and registration.'**
  String get boatAddedMessage;

  /// No description provided for @boatApprovedMessage.
  ///
  /// In en, this message translates to:
  /// **'Boat details approved.'**
  String get boatApprovedMessage;

  /// No description provided for @boatRejectedMessage.
  ///
  /// In en, this message translates to:
  /// **'Boat details rejected.'**
  String get boatRejectedMessage;

  /// No description provided for @boatSavedMessage.
  ///
  /// In en, this message translates to:
  /// **'Boat saved.'**
  String get boatSavedMessage;

  /// No description provided for @boatDetailsWaiting.
  ///
  /// In en, this message translates to:
  /// **'The boat\'s name, registration number or capacity waits for your decision.'**
  String get boatDetailsWaiting;

  /// No description provided for @boatDetailsWaitingOwner.
  ///
  /// In en, this message translates to:
  /// **'The boat\'s details are waiting for MarineGo review.'**
  String get boatDetailsWaitingOwner;

  /// No description provided for @boatEditReviewHint.
  ///
  /// In en, this message translates to:
  /// **'Changing the name, registration number or capacity sends the boat back to review.'**
  String get boatEditReviewHint;

  /// No description provided for @boatLabel.
  ///
  /// In en, this message translates to:
  /// **'Boat'**
  String get boatLabel;

  /// No description provided for @boatNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Boat name'**
  String get boatNameLabel;

  /// No description provided for @boatsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No registered boats'**
  String get boatsEmpty;

  /// No description provided for @boatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Boats'**
  String get boatsTitle;

  /// No description provided for @captainAddedMessage.
  ///
  /// In en, this message translates to:
  /// **'Captain added. Upload the captain\'s license.'**
  String get captainAddedMessage;

  /// No description provided for @captainLabel.
  ///
  /// In en, this message translates to:
  /// **'Captain'**
  String get captainLabel;

  /// No description provided for @captainLicenseHint.
  ///
  /// In en, this message translates to:
  /// **'A trip can be published once the captain\'s license is verified.'**
  String get captainLicenseHint;

  /// No description provided for @captainsTitle.
  ///
  /// In en, this message translates to:
  /// **'Captains'**
  String get captainsTitle;

  /// No description provided for @chooseDate.
  ///
  /// In en, this message translates to:
  /// **'Choose date'**
  String get chooseDate;

  /// No description provided for @clearDate.
  ///
  /// In en, this message translates to:
  /// **'Clear date'**
  String get clearDate;

  /// No description provided for @confirmBoatApproveTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve boat details?'**
  String get confirmBoatApproveTitle;

  /// No description provided for @confirmRestoreBody.
  ///
  /// In en, this message translates to:
  /// **'It will be active again. Trips become visible only when all their requirements are met.'**
  String get confirmRestoreBody;

  /// No description provided for @decisionRevoked.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get decisionRevoked;

  /// No description provided for @decisionSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get decisionSuspended;

  /// No description provided for @decisionRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get decisionRestored;

  /// No description provided for @documentRenewal.
  ///
  /// In en, this message translates to:
  /// **'Renewal'**
  String get documentRenewal;

  /// No description provided for @documentRevokedMessage.
  ///
  /// In en, this message translates to:
  /// **'Approval revoked.'**
  String get documentRevokedMessage;

  /// No description provided for @documentSentForReview.
  ///
  /// In en, this message translates to:
  /// **'Uploaded. MarineGo will review it.'**
  String get documentSentForReview;

  /// No description provided for @documentStatusRevoked.
  ///
  /// In en, this message translates to:
  /// **'Approval revoked'**
  String get documentStatusRevoked;

  /// No description provided for @documentStatusSuperseded.
  ///
  /// In en, this message translates to:
  /// **'Replaced by a newer version'**
  String get documentStatusSuperseded;

  /// No description provided for @documentUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get documentUpload;

  /// No description provided for @documentWithdrawnMessage.
  ///
  /// In en, this message translates to:
  /// **'Upload withdrawn.'**
  String get documentWithdrawnMessage;

  /// No description provided for @editBoat.
  ///
  /// In en, this message translates to:
  /// **'Edit boat'**
  String get editBoat;

  /// No description provided for @errorRegistrationInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use 3 to 50 letters, digits, spaces, \'-\' or \'/\'.'**
  String get errorRegistrationInvalid;

  /// No description provided for @expiryDateOptional.
  ///
  /// In en, this message translates to:
  /// **'Expiry date on the document (optional)'**
  String get expiryDateOptional;

  /// No description provided for @fleetDuplicate.
  ///
  /// In en, this message translates to:
  /// **'You already registered this.'**
  String get fleetDuplicate;

  /// No description provided for @fleetInUse.
  ///
  /// In en, this message translates to:
  /// **'A published trip uses it. Unpublish or archive that trip first.'**
  String get fleetInUse;

  /// No description provided for @fleetLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Your boats and captains could not be loaded.'**
  String get fleetLoadFailed;

  /// No description provided for @fleetNotFound.
  ///
  /// In en, this message translates to:
  /// **'This boat or captain no longer exists. Reload the page.'**
  String get fleetNotFound;

  /// No description provided for @historyOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner account'**
  String get historyOwner;

  /// No description provided for @iAmTheCaptain.
  ///
  /// In en, this message translates to:
  /// **'I am the captain'**
  String get iAmTheCaptain;

  /// No description provided for @identityTitle.
  ///
  /// In en, this message translates to:
  /// **'National ID'**
  String get identityTitle;

  /// No description provided for @legacyDocumentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Earlier documents'**
  String get legacyDocumentsTitle;

  /// No description provided for @legacyDocumentsHint.
  ///
  /// In en, this message translates to:
  /// **'Uploaded for this trip before owner verification existed. Kept for history only.'**
  String get legacyDocumentsHint;

  /// No description provided for @listingSuspendedMessage.
  ///
  /// In en, this message translates to:
  /// **'Trip suspended. Customers can no longer see or book it.'**
  String get listingSuspendedMessage;

  /// No description provided for @listingRestoredMessage.
  ///
  /// In en, this message translates to:
  /// **'Trip restored and published again.'**
  String get listingRestoredMessage;

  /// No description provided for @loadingVerification.
  ///
  /// In en, this message translates to:
  /// **'Loading your verification…'**
  String get loadingVerification;

  /// No description provided for @metricVerifiedOwners.
  ///
  /// In en, this message translates to:
  /// **'Verified owners'**
  String get metricVerifiedOwners;

  /// No description provided for @metricSuspendedOwners.
  ///
  /// In en, this message translates to:
  /// **'Suspended owners'**
  String get metricSuspendedOwners;

  /// No description provided for @metricRegisteredBoats.
  ///
  /// In en, this message translates to:
  /// **'Registered boats'**
  String get metricRegisteredBoats;

  /// No description provided for @metricBoatsAwaiting.
  ///
  /// In en, this message translates to:
  /// **'Boats awaiting approval'**
  String get metricBoatsAwaiting;

  /// No description provided for @metricPublishedTrips.
  ///
  /// In en, this message translates to:
  /// **'Published trips'**
  String get metricPublishedTrips;

  /// No description provided for @metricSuspendedTrips.
  ///
  /// In en, this message translates to:
  /// **'Suspended trips'**
  String get metricSuspendedTrips;

  /// No description provided for @moderationNotPublished.
  ///
  /// In en, this message translates to:
  /// **'Only published trips can be suspended.'**
  String get moderationNotPublished;

  /// No description provided for @moderationPanelTitle.
  ///
  /// In en, this message translates to:
  /// **'Moderation'**
  String get moderationPanelTitle;

  /// No description provided for @moderationTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip moderation'**
  String get moderationTitle;

  /// No description provided for @noAmenities.
  ///
  /// In en, this message translates to:
  /// **'None selected'**
  String get noAmenities;

  /// No description provided for @noBoatsYet.
  ///
  /// In en, this message translates to:
  /// **'No boats yet.'**
  String get noBoatsYet;

  /// No description provided for @noCaptainsYet.
  ///
  /// In en, this message translates to:
  /// **'No captains yet.'**
  String get noCaptainsYet;

  /// No description provided for @noDocumentYet.
  ///
  /// In en, this message translates to:
  /// **'No document uploaded yet.'**
  String get noDocumentYet;

  /// No description provided for @notChosen.
  ///
  /// In en, this message translates to:
  /// **'Not chosen'**
  String get notChosen;

  /// No description provided for @openOwner.
  ///
  /// In en, this message translates to:
  /// **'Open owner'**
  String get openOwner;

  /// No description provided for @openVerification.
  ///
  /// In en, this message translates to:
  /// **'My Verification'**
  String get openVerification;

  /// No description provided for @ownerReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Boat owner'**
  String get ownerReviewTitle;

  /// No description provided for @ownerStatusUnverifiedHint.
  ///
  /// In en, this message translates to:
  /// **'Upload your national ID to start. MarineGo checks it by hand.'**
  String get ownerStatusUnverifiedHint;

  /// No description provided for @ownerStatusPendingHint.
  ///
  /// In en, this message translates to:
  /// **'Your national ID is waiting for MarineGo review.'**
  String get ownerStatusPendingHint;

  /// No description provided for @ownerStatusVerifiedHint.
  ///
  /// In en, this message translates to:
  /// **'Your identity is verified by MarineGo. This is MarineGo\'s own check, not a government certification.'**
  String get ownerStatusVerifiedHint;

  /// No description provided for @ownerStatusExpiredHint.
  ///
  /// In en, this message translates to:
  /// **'Your national ID has expired. Upload a renewed one.'**
  String get ownerStatusExpiredHint;

  /// No description provided for @ownerStatusRejectedHint.
  ///
  /// In en, this message translates to:
  /// **'Your national ID was not accepted. See the reason below and upload a new one.'**
  String get ownerStatusRejectedHint;

  /// No description provided for @ownerStatusSuspendedHint.
  ///
  /// In en, this message translates to:
  /// **'MarineGo suspended your account. Your trips cannot be booked.'**
  String get ownerStatusSuspendedHint;

  /// No description provided for @ownersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No boat owners'**
  String get ownersEmpty;

  /// No description provided for @publishBlockedNotice.
  ///
  /// In en, this message translates to:
  /// **'The trip was saved as a draft but cannot be published yet. See what is missing below.'**
  String get publishBlockedNotice;

  /// No description provided for @publishHint.
  ///
  /// In en, this message translates to:
  /// **'Publishing makes the trip visible and bookable right away. MarineGo may suspend trips that break the rules.'**
  String get publishHint;

  /// No description provided for @publishListing.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get publishListing;

  /// No description provided for @registerFleetAction.
  ///
  /// In en, this message translates to:
  /// **'Register boats and captains'**
  String get registerFleetAction;

  /// No description provided for @registrationNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Registration number'**
  String get registrationNumberLabel;

  /// No description provided for @renewDocument.
  ///
  /// In en, this message translates to:
  /// **'Upload a renewed version'**
  String get renewDocument;

  /// No description provided for @renewalWaitingHint.
  ///
  /// In en, this message translates to:
  /// **'A renewal is waiting for review. The approved version stays valid meanwhile.'**
  String get renewalWaitingHint;

  /// No description provided for @replaceWaitingDocument.
  ///
  /// In en, this message translates to:
  /// **'Replace the waiting file'**
  String get replaceWaitingDocument;

  /// No description provided for @requestOwnerIdentity.
  ///
  /// In en, this message translates to:
  /// **'National ID'**
  String get requestOwnerIdentity;

  /// No description provided for @requestCaptainLicense.
  ///
  /// In en, this message translates to:
  /// **'Captain license'**
  String get requestCaptainLicense;

  /// No description provided for @requestBoat.
  ///
  /// In en, this message translates to:
  /// **'Boat details'**
  String get requestBoat;

  /// No description provided for @requestBoatDocument.
  ///
  /// In en, this message translates to:
  /// **'Boat document'**
  String get requestBoatDocument;

  /// No description provided for @requestsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No verification requests'**
  String get requestsEmpty;

  /// No description provided for @requestsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'New uploads and boat registrations will appear here.'**
  String get requestsEmptyHint;

  /// No description provided for @restoreBlocked.
  ///
  /// In en, this message translates to:
  /// **'The trip cannot be restored until its owner, boat and captain are verified again.'**
  String get restoreBlocked;

  /// No description provided for @restoreBoat.
  ///
  /// In en, this message translates to:
  /// **'Restore boat'**
  String get restoreBoat;

  /// No description provided for @restoreListing.
  ///
  /// In en, this message translates to:
  /// **'Restore trip'**
  String get restoreListing;

  /// No description provided for @restoreListingTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore this trip?'**
  String get restoreListingTitle;

  /// No description provided for @restoreListingBody.
  ///
  /// In en, this message translates to:
  /// **'It will be published again and customers can book it.'**
  String get restoreListingBody;

  /// No description provided for @restoreOwner.
  ///
  /// In en, this message translates to:
  /// **'Restore owner'**
  String get restoreOwner;

  /// No description provided for @restoredMessage.
  ///
  /// In en, this message translates to:
  /// **'Restored.'**
  String get restoredMessage;

  /// No description provided for @reviewChecksFailed.
  ///
  /// In en, this message translates to:
  /// **'The file does not pass the file and date checks, so it cannot be approved.'**
  String get reviewChecksFailed;

  /// No description provided for @revokeDialogHint.
  ///
  /// In en, this message translates to:
  /// **'The owner sees this reason. Trips that depend on this document stop being bookable.'**
  String get revokeDialogHint;

  /// No description provided for @saveAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveAction;

  /// No description provided for @scheduleLabel.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get scheduleLabel;

  /// No description provided for @singleLanguageHelper.
  ///
  /// In en, this message translates to:
  /// **'Write in Arabic, English or both; customers see it as written.'**
  String get singleLanguageHelper;

  /// No description provided for @suspendBoat.
  ///
  /// In en, this message translates to:
  /// **'Suspend boat'**
  String get suspendBoat;

  /// No description provided for @suspendDialogHint.
  ///
  /// In en, this message translates to:
  /// **'The owner sees this reason. Nothing is deleted; you can restore later.'**
  String get suspendDialogHint;

  /// No description provided for @suspendListing.
  ///
  /// In en, this message translates to:
  /// **'Suspend trip'**
  String get suspendListing;

  /// No description provided for @suspendListingTitle.
  ///
  /// In en, this message translates to:
  /// **'Suspend this trip?'**
  String get suspendListingTitle;

  /// No description provided for @suspendListingHint.
  ///
  /// In en, this message translates to:
  /// **'Customers can no longer see or book it. Existing bookings are kept. The owner sees this reason.'**
  String get suspendListingHint;

  /// No description provided for @suspendOwner.
  ///
  /// In en, this message translates to:
  /// **'Suspend owner'**
  String get suspendOwner;

  /// No description provided for @suspendedMessage.
  ///
  /// In en, this message translates to:
  /// **'Suspended.'**
  String get suspendedMessage;

  /// No description provided for @suspensionReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason for suspension'**
  String get suspensionReasonLabel;

  /// No description provided for @tabTripDetails.
  ///
  /// In en, this message translates to:
  /// **'Trip details'**
  String get tabTripDetails;

  /// No description provided for @tabAmenities.
  ///
  /// In en, this message translates to:
  /// **'Amenities'**
  String get tabAmenities;

  /// No description provided for @tabReviewPublish.
  ///
  /// In en, this message translates to:
  /// **'Review and publish'**
  String get tabReviewPublish;

  /// No description provided for @tripsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No trips'**
  String get tripsEmpty;

  /// No description provided for @uploadReviewHint.
  ///
  /// In en, this message translates to:
  /// **'MarineGo reviews every upload by hand. An approved version stays valid until the new one is approved.'**
  String get uploadReviewHint;

  /// No description provided for @verificationCardHint.
  ///
  /// In en, this message translates to:
  /// **'Verify your identity, boats and captains to publish trips.'**
  String get verificationCardHint;

  /// No description provided for @verificationLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Your verification could not be loaded.'**
  String get verificationLoadFailed;

  /// No description provided for @verificationRequirements.
  ///
  /// In en, this message translates to:
  /// **'To publish a trip you need a verified national ID, a verified boat (license and registration) and a captain with a verified license.'**
  String get verificationRequirements;

  /// No description provided for @verificationTitle.
  ///
  /// In en, this message translates to:
  /// **'My Verification'**
  String get verificationTitle;

  /// No description provided for @verificationUnverified.
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get verificationUnverified;

  /// No description provided for @verificationPending.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get verificationPending;

  /// No description provided for @verificationVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get verificationVerified;

  /// No description provided for @verificationExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get verificationExpired;

  /// No description provided for @verificationRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get verificationRejected;

  /// No description provided for @verificationSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get verificationSuspended;

  /// No description provided for @verificationIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete'**
  String get verificationIncomplete;

  /// No description provided for @withdrawDocument.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdrawDocument;

  /// No description provided for @withdrawDocumentTitle.
  ///
  /// In en, this message translates to:
  /// **'Withdraw this upload?'**
  String get withdrawDocumentTitle;

  /// No description provided for @withdrawDocumentBody.
  ///
  /// In en, this message translates to:
  /// **'The file waiting for review is removed. An approved version stays valid.'**
  String get withdrawDocumentBody;

  /// No description provided for @amenitiesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 selected} other{{count} selected}}'**
  String amenitiesCount(int count);

  /// No description provided for @archiveBoatTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive {name}?'**
  String archiveBoatTitle(String name);

  /// No description provided for @archiveCaptainTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive {name}?'**
  String archiveCaptainTitle(String name);

  /// No description provided for @captainIsOwner.
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String captainIsOwner(String name);

  /// No description provided for @confirmBoatApproveBody.
  ///
  /// In en, this message translates to:
  /// **'Approve the name, registration number and capacity of {name}? The boat is verified once its license and registration are approved too.'**
  String confirmBoatApproveBody(String name);

  /// No description provided for @confirmRestoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore {name}?'**
  String confirmRestoreTitle(String name);

  /// No description provided for @documentExpiresOn.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String documentExpiresOn(String date);

  /// No description provided for @historyBoat.
  ///
  /// In en, this message translates to:
  /// **'Boat {name}'**
  String historyBoat(String name);

  /// No description provided for @historyListing.
  ///
  /// In en, this message translates to:
  /// **'Trip #{id}'**
  String historyListing(int id);

  /// No description provided for @ownerCounts.
  ///
  /// In en, this message translates to:
  /// **'Boats: {boats} · Captains: {captains} · Published trips: {trips}'**
  String ownerCounts(int boats, int captains, int trips);

  /// No description provided for @publishedOn.
  ///
  /// In en, this message translates to:
  /// **'Published {date}'**
  String publishedOn(String date);

  /// No description provided for @rejectBoatTitle.
  ///
  /// In en, this message translates to:
  /// **'Reject the details of {name}?'**
  String rejectBoatTitle(String name);

  /// No description provided for @revokeDocumentTitle.
  ///
  /// In en, this message translates to:
  /// **'Revoke approval of {document}?'**
  String revokeDocumentTitle(String document);

  /// No description provided for @suspendTitle.
  ///
  /// In en, this message translates to:
  /// **'Suspend {name}?'**
  String suspendTitle(String name);

  /// No description provided for @suspensionNote.
  ///
  /// In en, this message translates to:
  /// **'Suspended: {note}'**
  String suspensionNote(String note);

  /// No description provided for @verificationStatusLine.
  ///
  /// In en, this message translates to:
  /// **'Verification: {status}'**
  String verificationStatusLine(String status);

  /// No description provided for @waitingCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 waiting} other{{count} waiting}}'**
  String waitingCount(int count);

  /// No description provided for @demoSimulation.
  ///
  /// In en, this message translates to:
  /// **'DEMO · SIMULATION'**
  String get demoSimulation;

  /// No description provided for @paymentProtectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment protection'**
  String get paymentProtectionTitle;

  /// No description provided for @paymentAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount: {amount}'**
  String paymentAmountLabel(String amount);

  /// No description provided for @paymentStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Awaiting payment'**
  String get paymentStatusPending;

  /// No description provided for @paymentStatusHeld.
  ///
  /// In en, this message translates to:
  /// **'Held by MarineGo'**
  String get paymentStatusHeld;

  /// No description provided for @paymentStatusReleased.
  ///
  /// In en, this message translates to:
  /// **'Released to the owner'**
  String get paymentStatusReleased;

  /// No description provided for @paymentStatusRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get paymentStatusRefunded;

  /// No description provided for @paymentStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Nothing charged'**
  String get paymentStatusCancelled;

  /// No description provided for @paymentPendingHint.
  ///
  /// In en, this message translates to:
  /// **'Simulation: no money is charged. Once every passenger\'s details are added, pay to confirm your booking. The payment is then held by MarineGo, not passed to the boat owner.'**
  String get paymentPendingHint;

  /// No description provided for @paymentNeedsPassengers.
  ///
  /// In en, this message translates to:
  /// **'Add every passenger\'s details before paying.'**
  String get paymentNeedsPassengers;

  /// No description provided for @paymentHeldHint.
  ///
  /// In en, this message translates to:
  /// **'Your simulated payment is held by MarineGo. The boat owner does not receive it now: it is released only after the trip, once the owner and then you confirm it took place. If the trip is cancelled before departure, it is refunded to you in full.'**
  String get paymentHeldHint;

  /// No description provided for @paymentAfterTripHint.
  ///
  /// In en, this message translates to:
  /// **'After the trip ends ({time}), you can confirm it took place or report a problem.'**
  String paymentAfterTripHint(String time);

  /// No description provided for @paymentAwaitingOwnerHint.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the boat owner to confirm the trip. If it did not take place as booked, report a problem: the payment then stays held for review.'**
  String get paymentAwaitingOwnerHint;

  /// No description provided for @paymentOwnerConfirmedHint.
  ///
  /// In en, this message translates to:
  /// **'The boat owner confirmed the trip took place. Confirm too to release the payment, or report a problem if it did not happen as booked.'**
  String get paymentOwnerConfirmedHint;

  /// No description provided for @paymentDisputedHint.
  ///
  /// In en, this message translates to:
  /// **'You reported a problem with this trip. The simulated payment stays held for review: it is neither released nor refunded automatically.'**
  String get paymentDisputedHint;

  /// No description provided for @paymentReleasedHint.
  ///
  /// In en, this message translates to:
  /// **'Released to the boat owner after both of you confirmed the trip (simulation).'**
  String get paymentReleasedHint;

  /// No description provided for @paymentRefundedHint.
  ///
  /// In en, this message translates to:
  /// **'The booking was cancelled before departure, so the simulated payment was refunded to you in full.'**
  String get paymentRefundedHint;

  /// No description provided for @paymentCancelledHint.
  ///
  /// In en, this message translates to:
  /// **'The booking was cancelled before payment, so nothing was held or refunded.'**
  String get paymentCancelledHint;

  /// No description provided for @payNow.
  ///
  /// In en, this message translates to:
  /// **'Pay now (simulation)'**
  String get payNow;

  /// No description provided for @payConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Simulated payment'**
  String get payConfirmTitle;

  /// No description provided for @payConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This is a demo: no card is used and no money is charged. {amount} will be marked as held by MarineGo until the trip is completed.'**
  String payConfirmBody(String amount);

  /// No description provided for @payConfirm.
  ///
  /// In en, this message translates to:
  /// **'Hold the payment'**
  String get payConfirm;

  /// No description provided for @paymentHeldMessage.
  ///
  /// In en, this message translates to:
  /// **'Payment held (simulation). Your booking is confirmed.'**
  String get paymentHeldMessage;

  /// No description provided for @confirmTripCompleted.
  ///
  /// In en, this message translates to:
  /// **'Confirm the trip took place'**
  String get confirmTripCompleted;

  /// No description provided for @confirmTripTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm the trip took place?'**
  String get confirmTripTitle;

  /// No description provided for @confirmTripBody.
  ///
  /// In en, this message translates to:
  /// **'This releases the simulated payment to the boat owner. It cannot be undone.'**
  String get confirmTripBody;

  /// No description provided for @confirmAndRelease.
  ///
  /// In en, this message translates to:
  /// **'Confirm and release'**
  String get confirmAndRelease;

  /// No description provided for @paymentReleasedMessage.
  ///
  /// In en, this message translates to:
  /// **'Thank you. The simulated payment was released to the boat owner.'**
  String get paymentReleasedMessage;

  /// No description provided for @reportProblem.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get reportProblem;

  /// No description provided for @disputeTitle.
  ///
  /// In en, this message translates to:
  /// **'Report a problem with this trip'**
  String get disputeTitle;

  /// No description provided for @disputeHint.
  ///
  /// In en, this message translates to:
  /// **'Tell us what went wrong. The payment stays held for review; it is not released or refunded automatically.'**
  String get disputeHint;

  /// No description provided for @disputeLabel.
  ///
  /// In en, this message translates to:
  /// **'What happened?'**
  String get disputeLabel;

  /// No description provided for @disputeSubmit.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get disputeSubmit;

  /// No description provided for @disputeSentMessage.
  ///
  /// In en, this message translates to:
  /// **'Report sent. The payment stays held for review.'**
  String get disputeSentMessage;

  /// No description provided for @escrowActionFailed.
  ///
  /// In en, this message translates to:
  /// **'The action could not be completed. Please try again.'**
  String get escrowActionFailed;

  /// No description provided for @escrowStateChanged.
  ///
  /// In en, this message translates to:
  /// **'This booking changed in the meantime. Its current state is shown.'**
  String get escrowStateChanged;

  /// No description provided for @ownerEscrowNote.
  ///
  /// In en, this message translates to:
  /// **'Simulation: customers\' payments are held by MarineGo, not paid to you. After a trip ends, confirm it took place; the payment is released only when the customer confirms too. You cannot release it yourself. Cancelling a paid booking refunds the customer in full.'**
  String get ownerEscrowNote;

  /// No description provided for @ownerAwaitingCustomer.
  ///
  /// In en, this message translates to:
  /// **'You confirmed the trip. The payment stays held until the customer confirms too.'**
  String get ownerAwaitingCustomer;

  /// No description provided for @ownerDisputed.
  ///
  /// In en, this message translates to:
  /// **'The customer disputed this trip. The payment stays held for review.'**
  String get ownerDisputed;

  /// No description provided for @ownerConfirmTrip.
  ///
  /// In en, this message translates to:
  /// **'Confirm trip completed'**
  String get ownerConfirmTrip;

  /// No description provided for @ownerConfirmTripTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm this trip took place?'**
  String get ownerConfirmTripTitle;

  /// No description provided for @ownerConfirmTripBody.
  ///
  /// In en, this message translates to:
  /// **'The customer is then asked to confirm too. Only their confirmation releases the payment; you cannot release it yourself.'**
  String get ownerConfirmTripBody;

  /// No description provided for @ownerTripConfirmedMessage.
  ///
  /// In en, this message translates to:
  /// **'Trip confirmed. The payment stays held until the customer confirms.'**
  String get ownerTripConfirmedMessage;

  /// No description provided for @ownerCancelBooking.
  ///
  /// In en, this message translates to:
  /// **'Cancel booking'**
  String get ownerCancelBooking;

  /// No description provided for @ownerCancelTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this customer\'s booking?'**
  String get ownerCancelTitle;

  /// No description provided for @ownerCancelHint.
  ///
  /// In en, this message translates to:
  /// **'The customer is told your reason and their seats are released. A held payment is refunded to them in full. This cannot be undone.'**
  String get ownerCancelHint;

  /// No description provided for @ownerCancelLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason for the customer'**
  String get ownerCancelLabel;

  /// No description provided for @ownerBookingCancelledMessage.
  ///
  /// In en, this message translates to:
  /// **'Booking cancelled. The customer was notified.'**
  String get ownerBookingCancelledMessage;

  /// No description provided for @rateTrip.
  ///
  /// In en, this message translates to:
  /// **'Rate this trip'**
  String get rateTrip;

  /// No description provided for @rateTripHint.
  ///
  /// In en, this message translates to:
  /// **'How was your trip? Choose 1 to 5 stars.'**
  String get rateTripHint;

  /// No description provided for @yourRating.
  ///
  /// In en, this message translates to:
  /// **'Your rating'**
  String get yourRating;

  /// No description provided for @starsOutOfFive.
  ///
  /// In en, this message translates to:
  /// **'{count} of 5 stars'**
  String starsOutOfFive(int count);

  /// No description provided for @submitRating.
  ///
  /// In en, this message translates to:
  /// **'Submit rating'**
  String get submitRating;

  /// No description provided for @ratingThanks.
  ///
  /// In en, this message translates to:
  /// **'Thank you for rating this trip.'**
  String get ratingThanks;

  /// No description provided for @ratingFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save your rating. Please try again.'**
  String get ratingFailed;

  /// No description provided for @operatorRatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Operator rating'**
  String get operatorRatingLabel;

  /// No description provided for @operatorRating.
  ///
  /// In en, this message translates to:
  /// **'{average} · {count, plural, =1{1 rating} other{{count} ratings}}'**
  String operatorRating(String average, int count);

  /// No description provided for @operatorNoRatings.
  ///
  /// In en, this message translates to:
  /// **'No ratings yet'**
  String get operatorNoRatings;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @markAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all as read'**
  String get markAllRead;

  /// No description provided for @notificationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get notificationsEmpty;

  /// No description provided for @notificationsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load your notifications.'**
  String get notificationsLoadFailed;

  /// No description provided for @unreadLabel.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get unreadLabel;

  /// No description provided for @notificationNewBooking.
  ///
  /// In en, this message translates to:
  /// **'New booking #{id}'**
  String notificationNewBooking(int id);

  /// No description provided for @notificationBookingConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Booking #{id} is confirmed'**
  String notificationBookingConfirmed(int id);

  /// No description provided for @notificationBookingCancelled.
  ///
  /// In en, this message translates to:
  /// **'Booking #{id} was cancelled'**
  String notificationBookingCancelled(int id);

  /// No description provided for @notificationRatingRequest.
  ///
  /// In en, this message translates to:
  /// **'How was your trip? Rate booking #{id}'**
  String notificationRatingRequest(int id);

  /// No description provided for @shareTrip.
  ///
  /// In en, this message translates to:
  /// **'Share trip'**
  String get shareTrip;

  /// No description provided for @tripLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Trip link copied'**
  String get tripLinkCopied;

  /// No description provided for @sharedTripUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This trip is not available.'**
  String get sharedTripUnavailable;

  /// The reason is the boat owner's own words, shown unchanged.
  ///
  /// In en, this message translates to:
  /// **'The boat owner cancelled it. Reason: “{reason}”'**
  String notificationOwnerReason(String reason);

  /// No description provided for @notificationActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update your notifications. Please try again.'**
  String get notificationActionFailed;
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
