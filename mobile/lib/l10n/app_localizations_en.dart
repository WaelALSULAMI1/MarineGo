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
}
