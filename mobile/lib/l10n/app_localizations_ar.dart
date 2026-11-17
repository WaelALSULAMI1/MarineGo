// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'MarineGo';

  @override
  String get homeTagline => 'اكتشف رحلات بحرية آمنة وموثوقة';

  @override
  String get searchHint => 'ابحث عن رحلة أو مرسى...';

  @override
  String get categoryAll => 'الكل';

  @override
  String get categoryLeisure => 'نزهة';

  @override
  String get categoryFishing => 'صيد';

  @override
  String get categoryDiving => 'غوص';

  @override
  String get categoryWaterSports => 'رياضات مائية';

  @override
  String get categorySeaTransport => 'نقل بحري';

  @override
  String get loadingTrips => 'جارٍ تحميل الرحلات...';

  @override
  String get tripsLoadFailed => 'تعذّر تحميل الرحلات';

  @override
  String get tripsLoadFailedHint => 'تحقق من الاتصال بالخادم ثم أعد المحاولة.';

  @override
  String get tripLoadFailed => 'تعذّر تحميل تفاصيل الرحلة';

  @override
  String get noTripsAvailable => 'لا توجد رحلات متاحة حاليًا';

  @override
  String get noTripsAvailableHint => 'ستظهر الرحلات هنا بعد اعتمادها.';

  @override
  String get showcaseBadge => 'عرض توضيحي';

  @override
  String get showcaseNotice =>
      'الرحلات المعروضة محتوى توضيحي لأغراض العرض، وليست عروضًا حقيقية ولا يمكن حجزها.';

  @override
  String get showcaseTripNotice =>
      'هذه رحلة توضيحية لأغراض العرض فقط، ولا يمكن حجزها.';

  @override
  String tripsFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count رحلة',
      few: '$count رحلات',
      two: 'رحلتان',
      one: 'رحلة واحدة',
      zero: 'لا توجد رحلات',
    );
    return '$_temp0';
  }

  @override
  String get noTripsFound => 'لا توجد رحلات مطابقة لبحثك.';

  @override
  String get clearFilters => 'مسح عوامل التصفية';

  @override
  String priceSar(String price) {
    return '$price ر.س';
  }

  @override
  String passengers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count راكب',
      many: '$count راكبًا',
      few: '$count ركاب',
      two: 'راكبان',
      one: 'راكب واحد',
    );
    return '$_temp0';
  }

  @override
  String hours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ساعة',
      few: '$count ساعات',
      two: 'ساعتان',
      one: 'ساعة واحدة',
    );
    return '$_temp0';
  }

  @override
  String minutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count دقيقة',
      few: '$count دقائق',
      two: 'دقيقتان',
      one: 'دقيقة واحدة',
    );
    return '$_temp0';
  }

  @override
  String hoursAndMinutes(String hours, String minutes) {
    return '$hours و$minutes';
  }

  @override
  String get timeAm => 'ص';

  @override
  String get timePm => 'م';

  @override
  String timeRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get priceLabel => 'السعر';

  @override
  String get capacityLabel => 'السعة';

  @override
  String get startTimeLabel => 'وقت الانطلاق';

  @override
  String get endTimeLabel => 'وقت العودة';

  @override
  String get durationLabel => 'المدة';

  @override
  String get operatorLabel => 'المشغّل';

  @override
  String get scheduleNote =>
      'مواعيد نموذجية بتوقيت السعودية (UTC+3)، وليست مواعيد متاحة للحجز.';

  @override
  String get aboutTrip => 'عن الرحلة';

  @override
  String get weatherTitle => 'مساعد الطقس الذكي';

  @override
  String get comingSoon => 'قريبًا';

  @override
  String get weatherPlaceholder =>
      'ستظهر هنا توصيات الطقس البحري قبل كل رحلة. لا تُعرض بيانات طقس مباشرة في هذا الإصدار.';

  @override
  String get bookingUnavailable => 'الحجز غير متاح بعد';

  @override
  String get bookingUnavailableHint =>
      'سيُضاف الحجز الإلكتروني والدفع المضمون في إصدار لاحق.';

  @override
  String get locationTitle => 'موقع المرسى';

  @override
  String get openInGoogleMaps => 'فتح في خرائط Google';

  @override
  String get locationLinkUnavailable => 'رابط الموقع غير متوفر.';

  @override
  String get mapOpenFailed => 'تعذّر فتح خرائط Google.';

  @override
  String get serverChecking => 'جارٍ التحقق من الاتصال بالخادم...';

  @override
  String get serverConnected => 'الخادم متصل';

  @override
  String get serverUnavailable => 'تعذّر الاتصال بالخادم';

  @override
  String get serverUnavailableHint => 'تأكد من تشغيل الخادم ثم أعد المحاولة.';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get switchLanguage => 'EN';

  @override
  String get switchLanguageTooltip => 'التبديل إلى الإنجليزية';

  @override
  String get imageUnavailable => 'الصورة غير متاحة';
}
