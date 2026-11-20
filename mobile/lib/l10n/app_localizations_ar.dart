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
  String welcomeGreeting(String name) {
    return 'أهلاً، $name 👋';
  }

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

  @override
  String get account => 'الحساب';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get signInTitle => 'سجّل الدخول إلى MarineGo';

  @override
  String get createAccount => 'إنشاء حساب';

  @override
  String get createAccountTitle => 'أنشئ حسابك في MarineGo';

  @override
  String get noAccountPrompt => 'جديد في MarineGo؟ أنشئ حسابًا';

  @override
  String get haveAccountPrompt => 'لديك حساب؟ سجّل الدخول';

  @override
  String get emailLabel => 'البريد الإلكتروني';

  @override
  String get passwordLabel => 'كلمة المرور';

  @override
  String get confirmPasswordLabel => 'تأكيد كلمة المرور';

  @override
  String get showPassword => 'إظهار كلمة المرور';

  @override
  String get hidePassword => 'إخفاء كلمة المرور';

  @override
  String passwordPolicyHint(int min) {
    return '$min أحرف على الأقل، وتتضمن حرفًا ورقمًا.';
  }

  @override
  String get fullNameLabel => 'الاسم الكامل';

  @override
  String get businessNameLabel => 'اسم النشاط التجاري';

  @override
  String get accountTypeLabel => 'نوع الحساب';

  @override
  String get roleCustomer => 'عميل';

  @override
  String get roleBoatOwner => 'مالك قارب';

  @override
  String get roleAdministrator => 'مشرف';

  @override
  String get profileSetupTitle => 'أكمل ملفك الشخصي';

  @override
  String get profileSetupHint =>
      'اختر طريقة استخدامك لـ MarineGo. حسابات المشرفين يعيّنها فريق MarineGo فقط.';

  @override
  String get boatOwnerSetupHint =>
      'لا يمكن لحساب مالك القارب عرض رحلات إلا بعد اعتماد المشرف لوثائق الرحلة.';

  @override
  String get saveProfile => 'حفظ الملف الشخصي';

  @override
  String get profileSaveFailedNotice =>
      'تم إنشاء حسابك، لكن تعذّر حفظ بياناتك بعد. تحقق منها ثم أعد المحاولة.';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get useAnotherAccount => 'استخدام حساب آخر';

  @override
  String get refreshVerificationStatus => 'تحققت من بريدي – تحديث الحالة';

  @override
  String get resendVerificationEmail => 'إعادة إرسال رسالة التحقق';

  @override
  String verificationEmailSent(String email) {
    return 'أُرسلت رسالة التحقق إلى $email. تحقق من البريد الوارد ومجلد الرسائل غير المرغوب فيها. يمكنك طلب رسالة أخرى بعد دقيقة.';
  }

  @override
  String get emailStillNotVerified =>
      'لم يتم التحقق بعد. افتح الرابط في الرسالة التي أرسلناها إليك ثم حدّث الحالة مرة أخرى.';

  @override
  String get loadingAccount => 'جارٍ تحميل حسابك...';

  @override
  String get profileLoadFailed => 'تعذّر تحميل ملفك الشخصي';

  @override
  String get authNotConfigured => 'تسجيل الدخول غير متاح في هذا الإصدار';

  @override
  String get authNotConfiguredHint =>
      'لم يُفعَّل تسجيل الدخول في هذه النسخة. يمكنك مواصلة تصفح الرحلات.';

  @override
  String get sessionExpiredNotice =>
      'انتهت صلاحية جلستك. يرجى تسجيل الدخول مرة أخرى.';

  @override
  String get emailVerified => 'البريد الإلكتروني موثّق';

  @override
  String get emailNotVerified =>
      'لم يُوثَّق البريد الإلكتروني بعد. تحقق من بريدك للعثور على رابط التوثيق.';

  @override
  String get ownerAreaTitle => 'منطقة مالك القارب';

  @override
  String get operatorVerified =>
      'مشغّل موثّق: اعتمد المشرف رحلة واحدة على الأقل من رحلاتك.';

  @override
  String get operatorNotVerified =>
      'غير موثّق بعد: تظهر رحلاتك للعملاء فقط بعد اعتماد المشرف لوثائقها.';

  @override
  String get listingsApproved => 'معتمدة';

  @override
  String get listingsPendingReview => 'قيد المراجعة';

  @override
  String get listingsDraft => 'مسودات';

  @override
  String get listingsRejected => 'مرفوضة';

  @override
  String get ownerToolsComingSoon =>
      'ستُضاف إضافة الرحلات وإدارتها في إصدار لاحق.';

  @override
  String get adminAreaTitle => 'الإدارة';

  @override
  String get adminCustomers => 'العملاء';

  @override
  String get adminBoatOwners => 'ملاك القوارب';

  @override
  String get adminAdministrators => 'المشرفون';

  @override
  String get adminListingsPending => 'رحلات بانتظار المراجعة';

  @override
  String get adminDocumentsPending => 'وثائق بانتظار المراجعة';

  @override
  String get adminToolsComingSoon =>
      'ستُضاف أدوات مراجعة الوثائق في إصدار لاحق.';

  @override
  String get customerAreaHint => 'سيتوفر حجز الرحلات في إصدار لاحق.';

  @override
  String get sectionLoadFailed => 'تعذّر تحميل هذا القسم.';

  @override
  String get errorRequired => 'هذا الحقل مطلوب';

  @override
  String get errorInvalidEmail =>
      'أدخل بريدًا إلكترونيًا صحيحًا، مثل name@example.com';

  @override
  String get errorNameNeedsLetters => 'يجب أن يحتوي الاسم على حروف';

  @override
  String get errorInvalidName => 'يحتوي الاسم على رموز غير مسموح بها';

  @override
  String errorMinLength(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أدخل $count حرفًا على الأقل',
      few: 'أدخل $count أحرف على الأقل',
      two: 'أدخل حرفين على الأقل',
      one: 'أدخل حرفًا واحدًا على الأقل',
    );
    return '$_temp0';
  }

  @override
  String errorMaxLength(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'استخدم $count حرفًا كحد أقصى',
      few: 'استخدم $count أحرف كحد أقصى',
      two: 'استخدم حرفين كحد أقصى',
      one: 'استخدم حرفًا واحدًا كحد أقصى',
    );
    return '$_temp0';
  }

  @override
  String get errorPasswordNeedsLetterAndNumber =>
      'يجب أن تتضمن حرفًا واحدًا ورقمًا واحدًا على الأقل';

  @override
  String get errorPasswordMismatch => 'كلمتا المرور غير متطابقتين';

  @override
  String get authErrorInvalidEmail => 'عنوان البريد الإلكتروني غير صالح.';

  @override
  String get authErrorInvalidCredentials =>
      'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get authErrorEmailInUse =>
      'لا يمكن إنشاء حساب جديد بهذا البريد. إن كان بريدك، جرّب تسجيل الدخول.';

  @override
  String get authErrorWeakPassword => 'كلمة المرور ضعيفة. اختر كلمة مرور أقوى.';

  @override
  String get authErrorAccountDisabled =>
      'تم تعطيل هذا الحساب. تواصل مع دعم MarineGo.';

  @override
  String get authErrorTooManyAttempts =>
      'محاولات كثيرة. انتظر بضع دقائق ثم أعد المحاولة.';

  @override
  String get authErrorNetwork =>
      'لا يوجد اتصال. تحقق من اتصالك بالإنترنت ثم أعد المحاولة.';

  @override
  String get authErrorProfileExists =>
      'يوجد ملف شخصي مسجّل لهذا الحساب أو البريد الإلكتروني.';

  @override
  String get authErrorUnavailable => 'حدث خطأ ما. يرجى المحاولة لاحقًا.';
}
