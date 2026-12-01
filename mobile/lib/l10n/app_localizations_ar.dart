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
  String get adminListingsPending => 'رحلات بانتظار المراجعة';

  @override
  String get adminDocumentsPending => 'وثائق بانتظار المراجعة';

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
  String get statusPendingReview => 'قيد المراجعة';

  @override
  String get statusApproved => 'معتمد';

  @override
  String get statusRejected => 'مرفوض';

  @override
  String get statusArchived => 'مؤرشف';

  @override
  String get statusDraftHint =>
      'هذه المسودة مرئية لك فقط. أرسلها للمراجعة عندما تكون جاهزة.';

  @override
  String get statusPendingReviewHint =>
      'سيراجع أحد مشرفي MarineGo هذا الإعلان، ولا يراه العملاء بعد. اسحبه من المراجعة إذا احتجت إلى تعديله.';

  @override
  String get statusApprovedHint =>
      'اعتمده أحد مشرفي MarineGo وهو ظاهر للعملاء. لا يمكن تعديل الإعلانات المعتمدة؛ أرشفه لإزالته من التطبيق.';

  @override
  String get statusRejectedHint =>
      'لم يعتمد المشرف هذا الإعلان. عدّله ثم أرسله للمراجعة مرة أخرى.';

  @override
  String get statusArchivedHint =>
      'الإعلانات المؤرشفة مخفية عن العملاء. استعده كمسودة لاستخدامه مرة أخرى، وسيحتاج إلى مراجعة جديدة.';

  @override
  String get listingStatusTitle => 'حالة الإعلان';

  @override
  String get listingIncompleteNotice =>
      'تنقص هذا الإعلان تفاصيل يحتاجها العملاء. عدّله قبل إرساله للمراجعة.';

  @override
  String get showcaseReadOnly =>
      'الإعلانات التوضيحية محتوى للعرض فقط ولا يمكن تعديلها.';

  @override
  String lastUpdated(String date) {
    return 'آخر تحديث $date';
  }

  @override
  String get englishVersion => 'النسخة الإنجليزية';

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
  String get titleEnLabel => 'العنوان بالإنجليزية (اختياري)';

  @override
  String get tripTypeLabel => 'نوع الرحلة';

  @override
  String get descriptionLabel => 'الوصف';

  @override
  String get descriptionHelper => 'ماذا سيفعل العملاء وما الذي تشمله الرحلة.';

  @override
  String get descriptionEnLabel => 'الوصف بالإنجليزية (اختياري)';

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
  String get marinaEnLabel => 'اسم المرسى بالإنجليزية (اختياري)';

  @override
  String get mapsUrlLabel => 'رابط خرائط Google (اختياري)';

  @override
  String get mapsUrlHelper => 'رابط مشاركة يبدأ بـ https://maps.app.goo.gl/';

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
  String get actionSubmit => 'إرسال للمراجعة';

  @override
  String get actionWithdraw => 'سحب من المراجعة';

  @override
  String get actionArchive => 'أرشفة';

  @override
  String get actionRestore => 'استعادة كمسودة';

  @override
  String get actionDelete => 'حذف المسودة';

  @override
  String get cancel => 'إلغاء';

  @override
  String get confirmSubmitTitle => 'إرسال الإعلان للمراجعة؟';

  @override
  String get confirmSubmitBody =>
      'سيراجع أحد مشرفي MarineGo الإعلان. لا يمكنك تعديله أثناء المراجعة إلا إذا سحبته.';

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
  String get listingSubmitted => 'أُرسل الإعلان للمراجعة.';

  @override
  String get listingWithdrawn => 'أُعيد الإعلان إلى المسودات.';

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
  String get errorMapsUrl =>
      'استخدم رابط مشاركة من خرائط Google يبدأ بـ https://maps.app.goo.gl/';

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
  String get listSeparator => '، ';

  @override
  String get documentsTitle => 'المستندات';

  @override
  String get documentsReviewNote =>
      'يراجع مشرفو MarineGo هذه المستندات يدويًا، وهذه ليست مراجعة حكومية رسمية.';

  @override
  String documentsFormatsHint(int maxMb) {
    return 'ملفات PDF أو JPEG أو PNG بحجم $maxMb م.ب كحد أقصى. يجب رفع المستندات الأربعة قبل إرسال الإعلان للمراجعة.';
  }

  @override
  String get documentsLockedNotice =>
      'لا يمكن تغيير المستندات إلا عندما يكون الإعلان مسودة أو مرفوضًا. اسحبه من المراجعة، أو استعده كمسودة، لتغييرها.';

  @override
  String get documentsLoadFailed => 'تعذّر تحميل المستندات.';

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
  String get documentUpload => 'رفع';

  @override
  String get documentReplace => 'استبدال';

  @override
  String get documentView => 'عرض';

  @override
  String get documentDownload => 'تنزيل';

  @override
  String get documentDelete => 'حذف';

  @override
  String get documentExpiryLabel =>
      'تاريخ الانتهاء المكتوب على المستند (اختياري)';

  @override
  String get documentChooseExpiry => 'اختر التاريخ';

  @override
  String get documentReplaceNote =>
      'سيحل الملف الجديد محل الملف الحالي وستتم مراجعته من جديد.';

  @override
  String documentExpires(String date) {
    return 'ينتهي في $date';
  }

  @override
  String documentUploadedOn(String date) {
    return 'رُفع في $date';
  }

  @override
  String get documentUploaded => 'رُفع المستند.';

  @override
  String get documentReplaced => 'استُبدل المستند، وستتم مراجعته من جديد.';

  @override
  String get documentDeleted => 'حُذف المستند.';

  @override
  String get documentSaved => 'حُفظ المستند.';

  @override
  String get confirmDocumentDeleteTitle => 'حذف هذا المستند؟';

  @override
  String confirmDocumentDeleteBody(String type) {
    return 'سيُحذف الملف المرفوع لـ «$type» نهائيًا.';
  }

  @override
  String missingDocumentsNotice(String documents) {
    return 'ارفع هذه المستندات قبل إرسال الإعلان للمراجعة: $documents.';
  }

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
  String get rejectionReasonTitle => 'السبب الذي ذكره المشرف';

  @override
  String previousReviewFeedback(String date) {
    return 'ملاحظات المراجعة بتاريخ $date';
  }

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
  String get chartTitle => 'الإعلانات حسب الحالة';

  @override
  String get chartHint =>
      'اختر حالة لتصفية قائمة الطلبات، واخترها مرة أخرى لعرض الكل.';

  @override
  String get chartTotal => 'إجمالي الإعلانات';

  @override
  String get chartEmpty => 'لم تُرسل أي إعلانات بعد.';

  @override
  String chartPercent(int value) {
    return '$value٪';
  }

  @override
  String get chartShowAll => 'عرض الكل';

  @override
  String chartSemantics(int pending, int approved, int rejected, int total) {
    return 'الإعلانات حسب الحالة: $pending بانتظار المراجعة، و$approved منشورة، و$rejected مرفوضة، من أصل $total.';
  }

  @override
  String get metricOwnersHint => 'حسابات ملاك القوارب المسجّلة';

  @override
  String get metricCustomersHint => 'حسابات العملاء المسجّلة';

  @override
  String get filtersTitle => 'تصفية الطلبات';

  @override
  String get overviewTitle => 'نظرة عامة';

  @override
  String get overviewHint => 'اختر أي رقم لتصفية قائمة الطلبات.';

  @override
  String get summaryLoadFailed => 'تعذّر تحميل النظرة العامة.';

  @override
  String get reviewDisclaimer =>
      'الفحوصات التلقائية تتحقق من صيغة الملف وتواريخه فقط، والاعتماد قرار إداري من MarineGo وليس تحققًا حكوميًا.';

  @override
  String get adminCountPending => 'طلبات بانتظار المراجعة';

  @override
  String get adminCountApproved => 'إعلانات منشورة';

  @override
  String get adminCountRejected => 'إعلانات مرفوضة';

  @override
  String get adminCountDocuments => 'مستندات بانتظار القرار';

  @override
  String get metricDocumentsHint => 'رفعها الملاك ولم تُعتمد أو تُرفض بعد';

  @override
  String get metricApprovedHint => 'معتمدة ويراها العملاء';

  @override
  String get metricRejectedHint => 'أُعيدت إلى الملاك للتعديل';

  @override
  String get reviewQueueTitle => 'قائمة الطلبات';

  @override
  String queueResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count طلب',
      many: '$count طلبًا',
      few: '$count طلبات',
      two: 'طلبان',
      one: 'طلب واحد',
      zero: 'لا توجد طلبات',
    );
    return '$_temp0';
  }

  @override
  String get filterListingStatus => 'حالة الطلب';

  @override
  String get filterDocuments => 'المستندات';

  @override
  String get filterAwaitingReview => 'بانتظار القرار';

  @override
  String get filterRejectedDocuments => 'مرفوضة';

  @override
  String get filterIncomplete => 'ناقصة';

  @override
  String get filterAllApproved => 'مكتملة الاعتماد';

  @override
  String get loadingQueue => 'جارٍ تحميل الطلبات…';

  @override
  String get queueLoadFailed => 'تعذّر تحميل الطلبات. حاول مرة أخرى.';

  @override
  String get queueEmpty => 'لا توجد طلبات تطابق هذه التصفية';

  @override
  String get queueEmptyHint => 'جرّب حالة أخرى أو اعرض جميع الطلبات.';

  @override
  String get queueAllCaughtUp => 'لا توجد طلبات معلّقة';

  @override
  String get queueAllCaughtUpHint =>
      'ستظهر هنا الطلبات الجديدة فور إرسالها من الملاك.';

  @override
  String get reviewRequest => 'مراجعة الطلب';

  @override
  String get viewRequest => 'عرض التفاصيل';

  @override
  String queueDocsApproved(int approved, int total) {
    return 'المستندات المعتمدة: $approved من $total';
  }

  @override
  String queueDocsPending(int count) {
    return '$count بانتظار القرار';
  }

  @override
  String queueDocsRejected(int count) {
    return '$count مرفوضة';
  }

  @override
  String queueDocsMissing(int count) {
    return '$count ناقصة';
  }

  @override
  String submittedOn(String date) {
    return 'أُرسل في $date';
  }

  @override
  String reviewedOn(String date) {
    return 'رُوجع في $date';
  }

  @override
  String get loadingReview => 'جارٍ تحميل الطلب…';

  @override
  String get reviewLoadFailed => 'تعذّر تحميل هذا الطلب';

  @override
  String get operatorTitle => 'المشغّل';

  @override
  String get ownerNameLabel => 'المالك';

  @override
  String get contactNumberLabel => 'رقم التواصل';

  @override
  String get tripDetailsTitle => 'تفاصيل الرحلة';

  @override
  String get requiredDocumentsTitle => 'المستندات المطلوبة';

  @override
  String get requiredDocumentsHint =>
      'افتح كل مستند وتحقّق منه، ثم اعتمده أو ارفضه مع توضيح السبب.';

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
  String get optionalNoteLabel => 'ملاحظة للمالك (اختيارية)';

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
  String get decisionTitle => 'القرار النهائي';

  @override
  String get decisionReady =>
      'جميع المستندات معتمدة. يمكنك اعتماد الطلب ونشر الرحلة.';

  @override
  String get decisionBlockedTitle => 'قبل الاعتماد';

  @override
  String get approveListing => 'اعتماد ونشر';

  @override
  String get rejectListing => 'رفض الطلب';

  @override
  String get confirmApproveListingTitle => 'اعتماد الطلب ونشر الرحلة؟';

  @override
  String get confirmApproveListingBody =>
      'ستظهر الرحلة للعملاء في التطبيق. جميع المستندات المطلوبة معتمدة إداريًا.';

  @override
  String get rejectListingTitle => 'رفض هذا الطلب';

  @override
  String get rejectionReasonLabel => 'سبب الرفض الذي سيظهر للمالك';

  @override
  String get listingApprovedMessage => 'تم اعتماد الطلب ونشر الرحلة.';

  @override
  String get listingRejectedMessage =>
      'تم رفض الطلب، ويمكن للمالك تعديله وإرساله مرة أخرى.';

  @override
  String get blockerNotPending =>
      'لا يمكن البتّ إلا في الطلبات التي تنتظر المراجعة.';

  @override
  String get blockerDocumentsMissing => 'لم تُرفع بعض المستندات المطلوبة.';

  @override
  String get blockerDocumentsNotApproved => 'اعتمد جميع المستندات أولًا.';

  @override
  String get blockerDocumentsFailedChecks =>
      'بعض المستندات لم تجتز فحص الملف أو التاريخ.';

  @override
  String get lastReviewTitle => 'آخر قرار';

  @override
  String get historyTitle => 'سجل المراجعة';

  @override
  String get historyEmpty => 'لم تُتخذ أي قرارات بعد.';

  @override
  String get historyWholeListing => 'الطلب كاملًا';

  @override
  String historyUpload(String document, String date) {
    return '$document (المرفوعة في $date)';
  }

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
      'لن يُخصم أي مبلغ الآن. ستُحجز مقاعدك كحجز قيد الانتظار، وستُطلب بيانات الركاب والدفع في خطوة لاحقة.';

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
      'مقاعدك محجوزة. ستُطلب بيانات الركاب والدفع لاحقًا، ولم يُخصم أي مبلغ.';

  @override
  String get bookingStatusConfirmedHint => 'حجزك مؤكد.';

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
      'ستُتاح مقاعدك لعملاء آخرين، ولا يمكن التراجع عن ذلك.';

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
      'الرحلات القادمة وركابها. هذه القائمة تظهر لك وحدك، ولا تشمل الحجوزات الملغاة.';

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
}
