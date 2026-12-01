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
  String get adminListingsPending => 'Listings awaiting review';

  @override
  String get adminDocumentsPending => 'Documents awaiting review';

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
  String get statusPendingReview => 'Pending review';

  @override
  String get statusApproved => 'Approved';

  @override
  String get statusRejected => 'Rejected';

  @override
  String get statusArchived => 'Archived';

  @override
  String get statusDraftHint =>
      'Only you can see this draft. Submit it for review when it is ready.';

  @override
  String get statusPendingReviewHint =>
      'A MarineGo administrator will review this listing. Customers cannot see it yet. Withdraw it if you need to make changes.';

  @override
  String get statusApprovedHint =>
      'Approved by a MarineGo administrator and visible to customers. Approved listings cannot be edited; archive it to remove it from the app.';

  @override
  String get statusRejectedHint =>
      'An administrator did not approve this listing. Update it, then submit it again.';

  @override
  String get statusArchivedHint =>
      'Archived listings are hidden from customers. Restore it as a draft to use it again; it will need a new review.';

  @override
  String get listingStatusTitle => 'Listing status';

  @override
  String get listingIncompleteNotice =>
      'This listing is missing details customers need. Edit it before submitting it for review.';

  @override
  String get showcaseReadOnly =>
      'Showcase listings are demonstration content and cannot be changed.';

  @override
  String lastUpdated(String date) {
    return 'Last updated $date';
  }

  @override
  String get englishVersion => 'English version';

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
  String get titleEnLabel => 'English title (optional)';

  @override
  String get tripTypeLabel => 'Trip type';

  @override
  String get descriptionLabel => 'Description';

  @override
  String get descriptionHelper =>
      'What customers will do and what is included.';

  @override
  String get descriptionEnLabel => 'English description (optional)';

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
  String get marinaEnLabel => 'Marina name in English (optional)';

  @override
  String get mapsUrlLabel => 'Google Maps link (optional)';

  @override
  String get mapsUrlHelper =>
      'Share link starting with https://maps.app.goo.gl/';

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
  String get actionSubmit => 'Submit for review';

  @override
  String get actionWithdraw => 'Withdraw from review';

  @override
  String get actionArchive => 'Archive';

  @override
  String get actionRestore => 'Restore as draft';

  @override
  String get actionDelete => 'Delete draft';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirmSubmitTitle => 'Submit for review?';

  @override
  String get confirmSubmitBody =>
      'A MarineGo administrator will review the listing. You cannot edit it during the review unless you withdraw it.';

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
  String get listingSubmitted => 'Listing submitted for review.';

  @override
  String get listingWithdrawn => 'Listing moved back to drafts.';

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
  String get errorMapsUrl =>
      'Use a Google Maps share link starting with https://maps.app.goo.gl/';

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
  String get listSeparator => ', ';

  @override
  String get documentsTitle => 'Documents';

  @override
  String get documentsReviewNote =>
      'MarineGo administrators review these documents manually. This is not an official government verification.';

  @override
  String documentsFormatsHint(int maxMb) {
    return 'PDF, JPEG or PNG files up to $maxMb MB. All four documents are needed before submitting for review.';
  }

  @override
  String get documentsLockedNotice =>
      'Documents can only be changed while the listing is a draft or rejected. Withdraw it from review, or restore it as a draft, to change them.';

  @override
  String get documentsLoadFailed => 'Could not load the documents.';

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
  String get documentUpload => 'Upload';

  @override
  String get documentReplace => 'Replace';

  @override
  String get documentView => 'View';

  @override
  String get documentDownload => 'Download';

  @override
  String get documentDelete => 'Delete';

  @override
  String get documentExpiryLabel => 'Expiry date on the document (optional)';

  @override
  String get documentChooseExpiry => 'Choose date';

  @override
  String get documentReplaceNote =>
      'The new file replaces the current one and will be reviewed again.';

  @override
  String documentExpires(String date) {
    return 'Expires $date';
  }

  @override
  String documentUploadedOn(String date) {
    return 'Uploaded $date';
  }

  @override
  String get documentUploaded => 'Document uploaded.';

  @override
  String get documentReplaced =>
      'Document replaced. It will be reviewed again.';

  @override
  String get documentDeleted => 'Document deleted.';

  @override
  String get documentSaved => 'Document saved.';

  @override
  String get confirmDocumentDeleteTitle => 'Delete this document?';

  @override
  String confirmDocumentDeleteBody(String type) {
    return 'The uploaded file for \"$type\" will be deleted permanently.';
  }

  @override
  String missingDocumentsNotice(String documents) {
    return 'Upload these documents before submitting for review: $documents.';
  }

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
  String get rejectionReasonTitle => 'Reason given by the administrator';

  @override
  String previousReviewFeedback(String date) {
    return 'Feedback from the review on $date';
  }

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
  String get chartTitle => 'Listings by status';

  @override
  String get chartHint =>
      'Select a status to filter the review queue. Select it again to show all.';

  @override
  String get chartTotal => 'Total listings';

  @override
  String get chartEmpty => 'No listings have been submitted yet.';

  @override
  String chartPercent(int value) {
    return '$value%';
  }

  @override
  String get chartShowAll => 'Show all';

  @override
  String chartSemantics(int pending, int approved, int rejected, int total) {
    return 'Listings by status: $pending awaiting review, $approved published, $rejected rejected, out of $total.';
  }

  @override
  String get metricOwnersHint => 'Registered boat owner accounts';

  @override
  String get metricCustomersHint => 'Registered customer accounts';

  @override
  String get filtersTitle => 'Filter requests';

  @override
  String get overviewTitle => 'Overview';

  @override
  String get overviewHint => 'Select a number to filter the queue.';

  @override
  String get summaryLoadFailed => 'Could not load the overview.';

  @override
  String get reviewDisclaimer =>
      'Automatic checks cover only the file format and dates. Approval is an administrative decision by MarineGo, not a government verification.';

  @override
  String get adminCountPending => 'Requests awaiting review';

  @override
  String get adminCountApproved => 'Published listings';

  @override
  String get adminCountRejected => 'Rejected listings';

  @override
  String get adminCountDocuments => 'Documents awaiting a decision';

  @override
  String get metricDocumentsHint =>
      'Uploaded by owners and not yet approved or rejected';

  @override
  String get metricApprovedHint => 'Approved and visible to customers';

  @override
  String get metricRejectedHint => 'Returned to owners for changes';

  @override
  String get reviewQueueTitle => 'Review queue';

  @override
  String queueResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count requests',
      one: '1 request',
      zero: 'No requests',
    );
    return '$_temp0';
  }

  @override
  String get filterListingStatus => 'Request status';

  @override
  String get filterDocuments => 'Documents';

  @override
  String get filterAwaitingReview => 'Awaiting a decision';

  @override
  String get filterRejectedDocuments => 'Rejected';

  @override
  String get filterIncomplete => 'Missing';

  @override
  String get filterAllApproved => 'All approved';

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
  String get queueAllCaughtUp => 'You\'re all caught up';

  @override
  String get queueAllCaughtUpHint =>
      'New requests appear here as soon as owners submit them.';

  @override
  String get reviewRequest => 'Review request';

  @override
  String get viewRequest => 'View details';

  @override
  String queueDocsApproved(int approved, int total) {
    return 'Documents approved: $approved of $total';
  }

  @override
  String queueDocsPending(int count) {
    return '$count awaiting';
  }

  @override
  String queueDocsRejected(int count) {
    return '$count rejected';
  }

  @override
  String queueDocsMissing(int count) {
    return '$count missing';
  }

  @override
  String submittedOn(String date) {
    return 'Submitted $date';
  }

  @override
  String reviewedOn(String date) {
    return 'Reviewed $date';
  }

  @override
  String get loadingReview => 'Loading the request…';

  @override
  String get reviewLoadFailed => 'Could not load this request';

  @override
  String get operatorTitle => 'Operator';

  @override
  String get ownerNameLabel => 'Owner';

  @override
  String get contactNumberLabel => 'Contact number';

  @override
  String get tripDetailsTitle => 'Trip details';

  @override
  String get requiredDocumentsTitle => 'Required documents';

  @override
  String get requiredDocumentsHint =>
      'Open each document and check it, then approve it or reject it with a reason.';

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
  String get optionalNoteLabel => 'Note for the owner (optional)';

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
  String get decisionTitle => 'Final decision';

  @override
  String get decisionReady =>
      'All documents are approved. You can approve and publish this listing.';

  @override
  String get decisionBlockedTitle => 'Before you can approve';

  @override
  String get approveListing => 'Approve and publish';

  @override
  String get rejectListing => 'Reject request';

  @override
  String get confirmApproveListingTitle => 'Approve and publish this listing?';

  @override
  String get confirmApproveListingBody =>
      'Customers will see it in the app. All required documents are administratively approved.';

  @override
  String get rejectListingTitle => 'Reject this request';

  @override
  String get rejectionReasonLabel => 'Reason shown to the owner';

  @override
  String get listingApprovedMessage =>
      'Request approved. The trip is now published.';

  @override
  String get listingRejectedMessage =>
      'Request rejected. The owner can update it and submit it again.';

  @override
  String get blockerNotPending =>
      'Only requests waiting for review can be decided.';

  @override
  String get blockerDocumentsMissing =>
      'Some required documents have not been uploaded.';

  @override
  String get blockerDocumentsNotApproved => 'Approve every document first.';

  @override
  String get blockerDocumentsFailedChecks =>
      'Some documents failed the file or date checks.';

  @override
  String get lastReviewTitle => 'Latest decision';

  @override
  String get historyTitle => 'Review history';

  @override
  String get historyEmpty => 'No decisions have been made yet.';

  @override
  String get historyWholeListing => 'Whole listing';

  @override
  String historyUpload(String document, String date) {
    return '$document (upload of $date)';
  }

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
      'No payment is taken now. Your seats are held as a pending booking; passenger details and payment will be requested in a later step.';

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
      'Your seats are reserved. Passenger details and payment will be requested later; nothing has been charged.';

  @override
  String get bookingStatusConfirmedHint => 'Your booking is confirmed.';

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
      'Your seats will be released for other customers. This cannot be undone.';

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
      'Upcoming departures and their passengers. Only you can see this list; cancelled bookings are not shown.';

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
}
