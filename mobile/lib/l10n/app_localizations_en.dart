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
  String get weatherExperimental =>
      'Experimental AI assessment, not a guarantee of marine safety. Always follow the captain and official weather warnings.';

  @override
  String weatherForTrip(String day, String from, String to) {
    return 'Forecast for $day, $from – $to';
  }

  @override
  String get weatherLoading => 'Checking the marine forecast…';

  @override
  String get weatherWritingRecommendation => 'Writing the AI recommendation…';

  @override
  String get weatherLoadFailed => 'The weather assessment could not be loaded.';

  @override
  String get weatherRiskLower => 'Lower risk';

  @override
  String get weatherRiskCaution => 'Caution';

  @override
  String get weatherRiskHigh => 'High risk';

  @override
  String get weatherRiskUnknown => 'Risk unknown';

  @override
  String get weatherTemperature => 'Temperature';

  @override
  String get weatherWind => 'Wind';

  @override
  String get weatherWaves => 'Waves';

  @override
  String get weatherGusts => 'Gusts';

  @override
  String get weatherRain => 'Rain';

  @override
  String weatherCelsius(String value) {
    return '$value °C';
  }

  @override
  String weatherKmh(String value) {
    return '$value km/h';
  }

  @override
  String weatherMetres(String value) {
    return '$value m';
  }

  @override
  String weatherMillimetres(String value) {
    return '$value mm';
  }

  @override
  String get weatherAdviceLower =>
      'The AI assessment raises no particular concern for this forecast. Conditions can change, so follow the captain\'s instructions on board.';

  @override
  String get weatherAdviceCaution =>
      'The AI assessment advises caution for this forecast. Review the hourly wind and wave values, and follow the captain\'s instructions on board.';

  @override
  String get weatherAdviceHigh =>
      'The AI assessment recommends postponing this trip or reviewing the departure with the captain.';

  @override
  String get weatherAdviceUnknown =>
      'There is not enough information to assess the risk of this trip. Confirm the departure with the captain.';

  @override
  String get weatherLocationUnavailable =>
      'No weather forecast is available for this marina.';

  @override
  String get weatherForecastUnavailable =>
      'The forecast does not reach this date yet. Forecasts cover about the next 7 days.';

  @override
  String get weatherServiceUnavailable =>
      'The weather service could not be reached. Try again later.';

  @override
  String get weatherInsufficientData =>
      'Wind or wave forecasts are missing for part of this trip, so the risk cannot be assessed.';

  @override
  String get weatherAiUnavailable =>
      'The AI assessment is unavailable right now, so no risk level is shown.';

  @override
  String get weatherStale =>
      'The weather provider could not be reached; this is an older forecast.';

  @override
  String get weatherDetails => 'Hourly forecast and source';

  @override
  String get weatherHourLabel => 'Hour';

  @override
  String weatherApproximate(String place) {
    return 'Forecast for $place, the nearest reference point. Conditions at your marina may differ.';
  }

  @override
  String weatherForecastPoint(String place) {
    return 'Forecast for the area of $place.';
  }

  @override
  String weatherRetrieved(String time) {
    return 'Retrieved $time';
  }

  @override
  String weatherModel(String model) {
    return 'AI model: $model';
  }

  @override
  String get bookingUnavailable => 'Not available for booking';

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
  String get businessNameLabel => 'Business';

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
      'Verified owner: MarineGo checked your national ID.';

  @override
  String get operatorNotVerified =>
      'Not verified yet: open My Verification and upload your national ID before publishing trips.';

  @override
  String get listingsDraft => 'Drafts';

  @override
  String get listingsArchived => 'Archived';

  @override
  String get listingsTotal => 'All listings';

  @override
  String get openOwnerDashboard => 'Manage my listings';

  @override
  String get adminAreaTitle => 'Administration';

  @override
  String get adminCustomers => 'Customers';

  @override
  String get adminBoatOwners => 'Boat owners';

  @override
  String get adminAdministrators => 'Administrators';

  @override
  String get customerAreaHint => 'Your trips are listed under My bookings.';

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

  @override
  String get ownerDashboardTitle => 'Owner dashboard';

  @override
  String get ownerOnlyTitle => 'This page is for boat owners';

  @override
  String get ownerOnlyHint =>
      'Sign in with a boat owner account to manage trip listings.';

  @override
  String get backToTrips => 'Back to trips';

  @override
  String get myListings => 'My listings';

  @override
  String get newListing => 'New listing';

  @override
  String get loadingListings => 'Loading your listings...';

  @override
  String get listingsLoadFailed => 'Could not load your listings';

  @override
  String get noListingsYet => 'You have no listings yet';

  @override
  String get noListingsYetHint =>
      'Create your first trip listing. It stays a private draft until you submit it for review.';

  @override
  String get createFirstListing => 'Create a listing';

  @override
  String get statusDraft => 'Draft';

  @override
  String get statusArchived => 'Archived';

  @override
  String get statusDraftHint =>
      'Only you can see this draft. Publish it when it is ready.';

  @override
  String get statusPublished => 'Published';

  @override
  String get statusSuspended => 'Suspended';

  @override
  String get statusPublishedHint => 'Customers can see and book this trip.';

  @override
  String get statusSuspendedHint =>
      'MarineGo suspended this trip. Customers cannot see or book it; existing bookings are kept.';

  @override
  String get listingsPublished => 'Published';

  @override
  String get listingsSuspended => 'Suspended';

  @override
  String get statusArchivedHint =>
      'Archived listings are hidden from customers. Restore it as a draft to use it again; it will need a new review.';

  @override
  String get listingStatusTitle => 'Listing status';

  @override
  String get listingIncompleteNotice =>
      'Before publishing, complete the details and choose a verified boat and captain. Your account must be verified too.';

  @override
  String get listingHiddenNotice =>
      'Customers cannot see or book this trip until your account, boat and captain are verified again. Existing bookings are kept.';

  @override
  String get showcaseReadOnly =>
      'Showcase listings are demonstration content and cannot be changed.';

  @override
  String lastUpdated(String date) {
    return 'Last updated $date';
  }

  @override
  String get boatDetailsTitle => 'About the boat';

  @override
  String get scheduleNotSet => 'Not set';

  @override
  String get bookingShared => 'Shared seats';

  @override
  String get bookingFullCharter => 'Full charter';

  @override
  String get bookingSharedHint =>
      'Customers book individual seats. The price is per person.';

  @override
  String get bookingFullCharterHint =>
      'One customer books the whole boat. The price is for the whole trip.';

  @override
  String get pricePerPerson => 'per person';

  @override
  String get pricePerTrip => 'for the whole boat';

  @override
  String priceWithUnit(String price, String unit) {
    return '$price $unit';
  }

  @override
  String get createListingTitle => 'New trip listing';

  @override
  String get editListingTitle => 'Edit listing';

  @override
  String get draftSaveNote =>
      'Saving keeps the listing as a private draft. Customers see it only after you submit it for review and an administrator approves it.';

  @override
  String get sectionBasics => 'Trip information';

  @override
  String get sectionBoatPricing => 'Boat, price and capacity';

  @override
  String get sectionMarinaSchedule => 'Marina and schedule';

  @override
  String get sectionCoverPhoto => 'Cover photo';

  @override
  String get listingTitleLabel => 'Trip title';

  @override
  String get tripTypeLabel => 'Trip type';

  @override
  String get descriptionLabel => 'Description';

  @override
  String get descriptionHelper =>
      'What customers will do and what is included.';

  @override
  String get bookingTypeLabel => 'How the trip is sold';

  @override
  String get priceFieldLabel => 'Price (SAR)';

  @override
  String get capacityFieldLabel => 'Passenger capacity';

  @override
  String get boatDetailsLabel => 'Boat details (optional)';

  @override
  String get boatDetailsHelper =>
      'For example the boat type and length, facilities and safety equipment on board.';

  @override
  String get marinaLabel => 'Departure marina';

  @override
  String get marinaHelper =>
      'Choose from the marinas MarineGo supports. The marina also sets the weather area.';

  @override
  String get marinasLoadFailed => 'Could not load the marinas.';

  @override
  String get mapsUrlLabel => 'Google Maps link';

  @override
  String get departureTimeLabel => 'Departs';

  @override
  String get returnTimeLabel => 'Returns';

  @override
  String get chooseTime => 'Choose';

  @override
  String get scheduleHelper =>
      'Usual daily schedule in Saudi Arabia time (UTC+3), returning the same day. The trip date is chosen when booking.';

  @override
  String get coverPhotoNote =>
      'These are illustrative stock photos and do not show your boat. Uploading your own photos will be added later.';

  @override
  String get noCoverPhoto => 'No photo';

  @override
  String coverPhotoNumber(int number) {
    return 'Photo $number';
  }

  @override
  String get saveDraft => 'Save draft';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get listingSaved => 'Listing saved as a draft.';

  @override
  String get formHasErrors =>
      'Some fields need your attention. Check the messages above.';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionPublish => 'Publish';

  @override
  String get actionUnpublish => 'Unpublish';

  @override
  String get actionArchive => 'Archive';

  @override
  String get actionRestore => 'Restore as draft';

  @override
  String get actionDelete => 'Delete draft';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirmPublishTitle => 'Publish this trip?';

  @override
  String get confirmPublishBody =>
      'Customers can see and book it right away. It stays bookable while your account, boat and captain remain verified.';

  @override
  String get confirmArchiveTitle => 'Archive this listing?';

  @override
  String get confirmArchiveBody =>
      'Customers will no longer see it. You can restore it later as a draft, which must be reviewed again.';

  @override
  String get confirmDeleteTitle => 'Delete this draft?';

  @override
  String get confirmDeleteBody =>
      'The draft will be deleted permanently. This cannot be undone.';

  @override
  String get listingPublished => 'Trip published.';

  @override
  String get listingUnpublished => 'Trip moved back to drafts.';

  @override
  String get listingArchived => 'Listing archived.';

  @override
  String get listingRestored => 'Listing restored as a draft.';

  @override
  String get listingDeleted => 'Draft deleted.';

  @override
  String get listingNotFound => 'This listing no longer exists.';

  @override
  String get listingActionConflict =>
      'This action is not available for the listing\'s current status. The listing has been refreshed.';

  @override
  String get listingHasBookings =>
      'This listing has bookings and cannot be deleted. Archive it instead.';

  @override
  String get listingRejectedByServer =>
      'The server did not accept some of the values. Check the form and try again.';

  @override
  String get errorTextNeedsLetters => 'Must contain letters';

  @override
  String get errorInvalidCharacters =>
      'Contains characters that are not allowed';

  @override
  String get errorPriceInvalid =>
      'Enter a price greater than 0, with at most 2 decimal places';

  @override
  String errorPriceTooHigh(int max) {
    return 'The price cannot be more than $max SAR';
  }

  @override
  String get errorCapacityInvalid =>
      'Enter a whole number of passengers, at least 1';

  @override
  String errorCapacityTooHigh(int max) {
    return 'Capacity cannot be more than $max passengers';
  }

  @override
  String get errorEndBeforeStart =>
      'The return time must be later than the departure time on the same day';

  @override
  String errorDurationTooShort(int minutes) {
    return 'The trip must last at least $minutes minutes';
  }

  @override
  String errorDurationTooLong(int hours) {
    return 'The trip cannot last more than $hours hours';
  }

  @override
  String get documentOwnerId => 'Owner ID (national ID or Iqama)';

  @override
  String get documentCaptainLicense => 'Captain licence';

  @override
  String get documentBoatLicense => 'Boat licence';

  @override
  String get documentBoatRegistration => 'Boat registration';

  @override
  String get documentStatusFormatInvalid => 'Invalid format – replace it';

  @override
  String get documentStatusPendingReview => 'Awaiting review';

  @override
  String get documentStatusApproved => 'Accepted by an administrator';

  @override
  String get documentStatusRejected => 'Not accepted – replace it';

  @override
  String get documentNotUploaded => 'Not uploaded';

  @override
  String get documentView => 'View';

  @override
  String get documentDownload => 'Download';

  @override
  String documentUploadedOn(String date) {
    return 'Uploaded $date';
  }

  @override
  String get documentSaved => 'Document saved.';

  @override
  String get documentErrorEmpty => 'The file is empty.';

  @override
  String documentErrorTooLarge(int maxMb) {
    return 'The file is too large. The maximum size is $maxMb MB.';
  }

  @override
  String get documentErrorUnsupported =>
      'Only PDF, JPEG and PNG files can be uploaded.';

  @override
  String get documentErrorContentMismatch =>
      'The file is damaged or is not really a PDF, JPEG or PNG file.';

  @override
  String get documentErrorStorage =>
      'The document could not be stored right now. Please try again later.';

  @override
  String get documentNotFound => 'This document is no longer available.';

  @override
  String get documentPreviewUnavailable =>
      'This image cannot be shown here. Download it to open it.';

  @override
  String fileSizeKb(int size) {
    return '$size KB';
  }

  @override
  String fileSizeMb(String size) {
    return '$size MB';
  }

  @override
  String documentReviewNote(String note) {
    return 'Administrator note: $note';
  }

  @override
  String get moderationNoteTitle => 'Suspended by MarineGo';

  @override
  String get adminOnlyTitle => 'This page is for administrators';

  @override
  String get adminOnlyHint =>
      'Sign in with an administrator account to review listings.';

  @override
  String get adminDashboardTitle => 'Review dashboard';

  @override
  String get openReviewDashboard => 'Open review dashboard';

  @override
  String get adminConsoleLabel => 'Administration';

  @override
  String get navBrowseTrips => 'Browse trips';

  @override
  String adminWelcome(String name) {
    return 'Welcome, $name';
  }

  @override
  String get adminSubtitleDefault => 'Here is what needs your attention today.';

  @override
  String get priorityTitle => 'Requests that need your review';

  @override
  String get startReviewing => 'Start review';

  @override
  String nextRequest(String title) {
    return 'Next: $title';
  }

  @override
  String get heroAllClear => 'Nothing is waiting for your review right now.';

  @override
  String get pendingLoadFailed => 'Could not load the waiting requests.';

  @override
  String get summaryLoadFailed => 'Could not load the overview.';

  @override
  String get reviewDisclaimer =>
      'Automatic checks cover only the file format and dates. Approval is an administrative decision by MarineGo, not a government verification.';

  @override
  String get adminCountPending => 'Requests awaiting review';

  @override
  String get loadingQueue => 'Loading requests…';

  @override
  String get queueLoadFailed =>
      'Could not load the requests. Please try again.';

  @override
  String get queueEmpty => 'No requests match these filters';

  @override
  String get queueEmptyHint => 'Try another status or show all requests.';

  @override
  String submittedOn(String date) {
    return 'Submitted $date';
  }

  @override
  String get loadingReview => 'Loading the request…';

  @override
  String get reviewLoadFailed => 'Could not load this request';

  @override
  String get ownerNameLabel => 'Owner';

  @override
  String get contactNumberLabel => 'Contact number';

  @override
  String get tripDetailsTitle => 'Trip details';

  @override
  String get adminDocPending => 'Awaiting review';

  @override
  String get adminDocApproved => 'Administratively approved';

  @override
  String get adminDocRejected => 'Rejected — waiting for the owner';

  @override
  String get adminDocFormatInvalid => 'Invalid file — waiting for the owner';

  @override
  String get formatChecksPassed => 'Automatic file checks passed';

  @override
  String get formatChecksWarning => 'File checks passed with notes';

  @override
  String get formatChecksFailed => 'Automatic file checks failed';

  @override
  String get checkFileStored => 'File stored';

  @override
  String get checkFileMissing =>
      'File missing — the owner must upload it again';

  @override
  String get checkTypeMatches => 'Content matches the file type';

  @override
  String get checkTypeMismatch =>
      'Content does not match the file type — the file may be damaged';

  @override
  String get checkSizeOk => 'Size within the limit';

  @override
  String get checkSizeMismatch => 'Size does not match the upload';

  @override
  String get expiryNotProvided =>
      'No expiry date entered — check the document itself';

  @override
  String get expiryRequired => 'An expiry date is required for this document';

  @override
  String expiryValid(String date) {
    return 'Valid until $date';
  }

  @override
  String expiryExpiringSoon(String date) {
    return 'Expires soon: $date';
  }

  @override
  String expiryExpired(String date) {
    return 'Expired on $date';
  }

  @override
  String reviewedByOn(String name, String date) {
    return 'Reviewed by $name on $date';
  }

  @override
  String get actionApprove => 'Approve';

  @override
  String get actionReject => 'Reject';

  @override
  String get confirmDocumentApproveTitle => 'Approve this document?';

  @override
  String confirmDocumentApproveBody(String document) {
    return '$document will be marked as administratively approved. This is not a government verification.';
  }

  @override
  String rejectDocumentTitle(String document) {
    return 'Reject $document';
  }

  @override
  String get rejectionNoteLabel => 'What needs to be corrected?';

  @override
  String get rejectionDialogHint =>
      'The owner will see this note so they can fix the issue.';

  @override
  String get rejectionNoteRequired =>
      'Please explain the reason in at least 5 characters.';

  @override
  String get documentApprovedMessage => 'Document approved.';

  @override
  String get documentRejectedMessage =>
      'Document rejected. The owner will see your note.';

  @override
  String get historyTitle => 'Review history';

  @override
  String get historyEmpty => 'No decisions have been made yet.';

  @override
  String get decisionApproved => 'Approved';

  @override
  String get decisionRejected => 'Rejected';

  @override
  String get reviewChanged =>
      'This item changed since you opened it. It has been reloaded; please review it again.';

  @override
  String get reviewNotAvailable =>
      'This request is no longer waiting for review.';

  @override
  String get reviewFileMissing =>
      'The document file is missing. Reject the document so the owner uploads it again.';

  @override
  String get reviewFileDamaged =>
      'The stored file is damaged and cannot be opened.';

  @override
  String get filtersButton => 'Filters';

  @override
  String get filterSheetTitle => 'Filter trips';

  @override
  String get filterMarina => 'Marina';

  @override
  String get filterAnyMarina => 'Any marina';

  @override
  String get filterBookingType => 'Booking type';

  @override
  String get filterPrice => 'Price (SAR)';

  @override
  String get filterPriceNote =>
      'Shared trips are priced per person; full charters are priced for the whole boat.';

  @override
  String get filterMinCapacity => 'Minimum passengers';

  @override
  String get filterAnyCapacity => 'Any size';

  @override
  String get filterApply => 'Show results';

  @override
  String get filterReset => 'Reset';

  @override
  String get clearAllFilters => 'Clear all';

  @override
  String get removeFilter => 'Remove filter';

  @override
  String chipPriceRange(String min, String max) {
    return '$min–$max SAR';
  }

  @override
  String chipMinCapacity(int count) {
    return '$count+ passengers';
  }

  @override
  String chipSearch(String query) {
    return '“$query”';
  }

  @override
  String get filterOptionsFailed =>
      'Could not load the filters. Please try again.';

  @override
  String get myBookings => 'My bookings';

  @override
  String get bookTitle => 'Book this trip';

  @override
  String get departureDateLabel => 'Departure date';

  @override
  String get changeDate => 'Change date';

  @override
  String get seatsLabel => 'Seats';

  @override
  String get partySizeLabel => 'Party size';

  @override
  String get seatsHint => 'The price is per person.';

  @override
  String partySizeHint(int capacity) {
    return 'One price for the whole boat, for up to $capacity passengers.';
  }

  @override
  String get fewerSeats => 'Fewer';

  @override
  String get moreSeats => 'More';

  @override
  String seatsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seats left',
      one: '1 seat left',
      zero: 'No seats left',
    );
    return '$_temp0';
  }

  @override
  String get boatAvailable => 'The whole boat is available on this date.';

  @override
  String get departureSoldOut => 'Sold out on this date.';

  @override
  String get departureNotEnoughSeats =>
      'Not enough seats are left for this many passengers.';

  @override
  String get departureChartered => 'The whole boat is booked on this date.';

  @override
  String get departureHasPassengers =>
      'Seats are already booked on this date, so the boat cannot be chartered.';

  @override
  String get tryAnotherDate => 'Try another date.';

  @override
  String priceTimesSeats(String price, int count) {
    return '$price × $count';
  }

  @override
  String get priceWholeBoat => 'Whole boat';

  @override
  String get totalLabel => 'Total';

  @override
  String get continueBooking => 'Continue';

  @override
  String get signInToBook => 'Sign in to book';

  @override
  String get signInToBookHint =>
      'You will come back to this trip after signing in.';

  @override
  String get customersOnlyBooking =>
      'Booking is available to customer accounts.';

  @override
  String get tripNotBookable => 'This trip is not open for booking.';

  @override
  String get availabilityLoadFailed => 'Could not check availability.';

  @override
  String get saudiTimeNote => 'All times are Saudi Arabia time.';

  @override
  String get availabilityRecheckNote =>
      'Seats are checked again when you confirm.';

  @override
  String get confirmBookingTitle => 'Review your booking';

  @override
  String get confirmBookingButton => 'Confirm booking';

  @override
  String get bookingSubmitting => 'Booking…';

  @override
  String get bookingNoPaymentNote =>
      'No payment is taken now. Your seats are held as a pending booking. After adding the passengers\' details you make a simulated payment (demo), which MarineGo holds until the trip is completed.';

  @override
  String get bookingFailed => 'Could not complete the booking.';

  @override
  String get bookingNetworkError =>
      'We could not reach MarineGo. Try again: if the booking was already saved, you will not be booked twice.';

  @override
  String get departureNoLongerAvailable =>
      'This departure is no longer available';

  @override
  String get chooseAnotherDate => 'Choose another date';

  @override
  String get bookingCreatedTitle => 'Booking received';

  @override
  String get bookingCreatedBody =>
      'Your seats are reserved. No payment has been taken.';

  @override
  String get bookingDetailsTitle => 'Booking details';

  @override
  String bookingNumber(int id) {
    return 'Booking #$id';
  }

  @override
  String get bookingStatusPending => 'Pending';

  @override
  String get bookingStatusConfirmed => 'Confirmed';

  @override
  String get bookingStatusCancelled => 'Cancelled';

  @override
  String get bookingStatusCompleted => 'Completed';

  @override
  String get bookingStatusPendingHint =>
      'Your seats are reserved. Add every passenger\'s details, then make the simulated payment to confirm. Nothing has been charged.';

  @override
  String get bookingStatusConfirmedHint =>
      'Your booking is confirmed and its simulated payment is held.';

  @override
  String get bookingStatusCancelledHint =>
      'This booking was cancelled and its seats were released.';

  @override
  String get bookingStatusCompletedHint => 'This trip has taken place.';

  @override
  String get cancelBooking => 'Cancel booking';

  @override
  String get confirmCancelTitle => 'Cancel this booking?';

  @override
  String get confirmCancelBody =>
      'Your seats will be released for other customers and a held simulated payment is refunded in full. This cannot be undone.';

  @override
  String get keepBooking => 'Keep booking';

  @override
  String get bookingCancelledMessage => 'Booking cancelled.';

  @override
  String get cancelFailed => 'Could not cancel the booking.';

  @override
  String get cannotCancelAnymore => 'This booking can no longer be cancelled.';

  @override
  String get loadingBookings => 'Loading your bookings…';

  @override
  String get bookingsLoadFailed => 'Could not load your bookings.';

  @override
  String get bookingLoadFailed => 'Could not load this booking.';

  @override
  String get myBookingsEmpty => 'No bookings yet';

  @override
  String get myBookingsEmptyHint =>
      'Browse trips and book your first sea trip.';

  @override
  String get browseTrips => 'Browse trips';

  @override
  String get upcomingBookings => 'Upcoming';

  @override
  String get pastBookings => 'Past and cancelled';

  @override
  String get viewMyBookings => 'View my bookings';

  @override
  String bookedOn(String date) {
    return 'Booked $date';
  }

  @override
  String cancelledOn(String date) {
    return 'Cancelled $date';
  }

  @override
  String get priceNotRecorded => 'Not recorded';

  @override
  String get customerOnlyTitle => 'This page is for customers';

  @override
  String get customerOnlyHint =>
      'Sign in with a customer account to see bookings.';

  @override
  String get passengerDetailsTitle => 'Passenger details';

  @override
  String get addPassengerDetails => 'Add passenger details';

  @override
  String get editPassengerDetails => 'Edit passenger details';

  @override
  String get viewPassengerDetails => 'View passenger details';

  @override
  String passengersProgress(int submitted, int total) {
    return 'Details added: $submitted of $total';
  }

  @override
  String passengersRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count passengers\' details left',
      one: '1 passenger\'s details left',
      zero: 'All passenger details are added',
    );
    return '$_temp0';
  }

  @override
  String get passengersNeededHint =>
      'Add the details of everyone travelling before the trip. You can save some now and finish later.';

  @override
  String get yourDetailsTitle => 'Your details';

  @override
  String sharedPassengersIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Enter the details of each person travelling on the $count seats you booked.',
      one: 'Enter the details of the person travelling on this seat.',
    );
    return '$_temp0';
  }

  @override
  String get groupPassengersTitle => 'Your group';

  @override
  String charterPassengersIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add everyone in your group, up to $count people.',
      one: 'Add the person travelling on this private trip.',
    );
    return '$_temp0';
  }

  @override
  String passengerNumber(int number) {
    return 'Passenger $number';
  }

  @override
  String get passengerNameLabel => 'Full name';

  @override
  String get demoIdLabel => 'ID number (demo)';

  @override
  String get demoIdHint => 'e.g. DEMO482913';

  @override
  String get demoIdNotice =>
      'This is a demo: use a made-up ID that starts with DEMO. Never enter a real ID, iqama or passport number.';

  @override
  String get passengerPrivacyNote =>
      'Only you and the boat operator can see these details. The operator sees each name and only the last 4 characters of the ID.';

  @override
  String get errorDemoIdNumber =>
      'Use a demo ID: DEMO followed by letters or numbers';

  @override
  String get errorDuplicateIdNumber =>
      'Each passenger needs a different ID number';

  @override
  String get addPassenger => 'Add passenger';

  @override
  String removePassenger(int number) {
    return 'Remove passenger $number';
  }

  @override
  String clearPassenger(int number) {
    return 'Clear passenger $number';
  }

  @override
  String get savePassengers => 'Save details';

  @override
  String get passengersSaved => 'Passenger details saved';

  @override
  String get passengersSaveFailed =>
      'Couldn\'t save the details. Check your connection and try again.';

  @override
  String get passengersCheckDetails =>
      'Some details need fixing. Check the highlighted fields.';

  @override
  String get passengersOutdated =>
      'These details were changed on another device, so we loaded the latest version. Review them and save again.';

  @override
  String get passengersLocked =>
      'Passenger details can no longer be changed for this booking.';

  @override
  String get passengersLoadFailed => 'Couldn\'t load the passenger details';

  @override
  String get loadingPassengers => 'Loading passenger details…';

  @override
  String get noPassengersAdded => 'No passenger details were added.';

  @override
  String get unsavedChanges => 'Unsaved changes';

  @override
  String get discardChangesTitle => 'Leave without saving?';

  @override
  String get discardChangesBody =>
      'The passenger details you entered haven\'t been saved.';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get discardChanges => 'Leave';

  @override
  String get passengerListTitle => 'Passenger list';

  @override
  String get viewPassengerList => 'View passenger list';

  @override
  String get passengerListHint =>
      'See who is travelling on your upcoming departures.';

  @override
  String get manifestIntro =>
      'Upcoming departures, and earlier trips waiting for completion, with their passengers. Only you can see this list; cancelled bookings are not shown.';

  @override
  String get manifestEmptyTitle => 'No upcoming bookings yet';

  @override
  String get manifestEmptyBody =>
      'Passengers will appear here once customers book this trip.';

  @override
  String get manifestLoadFailed => 'Couldn\'t load the passenger list';

  @override
  String get loadingManifest => 'Loading the passenger list…';

  @override
  String manifestDepartureSummary(int reserved, int submitted) {
    return 'Booked: $reserved · Details received: $submitted';
  }

  @override
  String manifestMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count passengers\' details not added yet',
      one: '1 passenger\'s details not added yet',
    );
    return '$_temp0';
  }

  @override
  String idEndingWith(String last4) {
    return 'ID ending $last4';
  }

  @override
  String get detailsComplete => 'Details complete';

  @override
  String get detailsIncomplete => 'Details incomplete';

  @override
  String get actionRevoke => 'Revoke';

  @override
  String get actionSuspend => 'Suspend';

  @override
  String get addBoat => 'Add boat';

  @override
  String get addCaptain => 'Add captain';

  @override
  String get adminSectionOverview => 'Overview';

  @override
  String get adminSectionRequests => 'Verification requests';

  @override
  String get adminSectionOwners => 'Boat owners';

  @override
  String get adminSectionBoats => 'Registered boats';

  @override
  String get adminSectionTrips => 'Trips management';

  @override
  String get alreadySuspended =>
      'It is already suspended with another reason. Restore it first.';

  @override
  String get amenitiesHelper =>
      'Choose what is available on board. Customers see this list; it does not change the price.';

  @override
  String get amenitiesPriceNote =>
      'Available on board as described by the operator. Not a list of extras included in the price.';

  @override
  String get amenitiesTitle => 'On board';

  @override
  String get amenityMeals => 'Meals';

  @override
  String get amenityDrinks => 'Drinks';

  @override
  String get amenitySnacks => 'Snacks';

  @override
  String get amenityFishingEquipment => 'Fishing equipment';

  @override
  String get amenitySnorkelingEquipment => 'Snorkeling equipment';

  @override
  String get amenityShadedSeating => 'Shaded seating';

  @override
  String get amenityToilet => 'Toilet';

  @override
  String get amenityAudioSystem => 'Audio system';

  @override
  String get anotherCaptain => 'Another captain';

  @override
  String get archiveFleetBody =>
      'It is hidden from your lists and cannot be chosen for new trips. Its documents and history are kept.';

  @override
  String get archivedMessage => 'Archived.';

  @override
  String get blockerOwnerNotVerified => 'Your identity is not verified yet.';

  @override
  String get blockerOwnerSuspended => 'Your account is suspended by MarineGo.';

  @override
  String get blockerBoatMissing => 'Choose a boat for this trip.';

  @override
  String get blockerBoatNotVerified => 'The chosen boat is not verified yet.';

  @override
  String get blockerCapacityExceedsBoat =>
      'The trip capacity is higher than the boat\'s capacity.';

  @override
  String get blockerCaptainMissing => 'Choose a captain for this trip.';

  @override
  String get blockerCaptainNotVerified =>
      'The chosen captain\'s license is not verified yet.';

  @override
  String get blockerMarinaMissing => 'Choose a marina.';

  @override
  String get blockerDetailsIncomplete => 'Some trip details are missing.';

  @override
  String get blockersTitle => 'Before this trip can be published';

  @override
  String get boatAddedMessage =>
      'Boat added. Upload its license and registration.';

  @override
  String get boatApprovedMessage => 'Boat details approved.';

  @override
  String get boatRejectedMessage => 'Boat details rejected.';

  @override
  String get boatSavedMessage => 'Boat saved.';

  @override
  String get boatDetailsWaiting =>
      'The boat\'s name, registration number or capacity waits for your decision.';

  @override
  String get boatDetailsWaitingOwner =>
      'The boat\'s details are waiting for MarineGo review.';

  @override
  String get boatEditReviewHint =>
      'Changing the name, registration number or capacity sends the boat back to review.';

  @override
  String get boatLabel => 'Boat';

  @override
  String get boatNameLabel => 'Boat name';

  @override
  String get boatsEmpty => 'No registered boats';

  @override
  String get boatsTitle => 'Boats';

  @override
  String get captainAddedMessage =>
      'Captain added. Upload the captain\'s license.';

  @override
  String get captainLabel => 'Captain';

  @override
  String get captainLicenseHint =>
      'A trip can be published once the captain\'s license is verified.';

  @override
  String get captainsTitle => 'Captains';

  @override
  String get chooseDate => 'Choose date';

  @override
  String get clearDate => 'Clear date';

  @override
  String get confirmBoatApproveTitle => 'Approve boat details?';

  @override
  String get confirmRestoreBody =>
      'It will be active again. Trips become visible only when all their requirements are met.';

  @override
  String get decisionRevoked => 'Revoked';

  @override
  String get decisionSuspended => 'Suspended';

  @override
  String get decisionRestored => 'Restored';

  @override
  String get documentRenewal => 'Renewal';

  @override
  String get documentRevokedMessage => 'Approval revoked.';

  @override
  String get documentSentForReview => 'Uploaded. MarineGo will review it.';

  @override
  String get documentStatusRevoked => 'Approval revoked';

  @override
  String get documentStatusSuperseded => 'Replaced by a newer version';

  @override
  String get documentUpload => 'Upload';

  @override
  String get documentWithdrawnMessage => 'Upload withdrawn.';

  @override
  String get editBoat => 'Edit boat';

  @override
  String get errorRegistrationInvalid =>
      'Use 3 to 50 letters, digits, spaces, \'-\' or \'/\'.';

  @override
  String get expiryDateOptional => 'Expiry date on the document (optional)';

  @override
  String get fleetDuplicate => 'You already registered this.';

  @override
  String get fleetInUse =>
      'A published trip uses it. Unpublish or archive that trip first.';

  @override
  String get fleetLoadFailed => 'Your boats and captains could not be loaded.';

  @override
  String get fleetNotFound =>
      'This boat or captain no longer exists. Reload the page.';

  @override
  String get historyOwner => 'Owner account';

  @override
  String get iAmTheCaptain => 'I am the captain';

  @override
  String get identityTitle => 'National ID';

  @override
  String get legacyDocumentsTitle => 'Earlier documents';

  @override
  String get legacyDocumentsHint =>
      'Uploaded for this trip before owner verification existed. Kept for history only.';

  @override
  String get listingSuspendedMessage =>
      'Trip suspended. Customers can no longer see or book it.';

  @override
  String get listingRestoredMessage => 'Trip restored and published again.';

  @override
  String get loadingVerification => 'Loading your verification…';

  @override
  String get metricVerifiedOwners => 'Verified owners';

  @override
  String get metricSuspendedOwners => 'Suspended owners';

  @override
  String get metricRegisteredBoats => 'Registered boats';

  @override
  String get metricBoatsAwaiting => 'Boats awaiting approval';

  @override
  String get metricPublishedTrips => 'Published trips';

  @override
  String get metricSuspendedTrips => 'Suspended trips';

  @override
  String get moderationNotPublished => 'Only published trips can be suspended.';

  @override
  String get moderationPanelTitle => 'Moderation';

  @override
  String get moderationTitle => 'Trip moderation';

  @override
  String get noAmenities => 'None selected';

  @override
  String get noBoatsYet => 'No boats yet.';

  @override
  String get noCaptainsYet => 'No captains yet.';

  @override
  String get noDocumentYet => 'No document uploaded yet.';

  @override
  String get notChosen => 'Not chosen';

  @override
  String get openOwner => 'Open owner';

  @override
  String get openVerification => 'My Verification';

  @override
  String get ownerReviewTitle => 'Boat owner';

  @override
  String get ownerStatusUnverifiedHint =>
      'Upload your national ID to start. MarineGo checks it by hand.';

  @override
  String get ownerStatusPendingHint =>
      'Your national ID is waiting for MarineGo review.';

  @override
  String get ownerStatusVerifiedHint =>
      'Your identity is verified by MarineGo. This is MarineGo\'s own check, not a government certification.';

  @override
  String get ownerStatusExpiredHint =>
      'Your national ID has expired. Upload a renewed one.';

  @override
  String get ownerStatusRejectedHint =>
      'Your national ID was not accepted. See the reason below and upload a new one.';

  @override
  String get ownerStatusSuspendedHint =>
      'MarineGo suspended your account. Your trips cannot be booked.';

  @override
  String get ownersEmpty => 'No boat owners';

  @override
  String get publishBlockedNotice =>
      'The trip was saved as a draft but cannot be published yet. See what is missing below.';

  @override
  String get publishHint =>
      'Publishing makes the trip visible and bookable right away. MarineGo may suspend trips that break the rules.';

  @override
  String get publishListing => 'Publish';

  @override
  String get registerFleetAction => 'Register boats and captains';

  @override
  String get registrationNumberLabel => 'Registration number';

  @override
  String get renewDocument => 'Upload a renewed version';

  @override
  String get renewalWaitingHint =>
      'A renewal is waiting for review. The approved version stays valid meanwhile.';

  @override
  String get replaceWaitingDocument => 'Replace the waiting file';

  @override
  String get requestOwnerIdentity => 'National ID';

  @override
  String get requestCaptainLicense => 'Captain license';

  @override
  String get requestBoat => 'Boat details';

  @override
  String get requestBoatDocument => 'Boat document';

  @override
  String get requestsEmpty => 'No verification requests';

  @override
  String get requestsEmptyHint =>
      'New uploads and boat registrations will appear here.';

  @override
  String get restoreBlocked =>
      'The trip cannot be restored until its owner, boat and captain are verified again.';

  @override
  String get restoreBoat => 'Restore boat';

  @override
  String get restoreListing => 'Restore trip';

  @override
  String get restoreListingTitle => 'Restore this trip?';

  @override
  String get restoreListingBody =>
      'It will be published again and customers can book it.';

  @override
  String get restoreOwner => 'Restore owner';

  @override
  String get restoredMessage => 'Restored.';

  @override
  String get reviewChecksFailed =>
      'The file does not pass the file and date checks, so it cannot be approved.';

  @override
  String get revokeDialogHint =>
      'The owner sees this reason. Trips that depend on this document stop being bookable.';

  @override
  String get saveAction => 'Save';

  @override
  String get scheduleLabel => 'Schedule';

  @override
  String get singleLanguageHelper =>
      'Write in Arabic, English or both; customers see it as written.';

  @override
  String get suspendBoat => 'Suspend boat';

  @override
  String get suspendDialogHint =>
      'The owner sees this reason. Nothing is deleted; you can restore later.';

  @override
  String get suspendListing => 'Suspend trip';

  @override
  String get suspendListingTitle => 'Suspend this trip?';

  @override
  String get suspendListingHint =>
      'Customers can no longer see or book it. Existing bookings are kept. The owner sees this reason.';

  @override
  String get suspendOwner => 'Suspend owner';

  @override
  String get suspendedMessage => 'Suspended.';

  @override
  String get suspensionReasonLabel => 'Reason for suspension';

  @override
  String get tabTripDetails => 'Trip details';

  @override
  String get tabAmenities => 'Amenities';

  @override
  String get tabReviewPublish => 'Review and publish';

  @override
  String get tripsEmpty => 'No trips';

  @override
  String get uploadReviewHint =>
      'MarineGo reviews every upload by hand. An approved version stays valid until the new one is approved.';

  @override
  String get verificationCardHint =>
      'Verify your identity, boats and captains to publish trips.';

  @override
  String get verificationLoadFailed => 'Your verification could not be loaded.';

  @override
  String get verificationRequirements =>
      'To publish a trip you need a verified national ID, a verified boat (license and registration) and a captain with a verified license.';

  @override
  String get verificationTitle => 'My Verification';

  @override
  String get verificationUnverified => 'Not verified';

  @override
  String get verificationPending => 'Pending review';

  @override
  String get verificationVerified => 'Verified';

  @override
  String get verificationExpired => 'Expired';

  @override
  String get verificationRejected => 'Rejected';

  @override
  String get verificationSuspended => 'Suspended';

  @override
  String get verificationIncomplete => 'Incomplete';

  @override
  String get withdrawDocument => 'Withdraw';

  @override
  String get withdrawDocumentTitle => 'Withdraw this upload?';

  @override
  String get withdrawDocumentBody =>
      'The file waiting for review is removed. An approved version stays valid.';

  @override
  String amenitiesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String archiveBoatTitle(String name) {
    return 'Archive $name?';
  }

  @override
  String archiveCaptainTitle(String name) {
    return 'Archive $name?';
  }

  @override
  String captainIsOwner(String name) {
    return '$name (you)';
  }

  @override
  String confirmBoatApproveBody(String name) {
    return 'Approve the name, registration number and capacity of $name? The boat is verified once its license and registration are approved too.';
  }

  @override
  String confirmRestoreTitle(String name) {
    return 'Restore $name?';
  }

  @override
  String documentExpiresOn(String date) {
    return 'Expires $date';
  }

  @override
  String historyBoat(String name) {
    return 'Boat $name';
  }

  @override
  String historyListing(int id) {
    return 'Trip #$id';
  }

  @override
  String ownerCounts(int boats, int captains, int trips) {
    return 'Boats: $boats · Captains: $captains · Published trips: $trips';
  }

  @override
  String publishedOn(String date) {
    return 'Published $date';
  }

  @override
  String rejectBoatTitle(String name) {
    return 'Reject the details of $name?';
  }

  @override
  String revokeDocumentTitle(String document) {
    return 'Revoke approval of $document?';
  }

  @override
  String suspendTitle(String name) {
    return 'Suspend $name?';
  }

  @override
  String suspensionNote(String note) {
    return 'Suspended: $note';
  }

  @override
  String verificationStatusLine(String status) {
    return 'Verification: $status';
  }

  @override
  String waitingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count waiting',
      one: '1 waiting',
    );
    return '$_temp0';
  }

  @override
  String get demoSimulation => 'DEMO · SIMULATION';

  @override
  String get paymentProtectionTitle => 'Payment protection';

  @override
  String paymentAmountLabel(String amount) {
    return 'Amount: $amount';
  }

  @override
  String get paymentStatusPending => 'Awaiting payment';

  @override
  String get paymentStatusHeld => 'Held by MarineGo';

  @override
  String get paymentStatusReleased => 'Released to the owner';

  @override
  String get paymentStatusRefunded => 'Refunded';

  @override
  String get paymentStatusCancelled => 'Nothing charged';

  @override
  String get paymentPendingHint =>
      'Simulation: no money is charged. Once every passenger\'s details are added, pay to confirm your booking. The payment is then held by MarineGo, not passed to the boat owner.';

  @override
  String get paymentNeedsPassengers =>
      'Add every passenger\'s details before paying.';

  @override
  String get paymentHeldHint =>
      'Your simulated payment is held by MarineGo. The boat owner does not receive it now: it is released only after the trip, once the owner and then you confirm it took place. If the trip is cancelled before departure, it is refunded to you in full.';

  @override
  String paymentAfterTripHint(String time) {
    return 'After the trip ends ($time), you can confirm it took place or report a problem.';
  }

  @override
  String get paymentAwaitingOwnerHint =>
      'Waiting for the boat owner to confirm the trip. If it did not take place as booked, report a problem: the payment then stays held for review.';

  @override
  String get paymentOwnerConfirmedHint =>
      'The boat owner confirmed the trip took place. Confirm too to release the payment, or report a problem if it did not happen as booked.';

  @override
  String get paymentDisputedHint =>
      'You reported a problem with this trip. The simulated payment stays held for review: it is neither released nor refunded automatically.';

  @override
  String get paymentReleasedHint =>
      'Released to the boat owner after both of you confirmed the trip (simulation).';

  @override
  String get paymentRefundedHint =>
      'The booking was cancelled before departure, so the simulated payment was refunded to you in full.';

  @override
  String get paymentCancelledHint =>
      'The booking was cancelled before payment, so nothing was held or refunded.';

  @override
  String get payNow => 'Pay now (simulation)';

  @override
  String get payConfirmTitle => 'Simulated payment';

  @override
  String payConfirmBody(String amount) {
    return 'This is a demo: no card is used and no money is charged. $amount will be marked as held by MarineGo until the trip is completed.';
  }

  @override
  String get payConfirm => 'Hold the payment';

  @override
  String get paymentHeldMessage =>
      'Payment held (simulation). Your booking is confirmed.';

  @override
  String get confirmTripCompleted => 'Confirm the trip took place';

  @override
  String get confirmTripTitle => 'Confirm the trip took place?';

  @override
  String get confirmTripBody =>
      'This releases the simulated payment to the boat owner. It cannot be undone.';

  @override
  String get confirmAndRelease => 'Confirm and release';

  @override
  String get paymentReleasedMessage =>
      'Thank you. The simulated payment was released to the boat owner.';

  @override
  String get reportProblem => 'Report a problem';

  @override
  String get disputeTitle => 'Report a problem with this trip';

  @override
  String get disputeHint =>
      'Tell us what went wrong. The payment stays held for review; it is not released or refunded automatically.';

  @override
  String get disputeLabel => 'What happened?';

  @override
  String get disputeSubmit => 'Send report';

  @override
  String get disputeSentMessage =>
      'Report sent. The payment stays held for review.';

  @override
  String get escrowActionFailed =>
      'The action could not be completed. Please try again.';

  @override
  String get escrowStateChanged =>
      'This booking changed in the meantime. Its current state is shown.';

  @override
  String get ownerEscrowNote =>
      'Simulation: customers\' payments are held by MarineGo, not paid to you. After a trip ends, confirm it took place; the payment is released only when the customer confirms too. You cannot release it yourself. Cancelling a paid booking refunds the customer in full.';

  @override
  String get ownerAwaitingCustomer =>
      'You confirmed the trip. The payment stays held until the customer confirms too.';

  @override
  String get ownerDisputed =>
      'The customer disputed this trip. The payment stays held for review.';

  @override
  String get ownerConfirmTrip => 'Confirm trip completed';

  @override
  String get ownerConfirmTripTitle => 'Confirm this trip took place?';

  @override
  String get ownerConfirmTripBody =>
      'The customer is then asked to confirm too. Only their confirmation releases the payment; you cannot release it yourself.';

  @override
  String get ownerTripConfirmedMessage =>
      'Trip confirmed. The payment stays held until the customer confirms.';

  @override
  String get ownerCancelBooking => 'Cancel booking';

  @override
  String get ownerCancelTitle => 'Cancel this customer\'s booking?';

  @override
  String get ownerCancelHint =>
      'The customer is told your reason and their seats are released. A held payment is refunded to them in full. This cannot be undone.';

  @override
  String get ownerCancelLabel => 'Reason for the customer';

  @override
  String get ownerBookingCancelledMessage =>
      'Booking cancelled. The customer was notified.';

  @override
  String get rateTrip => 'Rate this trip';

  @override
  String get rateTripHint => 'How was your trip? Choose 1 to 5 stars.';

  @override
  String get yourRating => 'Your rating';

  @override
  String starsOutOfFive(int count) {
    return '$count of 5 stars';
  }

  @override
  String get submitRating => 'Submit rating';

  @override
  String get ratingThanks => 'Thank you for rating this trip.';

  @override
  String get ratingFailed => 'Could not save your rating. Please try again.';

  @override
  String get operatorRatingLabel => 'Operator rating';

  @override
  String operatorRating(String average, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ratings',
      one: '1 rating',
    );
    return '$average · $_temp0';
  }

  @override
  String get operatorNoRatings => 'No ratings yet';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get markAllRead => 'Mark all as read';

  @override
  String get notificationsEmpty => 'No notifications yet';

  @override
  String get notificationsLoadFailed => 'Could not load your notifications.';

  @override
  String get unreadLabel => 'Unread';

  @override
  String notificationNewBooking(int id) {
    return 'New booking #$id';
  }

  @override
  String notificationBookingConfirmed(int id) {
    return 'Booking #$id is confirmed';
  }

  @override
  String notificationBookingCancelled(int id) {
    return 'Booking #$id was cancelled';
  }

  @override
  String notificationRatingRequest(int id) {
    return 'How was your trip? Rate booking #$id';
  }

  @override
  String get shareTrip => 'Share trip';

  @override
  String get tripLinkCopied => 'Trip link copied';

  @override
  String get sharedTripUnavailable => 'This trip is not available.';

  @override
  String notificationOwnerReason(String reason) {
    return 'The boat owner cancelled it. Reason: “$reason”';
  }

  @override
  String get notificationActionFailed =>
      'Could not update your notifications. Please try again.';
}
