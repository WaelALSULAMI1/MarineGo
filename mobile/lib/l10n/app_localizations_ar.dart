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
  String get weatherExperimental =>
      'تقييم تجريبي بالذكاء الاصطناعي، وليس ضمانًا للسلامة البحرية. اتبع دائمًا تعليمات القبطان وتحذيرات الطقس الرسمية.';

  @override
  String weatherForTrip(String day, String from, String to) {
    return 'توقعات $day، $from – $to';
  }

  @override
  String get weatherLoading => 'جارٍ التحقق من توقعات الطقس البحري…';

  @override
  String get weatherWritingRecommendation =>
      'جارٍ كتابة توصية الذكاء الاصطناعي…';

  @override
  String get weatherLoadFailed => 'تعذّر تحميل تقييم الطقس.';

  @override
  String get weatherRiskLower => 'خطورة منخفضة';

  @override
  String get weatherRiskCaution => 'حذر';

  @override
  String get weatherRiskHigh => 'خطورة عالية';

  @override
  String get weatherRiskUnknown => 'الخطورة غير معروفة';

  @override
  String get weatherTemperature => 'الحرارة';

  @override
  String get weatherWind => 'الرياح';

  @override
  String get weatherWaves => 'الأمواج';

  @override
  String get weatherGusts => 'الهبّات';

  @override
  String get weatherRain => 'الأمطار';

  @override
  String weatherCelsius(String value) {
    return '$value °م';
  }

  @override
  String weatherKmh(String value) {
    return '$value كم/س';
  }

  @override
  String weatherMetres(String value) {
    return '$value م';
  }

  @override
  String weatherMillimetres(String value) {
    return '$value ملم';
  }

  @override
  String get weatherAdviceLower =>
      'لا يُظهر تقييم الذكاء الاصطناعي ما يدعو إلى قلق خاص في هذه التوقعات. قد تتغير الظروف، لذا اتبع تعليمات القبطان على متن القارب.';

  @override
  String get weatherAdviceCaution =>
      'ينصح تقييم الذكاء الاصطناعي بالحذر في هذه التوقعات. راجع قيم سرعة الرياح وارتفاع الموج لكل ساعة، واتبع تعليمات القبطان على متن القارب.';

  @override
  String get weatherAdviceHigh =>
      'يوصي تقييم الذكاء الاصطناعي بتأجيل الرحلة أو مراجعة موعد الانطلاق مع القبطان.';

  @override
  String get weatherAdviceUnknown =>
      'لا تتوفر معلومات كافية لتقييم خطورة هذه الرحلة. أكّد موعد الانطلاق مع القبطان.';

  @override
  String get weatherLocationUnavailable => 'لا تتوفر توقعات طقس لهذا المرسى.';

  @override
  String get weatherForecastUnavailable =>
      'لا تصل التوقعات إلى هذا التاريخ بعد. تغطي التوقعات نحو 7 أيام قادمة.';

  @override
  String get weatherServiceUnavailable =>
      'تعذّر الوصول إلى خدمة الطقس. حاول مرة أخرى لاحقًا.';

  @override
  String get weatherInsufficientData =>
      'توقعات الرياح أو الأمواج ناقصة لجزء من الرحلة، لذا لا يمكن تقييم الخطورة.';

  @override
  String get weatherAiUnavailable =>
      'تقييم الذكاء الاصطناعي غير متاح حاليًا، لذا لا يظهر مستوى الخطورة.';

  @override
  String get weatherStale => 'تعذّر الوصول إلى مزود الطقس؛ هذه توقعات أقدم.';

  @override
  String get weatherDetails => 'التوقعات بالساعة والمصدر';

  @override
  String get weatherHourLabel => 'الساعة';

  @override
  String weatherApproximate(String place) {
    return 'التوقعات لـ $place، أقرب نقطة مرجعية. قد تختلف الظروف في مرساك.';
  }

  @override
  String weatherForecastPoint(String place) {
    return 'التوقعات لمنطقة $place.';
  }

  @override
  String weatherRetrieved(String time) {
    return 'حُدّثت $time';
  }

  @override
  String weatherModel(String model) {
    return 'نموذج الذكاء الاصطناعي: $model';
  }

  @override
  String get bookingUnavailable => 'غير متاحة للحجز';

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
  String get businessNameLabel => 'النشاط التجاري';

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
  String get operatorVerified => 'مالك موثّق: تحققت MarineGo من هويتك الوطنية.';

  @override
  String get operatorNotVerified =>
      'غير موثّق بعد: افتح «توثيقي» وارفع هويتك الوطنية قبل نشر الرحلات.';

  @override
  String get listingsDraft => 'مسودات';

  @override
  String get listingsArchived => 'مؤرشفة';

  @override
  String get listingsTotal => 'كل الإعلانات';

  @override
  String get openOwnerDashboard => 'إدارة إعلاناتي';

  @override
  String get adminAreaTitle => 'الإدارة';

  @override
  String get adminCustomers => 'العملاء';

  @override
  String get adminBoatOwners => 'ملاك القوارب';

  @override
  String get adminAdministrators => 'المشرفون';

  @override
  String get customerAreaHint => 'تجد رحلاتك في صفحة حجوزاتي.';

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

  @override
  String get ownerDashboardTitle => 'لوحة مالك القارب';

  @override
  String get ownerOnlyTitle => 'هذه الصفحة لمالكي القوارب';

  @override
  String get ownerOnlyHint =>
      'سجّل الدخول بحساب مالك قارب لإدارة إعلانات الرحلات.';

  @override
  String get backToTrips => 'العودة إلى الرحلات';

  @override
  String get myListings => 'إعلاناتي';

  @override
  String get newListing => 'إعلان جديد';

  @override
  String get loadingListings => 'جارٍ تحميل إعلاناتك...';

  @override
  String get listingsLoadFailed => 'تعذّر تحميل إعلاناتك';

  @override
  String get noListingsYet => 'لا توجد لديك إعلانات بعد';

  @override
  String get noListingsYetHint =>
      'أنشئ أول إعلان لرحلتك. يبقى مسودة خاصة بك حتى ترسله للمراجعة.';

  @override
  String get createFirstListing => 'إنشاء إعلان';

  @override
  String get statusDraft => 'مسودة';

  @override
  String get statusArchived => 'مؤرشف';

  @override
  String get statusDraftHint =>
      'هذه المسودة مرئية لك فقط. انشرها عندما تكون جاهزة.';

  @override
  String get statusPublished => 'منشورة';

  @override
  String get statusSuspended => 'موقوفة';

  @override
  String get statusPublishedHint => 'يستطيع العملاء رؤية هذه الرحلة وحجزها.';

  @override
  String get statusSuspendedHint =>
      'أوقفت MarineGo هذه الرحلة. لا يمكن للعملاء رؤيتها أو حجزها، وتبقى الحجوزات الحالية.';

  @override
  String get listingsPublished => 'منشورة';

  @override
  String get listingsSuspended => 'موقوفة';

  @override
  String get statusArchivedHint =>
      'الإعلانات المؤرشفة مخفية عن العملاء. استعده كمسودة لاستخدامه مرة أخرى، وسيحتاج إلى مراجعة جديدة.';

  @override
  String get listingStatusTitle => 'حالة الإعلان';

  @override
  String get listingIncompleteNotice =>
      'قبل النشر، أكمل التفاصيل واختر قاربًا وقبطانًا موثّقين. ويجب أن يكون حسابك موثّقًا أيضًا.';

  @override
  String get listingHiddenNotice =>
      'لا يستطيع العملاء رؤية هذه الرحلة أو حجزها حتى يُوثَّق حسابك وقاربك وقبطانك من جديد. تبقى الحجوزات الحالية.';

  @override
  String get showcaseReadOnly =>
      'الإعلانات التوضيحية محتوى للعرض فقط ولا يمكن تعديلها.';

  @override
  String lastUpdated(String date) {
    return 'آخر تحديث $date';
  }

  @override
  String get boatDetailsTitle => 'عن القارب';

  @override
  String get scheduleNotSet => 'غير محدد';

  @override
  String get bookingShared => 'مقاعد مشتركة';

  @override
  String get bookingFullCharter => 'حجز القارب كاملًا';

  @override
  String get bookingSharedHint =>
      'يحجز العملاء مقاعد فردية، والسعر للشخص الواحد.';

  @override
  String get bookingFullCharterHint =>
      'يحجز عميل واحد القارب كاملًا، والسعر للرحلة كاملة.';

  @override
  String get pricePerPerson => 'للشخص';

  @override
  String get pricePerTrip => 'للقارب كاملًا';

  @override
  String priceWithUnit(String price, String unit) {
    return '$price $unit';
  }

  @override
  String get createListingTitle => 'إعلان رحلة جديد';

  @override
  String get editListingTitle => 'تعديل الإعلان';

  @override
  String get draftSaveNote =>
      'يُحفظ الإعلان كمسودة خاصة بك. لا يراه العملاء إلا بعد إرساله للمراجعة واعتماده من المشرف.';

  @override
  String get sectionBasics => 'معلومات الرحلة';

  @override
  String get sectionBoatPricing => 'القارب والسعر والسعة';

  @override
  String get sectionMarinaSchedule => 'المرسى والمواعيد';

  @override
  String get sectionCoverPhoto => 'صورة الغلاف';

  @override
  String get listingTitleLabel => 'عنوان الرحلة';

  @override
  String get tripTypeLabel => 'نوع الرحلة';

  @override
  String get descriptionLabel => 'الوصف';

  @override
  String get descriptionHelper => 'ماذا سيفعل العملاء وما الذي تشمله الرحلة.';

  @override
  String get bookingTypeLabel => 'طريقة البيع';

  @override
  String get priceFieldLabel => 'السعر (ر.س)';

  @override
  String get capacityFieldLabel => 'عدد الركاب الأقصى';

  @override
  String get boatDetailsLabel => 'تفاصيل القارب (اختياري)';

  @override
  String get boatDetailsHelper =>
      'مثل نوع القارب وطوله والمرافق ومعدات السلامة على متنه.';

  @override
  String get marinaLabel => 'مرسى الانطلاق';

  @override
  String get marinaHelper =>
      'اختر من المراسي المعتمدة في MarineGo. يحدد المرسى أيضًا منطقة الطقس.';

  @override
  String get marinasLoadFailed => 'تعذّر تحميل المراسي.';

  @override
  String get mapsUrlLabel => 'رابط خرائط Google';

  @override
  String get departureTimeLabel => 'الانطلاق';

  @override
  String get returnTimeLabel => 'العودة';

  @override
  String get chooseTime => 'اختر';

  @override
  String get scheduleHelper =>
      'الموعد اليومي المعتاد بتوقيت السعودية (UTC+3) مع العودة في اليوم نفسه. يُختار تاريخ الرحلة عند الحجز.';

  @override
  String get coverPhotoNote =>
      'هذه صور توضيحية عامة ولا تُظهر قاربك. ستُضاف إمكانية رفع صورك الخاصة لاحقًا.';

  @override
  String get noCoverPhoto => 'بدون صورة';

  @override
  String coverPhotoNumber(int number) {
    return 'الصورة $number';
  }

  @override
  String get saveDraft => 'حفظ المسودة';

  @override
  String get saveChanges => 'حفظ التغييرات';

  @override
  String get listingSaved => 'حُفظ الإعلان كمسودة.';

  @override
  String get formHasErrors =>
      'بعض الحقول تحتاج إلى مراجعة. راجع الرسائل أعلاه.';

  @override
  String get actionEdit => 'تعديل';

  @override
  String get actionPublish => 'نشر';

  @override
  String get actionUnpublish => 'إلغاء النشر';

  @override
  String get actionArchive => 'أرشفة';

  @override
  String get actionRestore => 'استعادة كمسودة';

  @override
  String get actionDelete => 'حذف المسودة';

  @override
  String get cancel => 'إلغاء';

  @override
  String get confirmPublishTitle => 'نشر هذه الرحلة؟';

  @override
  String get confirmPublishBody =>
      'يمكن للعملاء رؤيتها وحجزها فورًا. تبقى متاحة للحجز ما دام حسابك وقاربك وقبطانك موثّقين.';

  @override
  String get confirmArchiveTitle => 'أرشفة هذا الإعلان؟';

  @override
  String get confirmArchiveBody =>
      'لن يراه العملاء بعد الآن. يمكنك استعادته لاحقًا كمسودة، وسيحتاج إلى مراجعة جديدة.';

  @override
  String get confirmDeleteTitle => 'حذف هذه المسودة؟';

  @override
  String get confirmDeleteBody =>
      'ستُحذف المسودة نهائيًا ولا يمكن التراجع عن ذلك.';

  @override
  String get listingPublished => 'نُشرت الرحلة.';

  @override
  String get listingUnpublished => 'أُعيدت الرحلة إلى المسودات.';

  @override
  String get listingArchived => 'أُرشف الإعلان.';

  @override
  String get listingRestored => 'استُعيد الإعلان كمسودة.';

  @override
  String get listingDeleted => 'حُذفت المسودة.';

  @override
  String get listingNotFound => 'هذا الإعلان لم يعد موجودًا.';

  @override
  String get listingActionConflict =>
      'هذا الإجراء غير متاح لحالة الإعلان الحالية. تم تحديث الإعلان.';

  @override
  String get listingHasBookings =>
      'لهذا الإعلان حجوزات ولا يمكن حذفه. أرشفه بدلًا من ذلك.';

  @override
  String get listingRejectedByServer =>
      'لم يقبل الخادم بعض القيم. راجع النموذج ثم أعد المحاولة.';

  @override
  String get errorTextNeedsLetters => 'يجب أن يحتوي على حروف';

  @override
  String get errorInvalidCharacters => 'يحتوي على رموز غير مسموح بها';

  @override
  String get errorPriceInvalid =>
      'أدخل سعرًا أكبر من 0، بخانتين عشريتين كحد أقصى';

  @override
  String errorPriceTooHigh(int max) {
    return 'لا يمكن أن يزيد السعر على $max ر.س';
  }

  @override
  String get errorCapacityInvalid =>
      'أدخل عددًا صحيحًا من الركاب، واحدًا على الأقل';

  @override
  String errorCapacityTooHigh(int max) {
    return 'لا يمكن أن تزيد السعة على $max راكب';
  }

  @override
  String get errorEndBeforeStart =>
      'يجب أن يكون وقت العودة بعد وقت الانطلاق في اليوم نفسه';

  @override
  String errorDurationTooShort(int minutes) {
    return 'يجب ألا تقل مدة الرحلة عن $minutes دقيقة';
  }

  @override
  String errorDurationTooLong(int hours) {
    return 'يجب ألا تزيد مدة الرحلة على $hours ساعة';
  }

  @override
  String get documentOwnerId => 'هوية المالك (الهوية الوطنية أو الإقامة)';

  @override
  String get documentCaptainLicense => 'رخصة القبطان';

  @override
  String get documentBoatLicense => 'رخصة القارب';

  @override
  String get documentBoatRegistration => 'تسجيل القارب';

  @override
  String get documentStatusFormatInvalid => 'صيغة غير صالحة – استبدله';

  @override
  String get documentStatusPendingReview => 'بانتظار المراجعة';

  @override
  String get documentStatusApproved => 'قبله المشرف';

  @override
  String get documentStatusRejected => 'لم يُقبل – استبدله';

  @override
  String get documentNotUploaded => 'لم يُرفع';

  @override
  String get documentView => 'عرض';

  @override
  String get documentDownload => 'تنزيل';

  @override
  String documentUploadedOn(String date) {
    return 'رُفع في $date';
  }

  @override
  String get documentSaved => 'حُفظ المستند.';

  @override
  String get documentErrorEmpty => 'الملف فارغ.';

  @override
  String documentErrorTooLarge(int maxMb) {
    return 'الملف كبير جدًا. الحد الأقصى $maxMb م.ب.';
  }

  @override
  String get documentErrorUnsupported => 'يمكن رفع ملفات PDF وJPEG وPNG فقط.';

  @override
  String get documentErrorContentMismatch =>
      'الملف تالف أو ليس ملف PDF أو JPEG أو PNG حقيقيًا.';

  @override
  String get documentErrorStorage =>
      'تعذّر حفظ المستند حاليًا. يرجى المحاولة لاحقًا.';

  @override
  String get documentNotFound => 'هذا المستند لم يعد متاحًا.';

  @override
  String get documentPreviewUnavailable =>
      'لا يمكن عرض هذه الصورة هنا. نزّلها لفتحها.';

  @override
  String fileSizeKb(int size) {
    return '$size ك.ب';
  }

  @override
  String fileSizeMb(String size) {
    return '$size م.ب';
  }

  @override
  String documentReviewNote(String note) {
    return 'ملاحظة المشرف: $note';
  }

  @override
  String get moderationNoteTitle => 'أوقفتها إدارة MarineGo';

  @override
  String get adminOnlyTitle => 'هذه الصفحة للمشرفين';

  @override
  String get adminOnlyHint => 'سجّل الدخول بحساب مشرف لمراجعة الإعلانات.';

  @override
  String get adminDashboardTitle => 'لوحة المراجعة';

  @override
  String get openReviewDashboard => 'فتح لوحة المراجعة';

  @override
  String get adminConsoleLabel => 'لوحة الإدارة';

  @override
  String get navBrowseTrips => 'تصفّح الرحلات';

  @override
  String adminWelcome(String name) {
    return 'مرحبًا، $name';
  }

  @override
  String get adminSubtitleDefault => 'إليك ما يحتاج إلى متابعتك اليوم.';

  @override
  String get priorityTitle => 'طلبات تحتاج مراجعتك';

  @override
  String get startReviewing => 'ابدأ المراجعة';

  @override
  String nextRequest(String title) {
    return 'التالي: $title';
  }

  @override
  String get heroAllClear => 'لا توجد طلبات بانتظار مراجعتك الآن.';

  @override
  String get pendingLoadFailed => 'تعذّر تحميل الطلبات المنتظرة.';

  @override
  String get summaryLoadFailed => 'تعذّر تحميل النظرة العامة.';

  @override
  String get reviewDisclaimer =>
      'الفحوصات التلقائية تتحقق من صيغة الملف وتواريخه فقط، والاعتماد قرار إداري من MarineGo وليس تحققًا حكوميًا.';

  @override
  String get adminCountPending => 'طلبات بانتظار المراجعة';

  @override
  String get loadingQueue => 'جارٍ تحميل الطلبات…';

  @override
  String get queueLoadFailed => 'تعذّر تحميل الطلبات. حاول مرة أخرى.';

  @override
  String get queueEmpty => 'لا توجد طلبات تطابق هذه التصفية';

  @override
  String get queueEmptyHint => 'جرّب حالة أخرى أو اعرض جميع الطلبات.';

  @override
  String submittedOn(String date) {
    return 'أُرسل في $date';
  }

  @override
  String get loadingReview => 'جارٍ تحميل الطلب…';

  @override
  String get reviewLoadFailed => 'تعذّر تحميل هذا الطلب';

  @override
  String get ownerNameLabel => 'المالك';

  @override
  String get contactNumberLabel => 'رقم التواصل';

  @override
  String get tripDetailsTitle => 'تفاصيل الرحلة';

  @override
  String get adminDocPending => 'بانتظار المراجعة';

  @override
  String get adminDocApproved => 'معتمد إداريًا';

  @override
  String get adminDocRejected => 'مرفوض — بانتظار تصحيح المالك';

  @override
  String get adminDocFormatInvalid => 'ملف غير صالح — بانتظار تصحيح المالك';

  @override
  String get formatChecksPassed => 'اجتاز الفحص التلقائي للملف';

  @override
  String get formatChecksWarning => 'اجتاز فحص الملف مع ملاحظات';

  @override
  String get formatChecksFailed => 'لم يجتز الفحص التلقائي للملف';

  @override
  String get checkFileStored => 'الملف محفوظ';

  @override
  String get checkFileMissing => 'الملف مفقود — يجب أن يرفعه المالك مرة أخرى';

  @override
  String get checkTypeMatches => 'المحتوى يطابق نوع الملف';

  @override
  String get checkTypeMismatch =>
      'المحتوى لا يطابق نوع الملف — قد يكون الملف تالفًا';

  @override
  String get checkSizeOk => 'الحجم ضمن الحد المسموح';

  @override
  String get checkSizeMismatch => 'الحجم لا يطابق الملف المرفوع';

  @override
  String get expiryNotProvided =>
      'لم يُدخل تاريخ انتهاء — تحقّق منه في الوثيقة نفسها';

  @override
  String get expiryRequired => 'تاريخ الانتهاء مطلوب لهذه الوثيقة';

  @override
  String expiryValid(String date) {
    return 'سارية حتى $date';
  }

  @override
  String expiryExpiringSoon(String date) {
    return 'تنتهي قريبًا: $date';
  }

  @override
  String expiryExpired(String date) {
    return 'انتهت في $date';
  }

  @override
  String reviewedByOn(String name, String date) {
    return 'راجعها $name في $date';
  }

  @override
  String get actionApprove => 'اعتماد';

  @override
  String get actionReject => 'رفض';

  @override
  String get confirmDocumentApproveTitle => 'اعتماد هذا المستند؟';

  @override
  String confirmDocumentApproveBody(String document) {
    return 'سيُعتمد «$document» إداريًا. لا يُعد هذا تحققًا حكوميًا.';
  }

  @override
  String rejectDocumentTitle(String document) {
    return 'رفض «$document»';
  }

  @override
  String get rejectionNoteLabel => 'ما الذي يجب تصحيحه؟';

  @override
  String get rejectionDialogHint =>
      'ستظهر هذه الملاحظة للمالك ليتمكن من التصحيح.';

  @override
  String get rejectionNoteRequired =>
      'يرجى توضيح سبب الرفض في 5 أحرف على الأقل.';

  @override
  String get documentApprovedMessage => 'تم اعتماد المستند.';

  @override
  String get documentRejectedMessage =>
      'تم رفض المستند، وستظهر ملاحظتك للمالك.';

  @override
  String get historyTitle => 'سجل المراجعة';

  @override
  String get historyEmpty => 'لم تُتخذ أي قرارات بعد.';

  @override
  String get decisionApproved => 'معتمد';

  @override
  String get decisionRejected => 'مرفوض';

  @override
  String get reviewChanged =>
      'تغيّر هذا العنصر منذ فتحه. أُعيد تحميله؛ يرجى مراجعته مرة أخرى.';

  @override
  String get reviewNotAvailable => 'هذا الطلب لم يعد بانتظار المراجعة.';

  @override
  String get reviewFileMissing =>
      'ملف المستند مفقود. ارفض المستند ليرفعه المالك مرة أخرى.';

  @override
  String get reviewFileDamaged => 'الملف المحفوظ تالف ولا يمكن فتحه.';

  @override
  String get filtersButton => 'التصفية';

  @override
  String get filterSheetTitle => 'تصفية الرحلات';

  @override
  String get filterMarina => 'المرسى';

  @override
  String get filterAnyMarina => 'كل المراسي';

  @override
  String get filterBookingType => 'نوع الحجز';

  @override
  String get filterPrice => 'السعر (ر.س)';

  @override
  String get filterPriceNote =>
      'سعر الرحلات المشتركة للشخص الواحد، وسعر التأجير الكامل للقارب كاملًا.';

  @override
  String get filterMinCapacity => 'أقل عدد من الركاب';

  @override
  String get filterAnyCapacity => 'أي عدد';

  @override
  String get filterApply => 'عرض النتائج';

  @override
  String get filterReset => 'إعادة الضبط';

  @override
  String get clearAllFilters => 'مسح الكل';

  @override
  String get removeFilter => 'إزالة عامل التصفية';

  @override
  String chipPriceRange(String min, String max) {
    return '$min–$max ر.س';
  }

  @override
  String chipMinCapacity(int count) {
    return '$count+ ركاب';
  }

  @override
  String chipSearch(String query) {
    return '«$query»';
  }

  @override
  String get filterOptionsFailed =>
      'تعذّر تحميل خيارات التصفية. حاول مرة أخرى.';

  @override
  String get myBookings => 'حجوزاتي';

  @override
  String get bookTitle => 'احجز هذه الرحلة';

  @override
  String get departureDateLabel => 'تاريخ الرحلة';

  @override
  String get changeDate => 'تغيير التاريخ';

  @override
  String get seatsLabel => 'عدد المقاعد';

  @override
  String get partySizeLabel => 'عدد أفراد المجموعة';

  @override
  String get seatsHint => 'السعر للشخص الواحد.';

  @override
  String partySizeHint(int capacity) {
    return 'سعر واحد للقارب كاملًا، لما يصل إلى $capacity راكبًا.';
  }

  @override
  String get fewerSeats => 'أقل';

  @override
  String get moreSeats => 'أكثر';

  @override
  String seatsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مقعد متبقٍ',
      many: '$count مقعدًا متبقيًا',
      few: '$count مقاعد متبقية',
      two: 'مقعدان متبقيان',
      one: 'مقعد واحد متبقٍ',
      zero: 'لا توجد مقاعد متبقية',
    );
    return '$_temp0';
  }

  @override
  String get boatAvailable => 'القارب متاح بالكامل في هذا التاريخ.';

  @override
  String get departureSoldOut => 'نفدت المقاعد في هذا التاريخ.';

  @override
  String get departureNotEnoughSeats => 'المقاعد المتبقية لا تكفي لهذا العدد.';

  @override
  String get departureChartered => 'القارب محجوز بالكامل في هذا التاريخ.';

  @override
  String get departureHasPassengers =>
      'توجد مقاعد محجوزة في هذا التاريخ، لذا لا يمكن تأجير القارب كاملًا.';

  @override
  String get tryAnotherDate => 'جرّب تاريخًا آخر.';

  @override
  String priceTimesSeats(String price, int count) {
    return '$price × $count';
  }

  @override
  String get priceWholeBoat => 'القارب كاملًا';

  @override
  String get totalLabel => 'الإجمالي';

  @override
  String get continueBooking => 'متابعة';

  @override
  String get signInToBook => 'سجّل الدخول للحجز';

  @override
  String get signInToBookHint => 'ستعود إلى هذه الرحلة بعد تسجيل الدخول.';

  @override
  String get customersOnlyBooking => 'الحجز متاح لحسابات العملاء فقط.';

  @override
  String get tripNotBookable => 'هذه الرحلة غير متاحة للحجز.';

  @override
  String get availabilityLoadFailed => 'تعذّر التحقق من المقاعد المتاحة.';

  @override
  String get saudiTimeNote => 'جميع الأوقات بتوقيت السعودية.';

  @override
  String get availabilityRecheckNote =>
      'يُتحقق من المقاعد مرة أخرى عند تأكيد الحجز.';

  @override
  String get confirmBookingTitle => 'مراجعة الحجز';

  @override
  String get confirmBookingButton => 'تأكيد الحجز';

  @override
  String get bookingSubmitting => 'جارٍ الحجز…';

  @override
  String get bookingNoPaymentNote =>
      'لن يُخصم أي مبلغ الآن. ستُحجز مقاعدك كحجز قيد الانتظار، وبعد إضافة بيانات الركاب تدفع دفعًا تجريبيًا (محاكاة) يحتجزه MarineGo حتى تكتمل الرحلة.';

  @override
  String get bookingFailed => 'تعذّر إتمام الحجز.';

  @override
  String get bookingNetworkError =>
      'تعذّر الاتصال بـ MarineGo. حاول مرة أخرى، ولن يتكرر الحجز إذا كان قد حُفظ بالفعل.';

  @override
  String get departureNoLongerAvailable => 'لم يعد هذا الموعد متاحًا';

  @override
  String get chooseAnotherDate => 'اختر تاريخًا آخر';

  @override
  String get bookingCreatedTitle => 'تم استلام حجزك';

  @override
  String get bookingCreatedBody => 'تم حجز مقاعدك، ولم يُخصم أي مبلغ.';

  @override
  String get bookingDetailsTitle => 'تفاصيل الحجز';

  @override
  String bookingNumber(int id) {
    return 'حجز رقم $id';
  }

  @override
  String get bookingStatusPending => 'قيد الانتظار';

  @override
  String get bookingStatusConfirmed => 'مؤكد';

  @override
  String get bookingStatusCancelled => 'ملغى';

  @override
  String get bookingStatusCompleted => 'مكتمل';

  @override
  String get bookingStatusPendingHint =>
      'مقاعدك محجوزة. أضف بيانات جميع الركاب ثم أكمل الدفع التجريبي لتأكيد الحجز، ولم يُخصم أي مبلغ.';

  @override
  String get bookingStatusConfirmedHint =>
      'حجزك مؤكد، والمبلغ التجريبي محتجَز.';

  @override
  String get bookingStatusCancelledHint =>
      'أُلغي هذا الحجز وأُتيحت مقاعده لعملاء آخرين.';

  @override
  String get bookingStatusCompletedHint => 'انتهت هذه الرحلة.';

  @override
  String get cancelBooking => 'إلغاء الحجز';

  @override
  String get confirmCancelTitle => 'إلغاء هذا الحجز؟';

  @override
  String get confirmCancelBody =>
      'ستُتاح مقاعدك لعملاء آخرين ويُسترد أي مبلغ تجريبي محتجَز كاملًا، ولا يمكن التراجع عن ذلك.';

  @override
  String get keepBooking => 'الإبقاء على الحجز';

  @override
  String get bookingCancelledMessage => 'تم إلغاء الحجز.';

  @override
  String get cancelFailed => 'تعذّر إلغاء الحجز.';

  @override
  String get cannotCancelAnymore => 'لم يعد بالإمكان إلغاء هذا الحجز.';

  @override
  String get loadingBookings => 'جارٍ تحميل حجوزاتك…';

  @override
  String get bookingsLoadFailed => 'تعذّر تحميل حجوزاتك.';

  @override
  String get bookingLoadFailed => 'تعذّر تحميل هذا الحجز.';

  @override
  String get myBookingsEmpty => 'لا توجد حجوزات بعد';

  @override
  String get myBookingsEmptyHint => 'تصفّح الرحلات واحجز رحلتك البحرية الأولى.';

  @override
  String get browseTrips => 'تصفّح الرحلات';

  @override
  String get upcomingBookings => 'القادمة';

  @override
  String get pastBookings => 'السابقة والملغاة';

  @override
  String get viewMyBookings => 'عرض حجوزاتي';

  @override
  String bookedOn(String date) {
    return 'حُجز في $date';
  }

  @override
  String cancelledOn(String date) {
    return 'أُلغي في $date';
  }

  @override
  String get priceNotRecorded => 'غير مسجّل';

  @override
  String get customerOnlyTitle => 'هذه الصفحة للعملاء';

  @override
  String get customerOnlyHint => 'سجّل الدخول بحساب عميل لعرض الحجوزات.';

  @override
  String get passengerDetailsTitle => 'بيانات الركاب';

  @override
  String get addPassengerDetails => 'أضف بيانات الركاب';

  @override
  String get editPassengerDetails => 'تعديل بيانات الركاب';

  @override
  String get viewPassengerDetails => 'عرض بيانات الركاب';

  @override
  String passengersProgress(int submitted, int total) {
    return 'البيانات المضافة: $submitted من $total';
  }

  @override
  String passengersRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'باقي بيانات $count راكب',
      many: 'باقي بيانات $count راكبًا',
      few: 'باقي بيانات $count ركاب',
      two: 'باقي بيانات راكبين',
      one: 'باقي بيانات راكب واحد',
      zero: 'اكتملت بيانات جميع الركاب',
    );
    return '$_temp0';
  }

  @override
  String get passengersNeededHint =>
      'أضف بيانات جميع المسافرين قبل موعد الرحلة، ويمكنك حفظ جزء منها الآن وإكمال البقية لاحقًا.';

  @override
  String get yourDetailsTitle => 'بياناتك';

  @override
  String sharedPassengersIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أدخل بيانات كل مسافر على المقاعد التي حجزتها.',
      many: 'أدخل بيانات كل مسافر على الـ$count مقعدًا التي حجزتها.',
      few: 'أدخل بيانات كل مسافر على المقاعد الـ$count التي حجزتها.',
      two: 'أدخل بيانات المسافرَين على المقعدين اللذين حجزتهما.',
      one: 'أدخل بيانات المسافر على هذا المقعد.',
    );
    return '$_temp0';
  }

  @override
  String get groupPassengersTitle => 'أفراد مجموعتك';

  @override
  String charterPassengersIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أضف بيانات أفراد مجموعتك، بحد أقصى $count شخص.',
      many: 'أضف بيانات أفراد مجموعتك، بحد أقصى $count شخصًا.',
      few: 'أضف بيانات أفراد مجموعتك، بحد أقصى $count أشخاص.',
      two: 'أضف بيانات أفراد مجموعتك، بحد أقصى شخصين.',
      one: 'أضف بيانات المسافر في هذه الرحلة الخاصة.',
    );
    return '$_temp0';
  }

  @override
  String passengerNumber(int number) {
    return 'الراكب $number';
  }

  @override
  String get passengerNameLabel => 'الاسم الكامل';

  @override
  String get demoIdLabel => 'رقم الهوية (تجريبي)';

  @override
  String get demoIdHint => 'مثال: DEMO482913';

  @override
  String get demoIdNotice =>
      'هذه نسخة تجريبية: استخدم رقمًا وهميًا يبدأ بـ DEMO، ولا تُدخل رقم هوية أو إقامة أو جواز سفر حقيقيًا.';

  @override
  String get passengerPrivacyNote =>
      'لا يطّلع على هذه البيانات إلا أنت وصاحب القارب، ويرى صاحب القارب الأسماء وآخر 4 خانات فقط من رقم الهوية.';

  @override
  String get errorDemoIdNumber =>
      'استخدم رقمًا تجريبيًا: DEMO متبوعًا بحروف أو أرقام';

  @override
  String get errorDuplicateIdNumber => 'يجب أن يكون لكل راكب رقم هوية مختلف';

  @override
  String get addPassenger => 'إضافة راكب';

  @override
  String removePassenger(int number) {
    return 'حذف الراكب $number';
  }

  @override
  String clearPassenger(int number) {
    return 'مسح بيانات الراكب $number';
  }

  @override
  String get savePassengers => 'حفظ البيانات';

  @override
  String get passengersSaved => 'تم حفظ بيانات الركاب';

  @override
  String get passengersSaveFailed =>
      'تعذّر حفظ البيانات. تحقّق من اتصالك وحاول مرة أخرى.';

  @override
  String get passengersCheckDetails =>
      'بعض البيانات تحتاج إلى تصحيح. راجع الحقول المظللة.';

  @override
  String get passengersOutdated =>
      'تم تعديل البيانات من جهاز آخر، فحمّلنا أحدث نسخة. راجعها واحفظ من جديد.';

  @override
  String get passengersLocked =>
      'لم يعد بالإمكان تعديل بيانات الركاب لهذا الحجز.';

  @override
  String get passengersLoadFailed => 'تعذّر تحميل بيانات الركاب';

  @override
  String get loadingPassengers => 'جارٍ تحميل بيانات الركاب…';

  @override
  String get noPassengersAdded => 'لم تُضف بيانات أي راكب.';

  @override
  String get unsavedChanges => 'تعديلات غير محفوظة';

  @override
  String get discardChangesTitle => 'الخروج دون حفظ؟';

  @override
  String get discardChangesBody => 'لم تُحفظ بيانات الركاب التي أدخلتها.';

  @override
  String get keepEditing => 'متابعة التعديل';

  @override
  String get discardChanges => 'خروج';

  @override
  String get passengerListTitle => 'قائمة الركاب';

  @override
  String get viewPassengerList => 'عرض قائمة الركاب';

  @override
  String get passengerListHint => 'اطّلع على المسافرين في رحلاتك القادمة.';

  @override
  String get manifestIntro =>
      'الرحلات القادمة، والرحلات السابقة التي تنتظر تأكيد إتمامها، مع ركابها. هذه القائمة تظهر لك وحدك، ولا تشمل الحجوزات الملغاة.';

  @override
  String get manifestEmptyTitle => 'لا توجد حجوزات قادمة بعد';

  @override
  String get manifestEmptyBody =>
      'سيظهر الركاب هنا بعد أن يحجز العملاء هذه الرحلة.';

  @override
  String get manifestLoadFailed => 'تعذّر تحميل قائمة الركاب';

  @override
  String get loadingManifest => 'جارٍ تحميل قائمة الركاب…';

  @override
  String manifestDepartureSummary(int reserved, int submitted) {
    return 'المحجوز: $reserved · البيانات المستلمة: $submitted';
  }

  @override
  String manifestMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'لم تُضف بيانات $count راكب بعد',
      many: 'لم تُضف بيانات $count راكبًا بعد',
      few: 'لم تُضف بيانات $count ركاب بعد',
      two: 'لم تُضف بيانات راكبين بعد',
      one: 'لم تُضف بيانات راكب واحد بعد',
    );
    return '$_temp0';
  }

  @override
  String idEndingWith(String last4) {
    return 'هوية تنتهي بـ $last4';
  }

  @override
  String get detailsComplete => 'البيانات مكتملة';

  @override
  String get detailsIncomplete => 'البيانات غير مكتملة';

  @override
  String get actionRevoke => 'إلغاء الاعتماد';

  @override
  String get actionSuspend => 'إيقاف';

  @override
  String get addBoat => 'إضافة قارب';

  @override
  String get addCaptain => 'إضافة قبطان';

  @override
  String get adminSectionOverview => 'نظرة عامة';

  @override
  String get adminSectionRequests => 'طلبات التوثيق';

  @override
  String get adminSectionOwners => 'ملاك القوارب';

  @override
  String get adminSectionBoats => 'القوارب المسجلة';

  @override
  String get adminSectionTrips => 'إدارة الرحلات';

  @override
  String get alreadySuspended => 'موقوف مسبقًا بسبب آخر. أعد تفعيله أولًا.';

  @override
  String get amenitiesHelper =>
      'اختر ما يتوفر على متن القارب. يرى العملاء هذه القائمة ولا تغيّر السعر.';

  @override
  String get amenitiesPriceNote =>
      'متوفر على متن القارب حسب وصف المشغّل، وليست قائمة بإضافات مشمولة في السعر.';

  @override
  String get amenitiesTitle => 'على متن القارب';

  @override
  String get amenityMeals => 'وجبات';

  @override
  String get amenityDrinks => 'مشروبات';

  @override
  String get amenitySnacks => 'وجبات خفيفة';

  @override
  String get amenityFishingEquipment => 'معدات صيد';

  @override
  String get amenitySnorkelingEquipment => 'معدات غطس سطحي';

  @override
  String get amenityShadedSeating => 'جلسات مظللة';

  @override
  String get amenityToilet => 'دورة مياه';

  @override
  String get amenityAudioSystem => 'نظام صوتي';

  @override
  String get anotherCaptain => 'قبطان آخر';

  @override
  String get archiveFleetBody =>
      'سيُخفى من قوائمك ولن يمكن اختياره لرحلات جديدة. تبقى وثائقه وسجلّه محفوظة.';

  @override
  String get archivedMessage => 'تمت الأرشفة.';

  @override
  String get blockerOwnerNotVerified => 'لم يتم توثيق هويتك بعد.';

  @override
  String get blockerOwnerSuspended => 'حسابك موقوف من MarineGo.';

  @override
  String get blockerBoatMissing => 'اختر قاربًا لهذه الرحلة.';

  @override
  String get blockerBoatNotVerified => 'القارب المختار غير موثّق بعد.';

  @override
  String get blockerCapacityExceedsBoat => 'سعة الرحلة أكبر من سعة القارب.';

  @override
  String get blockerCaptainMissing => 'اختر قبطانًا لهذه الرحلة.';

  @override
  String get blockerCaptainNotVerified =>
      'رخصة القبطان المختار غير موثّقة بعد.';

  @override
  String get blockerMarinaMissing => 'اختر المرسى.';

  @override
  String get blockerDetailsIncomplete => 'بعض تفاصيل الرحلة ناقصة.';

  @override
  String get blockersTitle => 'قبل أن يمكن نشر هذه الرحلة';

  @override
  String get boatAddedMessage =>
      'تمت إضافة القارب. ارفع رخصته واستمارة تسجيله.';

  @override
  String get boatApprovedMessage => 'تم اعتماد بيانات القارب.';

  @override
  String get boatRejectedMessage => 'تم رفض بيانات القارب.';

  @override
  String get boatSavedMessage => 'تم حفظ القارب.';

  @override
  String get boatDetailsWaiting =>
      'اسم القارب أو رقم تسجيله أو سعته بانتظار قرارك.';

  @override
  String get boatDetailsWaitingOwner =>
      'بيانات القارب بانتظار مراجعة MarineGo.';

  @override
  String get boatEditReviewHint =>
      'تغيير الاسم أو رقم التسجيل أو السعة يعيد القارب إلى المراجعة.';

  @override
  String get boatLabel => 'القارب';

  @override
  String get boatNameLabel => 'اسم القارب';

  @override
  String get boatsEmpty => 'لا توجد قوارب مسجلة';

  @override
  String get boatsTitle => 'القوارب';

  @override
  String get captainAddedMessage => 'تمت إضافة القبطان. ارفع رخصة القبطان.';

  @override
  String get captainLabel => 'القبطان';

  @override
  String get captainLicenseHint => 'يمكن نشر الرحلة بعد توثيق رخصة القبطان.';

  @override
  String get captainsTitle => 'القباطنة';

  @override
  String get chooseDate => 'اختر التاريخ';

  @override
  String get clearDate => 'مسح التاريخ';

  @override
  String get confirmBoatApproveTitle => 'اعتماد بيانات القارب؟';

  @override
  String get confirmRestoreBody =>
      'سيعود نشطًا. تظهر الرحلات فقط عند استيفاء جميع متطلباتها.';

  @override
  String get decisionRevoked => 'أُلغي الاعتماد';

  @override
  String get decisionSuspended => 'موقوف';

  @override
  String get decisionRestored => 'أُعيد التفعيل';

  @override
  String get documentRenewal => 'تجديد';

  @override
  String get documentRevokedMessage => 'تم إلغاء الاعتماد.';

  @override
  String get documentSentForReview => 'تم الرفع. ستراجعه MarineGo.';

  @override
  String get documentStatusRevoked => 'أُلغي الاعتماد';

  @override
  String get documentStatusSuperseded => 'استُبدل بنسخة أحدث';

  @override
  String get documentUpload => 'رفع';

  @override
  String get documentWithdrawnMessage => 'تم سحب الملف المرفوع.';

  @override
  String get editBoat => 'تعديل القارب';

  @override
  String get errorRegistrationInvalid =>
      'استخدم من 3 إلى 50 حرفًا أو رقمًا أو مسافة أو \'-\' أو \'/\'.';

  @override
  String get expiryDateOptional =>
      'تاريخ الانتهاء المدوّن في الوثيقة (اختياري)';

  @override
  String get fleetDuplicate => 'سبق أن سجّلت هذا.';

  @override
  String get fleetInUse =>
      'تستخدمه رحلة منشورة. ألغِ نشر تلك الرحلة أو أرشفها أولًا.';

  @override
  String get fleetLoadFailed => 'تعذّر تحميل قواربك وقباطنتك.';

  @override
  String get fleetNotFound =>
      'لم يعد هذا القارب أو القبطان موجودًا. أعد تحميل الصفحة.';

  @override
  String get historyOwner => 'حساب المالك';

  @override
  String get iAmTheCaptain => 'أنا القبطان';

  @override
  String get identityTitle => 'الهوية الوطنية';

  @override
  String get legacyDocumentsTitle => 'وثائق سابقة';

  @override
  String get legacyDocumentsHint =>
      'رُفعت لهذه الرحلة قبل نظام توثيق الملاك، وتُحفظ للسجل فقط.';

  @override
  String get listingSuspendedMessage =>
      'تم إيقاف الرحلة. لم يعد بإمكان العملاء رؤيتها أو حجزها.';

  @override
  String get listingRestoredMessage => 'أُعيد تفعيل الرحلة ونشرها.';

  @override
  String get loadingVerification => 'جارٍ تحميل التوثيق…';

  @override
  String get metricVerifiedOwners => 'ملاك موثّقون';

  @override
  String get metricSuspendedOwners => 'ملاك موقوفون';

  @override
  String get metricRegisteredBoats => 'قوارب مسجلة';

  @override
  String get metricBoatsAwaiting => 'قوارب بانتظار الاعتماد';

  @override
  String get metricPublishedTrips => 'رحلات منشورة';

  @override
  String get metricSuspendedTrips => 'رحلات موقوفة';

  @override
  String get moderationNotPublished => 'يمكن إيقاف الرحلات المنشورة فقط.';

  @override
  String get moderationPanelTitle => 'الإشراف';

  @override
  String get moderationTitle => 'الإشراف على الرحلة';

  @override
  String get noAmenities => 'لم يُختر شيء';

  @override
  String get noBoatsYet => 'لا توجد قوارب بعد.';

  @override
  String get noCaptainsYet => 'لا يوجد قباطنة بعد.';

  @override
  String get noDocumentYet => 'لم تُرفع أي وثيقة بعد.';

  @override
  String get notChosen => 'لم يُختر';

  @override
  String get openOwner => 'فتح المالك';

  @override
  String get openVerification => 'توثيقي';

  @override
  String get ownerReviewTitle => 'مالك القارب';

  @override
  String get ownerStatusUnverifiedHint =>
      'ارفع هويتك الوطنية للبدء، وستراجعها MarineGo يدويًا.';

  @override
  String get ownerStatusPendingHint => 'هويتك الوطنية بانتظار مراجعة MarineGo.';

  @override
  String get ownerStatusVerifiedHint =>
      'هويتك موثّقة لدى MarineGo. هذا تحقق خاص بـ MarineGo وليس شهادة حكومية.';

  @override
  String get ownerStatusExpiredHint =>
      'انتهت صلاحية هويتك الوطنية. ارفع نسخة مجددة.';

  @override
  String get ownerStatusRejectedHint =>
      'لم تُقبل هويتك الوطنية. اطّلع على السبب أدناه وارفع نسخة جديدة.';

  @override
  String get ownerStatusSuspendedHint =>
      'أوقفت MarineGo حسابك، ولا يمكن حجز رحلاتك.';

  @override
  String get ownersEmpty => 'لا يوجد ملاك قوارب';

  @override
  String get publishBlockedNotice =>
      'حُفظت الرحلة كمسودة ولكن لا يمكن نشرها بعد. اطّلع على ما ينقص أدناه.';

  @override
  String get publishHint =>
      'النشر يجعل الرحلة ظاهرة وقابلة للحجز فورًا، ويمكن لـ MarineGo إيقاف الرحلات المخالفة.';

  @override
  String get publishListing => 'نشر';

  @override
  String get registerFleetAction => 'تسجيل القوارب والقباطنة';

  @override
  String get registrationNumberLabel => 'رقم التسجيل';

  @override
  String get renewDocument => 'رفع نسخة مجددة';

  @override
  String get renewalWaitingHint =>
      'يوجد تجديد بانتظار المراجعة، وتبقى النسخة المعتمدة سارية خلال ذلك.';

  @override
  String get replaceWaitingDocument => 'استبدال الملف المنتظر';

  @override
  String get requestOwnerIdentity => 'الهوية الوطنية';

  @override
  String get requestCaptainLicense => 'رخصة قبطان';

  @override
  String get requestBoat => 'بيانات القارب';

  @override
  String get requestBoatDocument => 'وثيقة القارب';

  @override
  String get requestsEmpty => 'لا توجد طلبات توثيق';

  @override
  String get requestsEmptyHint => 'ستظهر هنا الملفات الجديدة وتسجيلات القوارب.';

  @override
  String get restoreBlocked =>
      'لا يمكن إعادة تفعيل الرحلة حتى يُعاد توثيق مالكها وقاربها وقبطانها.';

  @override
  String get restoreBoat => 'إعادة تفعيل القارب';

  @override
  String get restoreListing => 'إعادة تفعيل الرحلة';

  @override
  String get restoreListingTitle => 'إعادة تفعيل هذه الرحلة؟';

  @override
  String get restoreListingBody => 'ستُنشر مجددًا ويمكن للعملاء حجزها.';

  @override
  String get restoreOwner => 'إعادة تفعيل المالك';

  @override
  String get restoredMessage => 'تمت إعادة التفعيل.';

  @override
  String get reviewChecksFailed =>
      'الملف لا يجتاز فحوص الملف والتاريخ، لذا لا يمكن اعتماده.';

  @override
  String get revokeDialogHint =>
      'يرى المالك هذا السبب، وتتوقف إمكانية حجز الرحلات المعتمدة على هذه الوثيقة.';

  @override
  String get saveAction => 'حفظ';

  @override
  String get scheduleLabel => 'المواعيد';

  @override
  String get singleLanguageHelper =>
      'اكتب بالعربية أو الإنجليزية أو كليهما، وسيراه العملاء كما كتبته.';

  @override
  String get suspendBoat => 'إيقاف القارب';

  @override
  String get suspendDialogHint =>
      'يرى المالك هذا السبب. لا يُحذف شيء ويمكنك إعادة التفعيل لاحقًا.';

  @override
  String get suspendListing => 'إيقاف الرحلة';

  @override
  String get suspendListingTitle => 'إيقاف هذه الرحلة؟';

  @override
  String get suspendListingHint =>
      'لن يتمكن العملاء من رؤيتها أو حجزها، وتبقى الحجوزات الحالية. يرى المالك هذا السبب.';

  @override
  String get suspendOwner => 'إيقاف المالك';

  @override
  String get suspendedMessage => 'تم الإيقاف.';

  @override
  String get suspensionReasonLabel => 'سبب الإيقاف';

  @override
  String get tabTripDetails => 'تفاصيل الرحلة';

  @override
  String get tabAmenities => 'المرافق';

  @override
  String get tabReviewPublish => 'المراجعة والنشر';

  @override
  String get tripsEmpty => 'لا توجد رحلات';

  @override
  String get uploadReviewHint =>
      'تراجع MarineGo كل ملف يدويًا، وتبقى النسخة المعتمدة سارية حتى اعتماد الجديدة.';

  @override
  String get verificationCardHint =>
      'وثّق هويتك وقواربك وقباطنتك لنشر الرحلات.';

  @override
  String get verificationLoadFailed => 'تعذّر تحميل التوثيق.';

  @override
  String get verificationRequirements =>
      'لنشر رحلة تحتاج هوية وطنية موثّقة وقاربًا موثّقًا (الرخصة والاستمارة) وقبطانًا برخصة موثّقة.';

  @override
  String get verificationTitle => 'توثيقي';

  @override
  String get verificationUnverified => 'غير موثّق';

  @override
  String get verificationPending => 'بانتظار المراجعة';

  @override
  String get verificationVerified => 'موثّق';

  @override
  String get verificationExpired => 'منتهي';

  @override
  String get verificationRejected => 'مرفوض';

  @override
  String get verificationSuspended => 'موقوف';

  @override
  String get verificationIncomplete => 'غير مكتمل';

  @override
  String get withdrawDocument => 'سحب';

  @override
  String get withdrawDocumentTitle => 'سحب هذا الملف؟';

  @override
  String get withdrawDocumentBody =>
      'سيُحذف الملف المنتظر للمراجعة، وتبقى النسخة المعتمدة سارية.';

  @override
  String amenitiesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنصرًا',
      few: '$count عناصر',
      two: 'عنصران',
      one: 'عنصر واحد',
    );
    return '$_temp0';
  }

  @override
  String archiveBoatTitle(String name) {
    return 'أرشفة $name؟';
  }

  @override
  String archiveCaptainTitle(String name) {
    return 'أرشفة $name؟';
  }

  @override
  String captainIsOwner(String name) {
    return '$name (أنت)';
  }

  @override
  String confirmBoatApproveBody(String name) {
    return 'اعتماد اسم $name ورقم تسجيله وسعته؟ يصبح القارب موثّقًا بعد اعتماد رخصته واستمارته أيضًا.';
  }

  @override
  String confirmRestoreTitle(String name) {
    return 'إعادة تفعيل $name؟';
  }

  @override
  String documentExpiresOn(String date) {
    return 'ينتهي $date';
  }

  @override
  String historyBoat(String name) {
    return 'القارب $name';
  }

  @override
  String historyListing(int id) {
    return 'الرحلة رقم $id';
  }

  @override
  String ownerCounts(int boats, int captains, int trips) {
    return 'القوارب: $boats · القباطنة: $captains · الرحلات المنشورة: $trips';
  }

  @override
  String publishedOn(String date) {
    return 'نُشرت $date';
  }

  @override
  String rejectBoatTitle(String name) {
    return 'رفض بيانات $name؟';
  }

  @override
  String revokeDocumentTitle(String document) {
    return 'إلغاء اعتماد $document؟';
  }

  @override
  String suspendTitle(String name) {
    return 'إيقاف $name؟';
  }

  @override
  String suspensionNote(String note) {
    return 'موقوف: $note';
  }

  @override
  String verificationStatusLine(String status) {
    return 'التوثيق: $status';
  }

  @override
  String waitingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count طلبًا بالانتظار',
      few: '$count طلبات بالانتظار',
      two: 'طلبان بالانتظار',
      one: 'طلب واحد بالانتظار',
    );
    return '$_temp0';
  }

  @override
  String get demoSimulation => 'عرض تجريبي · محاكاة';

  @override
  String get paymentProtectionTitle => 'حماية الدفع';

  @override
  String paymentAmountLabel(String amount) {
    return 'المبلغ: $amount';
  }

  @override
  String get paymentStatusPending => 'بانتظار الدفع';

  @override
  String get paymentStatusHeld => 'محتجَز لدى MarineGo';

  @override
  String get paymentStatusReleased => 'حُوِّل إلى صاحب القارب';

  @override
  String get paymentStatusRefunded => 'مُسترَد';

  @override
  String get paymentStatusCancelled => 'لم يُخصم شيء';

  @override
  String get paymentPendingHint =>
      'محاكاة: لا يُخصم أي مبلغ. بعد إضافة بيانات جميع الركاب، ادفع لتأكيد حجزك. يحتجز MarineGo المبلغ حينها ولا يُحوَّل إلى صاحب القارب.';

  @override
  String get paymentNeedsPassengers => 'أضف بيانات جميع الركاب قبل الدفع.';

  @override
  String get paymentHeldHint =>
      'يحتجز MarineGo مبلغك التجريبي، ولا يحصل عليه صاحب القارب الآن: يُحوَّل إليه فقط بعد الرحلة، عندما يؤكد صاحب القارب ثم تؤكد أنت أنها تمت. وإذا أُلغيت الرحلة قبل موعد انطلاقها يُسترد إليك المبلغ كاملًا.';

  @override
  String paymentAfterTripHint(String time) {
    return 'بعد انتهاء الرحلة ($time) يمكنك تأكيد أنها تمت أو الإبلاغ عن مشكلة.';
  }

  @override
  String get paymentAwaitingOwnerHint =>
      'بانتظار تأكيد صاحب القارب أن الرحلة تمت. إن لم تتم كما حُجزت فأبلغ عن مشكلة، ويبقى المبلغ محتجَزًا للمراجعة.';

  @override
  String get paymentOwnerConfirmedHint =>
      'أكد صاحب القارب أن الرحلة تمت. أكّد أنت أيضًا ليُحوَّل المبلغ، أو أبلغ عن مشكلة إن لم تتم كما حُجزت.';

  @override
  String get paymentDisputedHint =>
      'أبلغتَ عن مشكلة في هذه الرحلة. يبقى المبلغ التجريبي محتجَزًا للمراجعة، فلا يُحوَّل ولا يُسترد تلقائيًا.';

  @override
  String get paymentReleasedHint =>
      'حُوِّل المبلغ إلى صاحب القارب بعد أن أكدتما كلاكما إتمام الرحلة (محاكاة).';

  @override
  String get paymentRefundedHint =>
      'أُلغي الحجز قبل موعد الانطلاق، فاسترددت المبلغ التجريبي كاملًا.';

  @override
  String get paymentCancelledHint =>
      'أُلغي الحجز قبل الدفع، فلم يُحتجز أي مبلغ ولم يُسترد شيء.';

  @override
  String get payNow => 'ادفع الآن (محاكاة)';

  @override
  String get payConfirmTitle => 'دفع تجريبي';

  @override
  String payConfirmBody(String amount) {
    return 'هذا عرض تجريبي: لا تُستخدم أي بطاقة ولا يُخصم أي مبلغ. سيُسجَّل $amount محتجَزًا لدى MarineGo حتى تكتمل الرحلة.';
  }

  @override
  String get payConfirm => 'احتجاز المبلغ';

  @override
  String get paymentHeldMessage => 'احتُجز المبلغ (محاكاة)، وتأكد حجزك.';

  @override
  String get confirmTripCompleted => 'تأكيد أن الرحلة تمت';

  @override
  String get confirmTripTitle => 'تأكيد أن الرحلة تمت؟';

  @override
  String get confirmTripBody =>
      'سيُحوَّل المبلغ التجريبي إلى صاحب القارب، ولا يمكن التراجع عن ذلك.';

  @override
  String get confirmAndRelease => 'تأكيد وتحويل المبلغ';

  @override
  String get paymentReleasedMessage =>
      'شكرًا لك. حُوِّل المبلغ التجريبي إلى صاحب القارب.';

  @override
  String get reportProblem => 'الإبلاغ عن مشكلة';

  @override
  String get disputeTitle => 'الإبلاغ عن مشكلة في هذه الرحلة';

  @override
  String get disputeHint =>
      'أخبرنا بما حدث. يبقى المبلغ محتجَزًا للمراجعة، فلا يُحوَّل ولا يُسترد تلقائيًا.';

  @override
  String get disputeLabel => 'ماذا حدث؟';

  @override
  String get disputeSubmit => 'إرسال البلاغ';

  @override
  String get disputeSentMessage =>
      'أُرسل البلاغ، ويبقى المبلغ محتجَزًا للمراجعة.';

  @override
  String get escrowActionFailed =>
      'تعذّر إتمام الإجراء. يرجى المحاولة مرة أخرى.';

  @override
  String get escrowStateChanged =>
      'تغيّر هذا الحجز في هذه الأثناء، وتظهر حالته الحالية.';

  @override
  String get ownerEscrowNote =>
      'محاكاة: يحتجز MarineGo مدفوعات العملاء ولا تُحوَّل إليك مباشرة. بعد انتهاء الرحلة أكّد أنها تمت، ولا يُحوَّل المبلغ إلا عندما يؤكد العميل أيضًا، ولا يمكنك تحويله بنفسك. إلغاء حجز مدفوع يعيد المبلغ إلى العميل كاملًا.';

  @override
  String get ownerAwaitingCustomer =>
      'أكدتَ إتمام الرحلة. يبقى المبلغ محتجَزًا حتى يؤكد العميل أيضًا.';

  @override
  String get ownerDisputed =>
      'أبلغ العميل عن مشكلة في هذه الرحلة، ويبقى المبلغ محتجَزًا للمراجعة.';

  @override
  String get ownerConfirmTrip => 'تأكيد إتمام الرحلة';

  @override
  String get ownerConfirmTripTitle => 'تأكيد أن هذه الرحلة تمت؟';

  @override
  String get ownerConfirmTripBody =>
      'سيُطلب من العميل التأكيد أيضًا. لا يُحوَّل المبلغ إلا بتأكيده، ولا يمكنك تحويله بنفسك.';

  @override
  String get ownerTripConfirmedMessage =>
      'تم تأكيد الرحلة. يبقى المبلغ محتجَزًا حتى يؤكد العميل.';

  @override
  String get ownerCancelBooking => 'إلغاء الحجز';

  @override
  String get ownerCancelTitle => 'إلغاء حجز هذا العميل؟';

  @override
  String get ownerCancelHint =>
      'سيُبلَّغ العميل بالسبب وتُتاح مقاعده، ويُسترد إليه أي مبلغ محتجَز كاملًا. لا يمكن التراجع عن ذلك.';

  @override
  String get ownerCancelLabel => 'السبب الذي سيصل إلى العميل';

  @override
  String get ownerBookingCancelledMessage => 'أُلغي الحجز وأُبلغ العميل.';

  @override
  String get rateTrip => 'قيّم هذه الرحلة';

  @override
  String get rateTripHint => 'كيف كانت رحلتك؟ اختر من نجمة إلى 5 نجوم.';

  @override
  String get yourRating => 'تقييمك';

  @override
  String starsOutOfFive(int count) {
    return '$count من 5 نجوم';
  }

  @override
  String get submitRating => 'إرسال التقييم';

  @override
  String get ratingThanks => 'شكرًا لتقييمك هذه الرحلة.';

  @override
  String get ratingFailed => 'تعذّر حفظ تقييمك. يرجى المحاولة مرة أخرى.';

  @override
  String get operatorRatingLabel => 'تقييم المشغّل';

  @override
  String operatorRating(String average, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count تقييمًا',
      few: '$count تقييمات',
      two: 'تقييمان',
      one: 'تقييم واحد',
    );
    return '$average · $_temp0';
  }

  @override
  String get operatorNoRatings => 'لا توجد تقييمات بعد';

  @override
  String get notificationsTitle => 'الإشعارات';

  @override
  String get markAllRead => 'تعليم الكل كمقروء';

  @override
  String get notificationsEmpty => 'لا توجد إشعارات بعد';

  @override
  String get notificationsLoadFailed => 'تعذّر تحميل إشعاراتك.';

  @override
  String get unreadLabel => 'غير مقروء';

  @override
  String notificationNewBooking(int id) {
    return 'حجز جديد رقم $id';
  }

  @override
  String notificationBookingConfirmed(int id) {
    return 'تأكد الحجز رقم $id';
  }

  @override
  String notificationBookingCancelled(int id) {
    return 'أُلغي الحجز رقم $id';
  }

  @override
  String notificationRatingRequest(int id) {
    return 'كيف كانت رحلتك؟ قيّم الحجز رقم $id';
  }

  @override
  String get shareTrip => 'مشاركة الرحلة';

  @override
  String get tripLinkCopied => 'نُسخ رابط الرحلة';

  @override
  String get sharedTripUnavailable => 'هذه الرحلة غير متاحة.';

  @override
  String notificationOwnerReason(String reason) {
    return 'ألغى صاحب القارب الحجز. السبب: «$reason»';
  }

  @override
  String get notificationActionFailed => 'تعذّر تحديث إشعاراتك. حاول مرة أخرى.';
}
