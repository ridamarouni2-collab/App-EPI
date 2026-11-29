// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'UNDERGROUND SCAN AI';

  @override
  String get appTagline =>
      'التحقيق في الشبكات المدفونة وإدارة الصحة والسلامة والبيئة';

  @override
  String get splashLoading => 'جارٍ التهيئة…';

  @override
  String get loginTitle => 'تسجيل الدخول';

  @override
  String get loginSubtitle => 'الوصول إلى مساحة التفتيش الخاصة بك';

  @override
  String get emailLabel => 'البريد الإلكتروني';

  @override
  String get passwordLabel => 'كلمة المرور';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get forgotPassword => 'نسيت كلمة المرور؟';

  @override
  String get showPassword => 'إظهار كلمة المرور';

  @override
  String get hidePassword => 'إخفاء كلمة المرور';

  @override
  String get emailRequired => 'البريد الإلكتروني مطلوب';

  @override
  String get emailInvalid => 'بريد إلكتروني غير صالح';

  @override
  String get passwordRequired => 'كلمة المرور مطلوبة';

  @override
  String passwordTooShort(int count) {
    return '$count أحرف على الأقل';
  }

  @override
  String get errorInvalidCredentials =>
      'البريد الإلكتروني أو كلمة المرور غير صحيحة';

  @override
  String get errorUnavailableInDemo =>
      'هذه الميزة غير متاحة في الوضع التجريبي: تتطلب Firebase (المرحلة 2).';

  @override
  String get errorNetwork => 'خطأ في الشبكة. تحقق من اتصالك.';

  @override
  String get errorUnknown => 'حدث خطأ غير متوقع.';

  @override
  String get demoModeTitle => 'الوضع التجريبي المحلي';

  @override
  String demoModeBody(String password) {
    return 'لم يتم إعداد Firebase بعد (المرحلة 2). يستخدم تسجيل الدخول حسابات تجريبية مخزنة محليًا. كلمة المرور المشتركة: $password';
  }

  @override
  String get demoAccountsTitle => 'الحسابات التجريبية';

  @override
  String get useThisAccount => 'استخدام هذا الحساب';

  @override
  String get forgotPasswordTitle => 'إعادة تعيين كلمة المرور';

  @override
  String get forgotPasswordBody =>
      'أدخل بريدك الإلكتروني. سيتم إرسال رابط إعادة التعيين إليك.';

  @override
  String get sendResetLink => 'إرسال الرابط';

  @override
  String resetLinkSent(String email) {
    return 'إذا كان هناك حساب مرتبط بـ $email، فقد تم إرسال رابط إعادة التعيين.';
  }

  @override
  String get backToLogin => 'العودة إلى تسجيل الدخول';

  @override
  String get roleAdministrator => 'مسؤول';

  @override
  String get roleMaintenance => 'الصيانة';

  @override
  String get roleHse => 'الصحة والسلامة والبيئة';

  @override
  String get roleInspector => 'مفتش';

  @override
  String get dashboardTitle => 'لوحة التحكم';

  @override
  String greeting(String name) {
    return 'مرحبًا، $name';
  }

  @override
  String get dashboardSubtitle => 'ملخص عمليات تفتيش الشبكات المدفونة';

  @override
  String get hseWarning =>
      'تحذير: احتمال وجود شبكة مدفونة. يُمنع الحفر قبل التحقق والحصول على الإذن.';

  @override
  String get demoDataBanner =>
      'يتم عرض بيانات تجريبية: لا تتوافق مع أي عملية تفتيش حقيقية.';

  @override
  String get demoBadge => 'تجريبي';

  @override
  String get keyIndicators => 'المؤشرات الرئيسية';

  @override
  String get statInspections => 'عمليات التفتيش';

  @override
  String get statScanSessions => 'جلسات المسح';

  @override
  String get statSuspectedLocations => 'مواقع مشتبه بها';

  @override
  String get statSuspectedHint => 'فرضيات غير مؤكدة';

  @override
  String get statVerifiedNetworks => 'شبكات تم التحقق منها';

  @override
  String get statVerifiedHint => 'تحقق ميداني';

  @override
  String get statOpenRiskZones => 'مناطق خطر مفتوحة';

  @override
  String get evidenceLevels => 'مستويات الدليل';

  @override
  String get evidenceLevelsHint =>
      'لا يمكن للهاتف الذكي الرؤية عبر الخرسانة. تُصنَّف كل معلومة حسب مصدرها.';

  @override
  String get statusSuspected => 'مشتبه به';

  @override
  String get statusDocumented => 'موثق';

  @override
  String get statusPhysicallyVerified => 'تم التحقق ميدانيًا';

  @override
  String get statusRejected => 'مرفوض';

  @override
  String get modules => 'الوحدات';

  @override
  String get moduleScanner => 'الماسح';

  @override
  String get moduleAiAnalysis => 'تحليل الذكاء الاصطناعي';

  @override
  String get moduleNetworkMap => 'خريطة الشبكة';

  @override
  String get moduleAr => 'الواقع المعزز';

  @override
  String get moduleHse => 'مخاطر HSE';

  @override
  String get moduleHistory => 'السجل';

  @override
  String get moduleReports => 'تقارير PDF';

  @override
  String availableInPhase(int phase) {
    return 'المرحلة $phase';
  }

  @override
  String moduleNotYetAvailable(int phase) {
    return 'وحدة مخططة في المرحلة $phase — غير متاحة بعد';
  }

  @override
  String get recentActivities => 'الأنشطة الأخيرة';

  @override
  String get noActivities => 'لا توجد أنشطة مسجلة';

  @override
  String get noActivitiesHint => 'ستظهر هنا عمليات التفتيش وجلسات المسح.';

  @override
  String get activityInspection => 'تفتيش';

  @override
  String get activityScanSession => 'جلسة مسح';

  @override
  String get activityRiskZone => 'منطقة خطر';

  @override
  String get activityNetwork => 'شبكة';

  @override
  String get activityReport => 'تقرير';

  @override
  String get loadError => 'تعذر تحميل البيانات.';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get account => 'الحساب';

  @override
  String get language => 'اللغة';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageArabic => 'العربية';

  @override
  String get theme => 'المظهر';

  @override
  String get themeSystem => 'النظام';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get demoData => 'بيانات تجريبية';

  @override
  String get demoDataDescription =>
      'عرض مجموعة بيانات وهمية، موسومة بوضوح بأنها تجريبية، لتقديم التطبيق.';

  @override
  String get about => 'حول التطبيق';

  @override
  String version(String version) {
    return 'الإصدار $version';
  }

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get signOutConfirm => 'هل تريد حقًا تسجيل الخروج؟';

  @override
  String get cancel => 'إلغاء';

  @override
  String get errorAccountNotActivated =>
      'الحساب في انتظار التفعيل: يجب على المسؤول تعيين دور لك.';

  @override
  String get errorAccountDisabled => 'تم تعطيل هذا الحساب. تواصل مع المسؤول.';

  @override
  String get errorTooManyRequests =>
      'محاولات كثيرة جدًا. أعد المحاولة بعد بضع دقائق.';

  @override
  String get backend => 'خادم البيانات';

  @override
  String backendFirebase(String projectId) {
    return 'Firebase — المشروع $projectId';
  }

  @override
  String backendFirebaseEmulator(String projectId) {
    return 'محاكي Firebase المحلي — المشروع $projectId';
  }

  @override
  String get backendDemo => 'الوضع التجريبي المحلي (لا يتم إرسال أي بيانات)';

  @override
  String get administration => 'الإدارة';

  @override
  String get manageUsers => 'إدارة المستخدمين';

  @override
  String get manageUsersSubtitle => 'أدوار الحسابات وصلاحيات الوصول';

  @override
  String get usersTitle => 'المستخدمون';

  @override
  String get userAdminDemoNotice =>
      'الوضع التجريبي: قائمة الحسابات التجريبية للقراءة فقط. تتطلب إدارة الأدوار Firebase.';

  @override
  String get roleNone => 'بدون دور (قيد الانتظار)';

  @override
  String get roleLabel => 'الدور';

  @override
  String get accountActive => 'الحساب نشط';

  @override
  String get accountInactive => 'الحساب معطل';

  @override
  String get you => 'أنت';

  @override
  String get roleUpdated =>
      'تم تحديث الدور. سيُطبَّق عند تسجيل الدخول التالي للمستخدم.';

  @override
  String get accountStatusUpdated => 'تم تحديث حالة الحساب.';

  @override
  String get noUsers => 'لا يوجد مستخدمون';

  @override
  String get userAdminPermissionDenied => 'تم رفض الإجراء: مخصص للمسؤولين فقط.';

  @override
  String get userAdminInvalid => 'طلب غير صالح.';

  @override
  String get userAdminSelfLockout =>
      'لا يمكنك إزالة صلاحيات المسؤول الخاصة بك أو تعطيل حسابك.';

  @override
  String get sitesTitle => 'المواقع';

  @override
  String get selectSite => 'اختيار موقع';

  @override
  String get noSiteSelected => 'لم يتم اختيار أي موقع';

  @override
  String get activeSite => 'الموقع النشط';

  @override
  String get newSite => 'موقع جديد';

  @override
  String get siteName => 'اسم الموقع';

  @override
  String get companyName => 'الشركة';

  @override
  String get siteAddress => 'العنوان';

  @override
  String get siteLocalOrigin => 'مرجع الإحداثيات المحلية';

  @override
  String get siteLocalOriginHint =>
      'مثال: الزاوية الشمالية الشرقية للعمود C4، مستوى الأرض';

  @override
  String get recordGpsPosition => 'تسجيل موقعي GPS';

  @override
  String gpsRecorded(String meters) {
    return 'تم تسجيل موقع GPS (±$meters م)';
  }

  @override
  String get create => 'إنشاء';

  @override
  String get save => 'حفظ';

  @override
  String get fieldRequired => 'حقل مطلوب';

  @override
  String get noSites => 'لا توجد مواقع';

  @override
  String get noSitesAdminHint => 'أنشئ أول موقع للمصنع.';

  @override
  String get noSitesUserHint =>
      'لا يوجد أي موقع بعد. يجب على المسؤول إنشاء موقع.';

  @override
  String get siteCreated => 'تم إنشاء الموقع';

  @override
  String get demoSiteNotice =>
      'موقع تجريبي: تبقى البيانات في الذاكرة وتختفي عند إغلاق التطبيق.';

  @override
  String get gpsUnavailable => 'GPS غير متاح';

  @override
  String get gpsServiceDisabled => 'خدمة الموقع معطلة على الجهاز';

  @override
  String get gpsPermissionDenied => 'تم رفض إذن الموقع';

  @override
  String get gpsPermissionDeniedForever =>
      'تم رفض الموقع (يجب السماح به من الإعدادات)';

  @override
  String get gpsTimeout => 'لم يتم الحصول على موقع GPS (شائع داخل المباني)';

  @override
  String gpsAccuracy(String meters) {
    return '±$meters م';
  }

  @override
  String get newScanSession => 'جلسة مسح جديدة';

  @override
  String get areaDescription => 'المنطقة المفحوصة';

  @override
  String get areaDescriptionHint => 'مثال: المستودع B، الممر 3';

  @override
  String get notesLabel => 'ملاحظات';

  @override
  String get startSession => 'بدء الجلسة';

  @override
  String sessionStartedNoGps(String reason) {
    return 'تم إنشاء الجلسة بدون موقع: $reason';
  }

  @override
  String get capturePhoto => 'التقاط صورة';

  @override
  String get startVideo => 'بدء الفيديو';

  @override
  String get stopVideo => 'إيقاف الفيديو';

  @override
  String get flash => 'الفلاش';

  @override
  String get flashOff => 'الفلاش معطل';

  @override
  String get flashAuto => 'فلاش تلقائي';

  @override
  String get flashOn => 'الفلاش مفعل';

  @override
  String get torch => 'مصباح يدوي';

  @override
  String get cameraUnavailable => 'لا توجد كاميرا متاحة على هذا الجهاز.';

  @override
  String get cameraPermissionDenied =>
      'تم رفض الوصول إلى الكاميرا. اسمح به من الإعدادات.';

  @override
  String cameraError(String code) {
    return 'خطأ في الكاميرا: $code';
  }

  @override
  String get importFromGallery => 'استيراد من المعرض';

  @override
  String get uploading => 'جارٍ الإرسال…';

  @override
  String get uploadFailed => 'فشل الإرسال';

  @override
  String savedMediaCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم حفظ $count وسائط',
      one: 'تم حفظ وسيط واحد',
      zero: 'لم يتم حفظ أي وسائط',
    );
    return '$_temp0';
  }

  @override
  String get finish => 'إنهاء';

  @override
  String videoLimit(int seconds) {
    return 'الفيديو محدود بـ $seconds ث';
  }

  @override
  String get cameraNotice =>
      'الكاميرا توثق السطح المرئي فقط. لا تكشف الأنابيب تحت الخرسانة.';

  @override
  String get errorFileTooLarge => 'الملف كبير جدًا';

  @override
  String get errorUnsupportedType => 'نوع ملف غير مدعوم';

  @override
  String get errorEmptyFile => 'ملف فارغ';

  @override
  String get sessionOpen => 'جارية';

  @override
  String get sessionClosed => 'مغلقة';

  @override
  String get closeSession => 'إغلاق الجلسة';

  @override
  String get closeSessionConfirm =>
      'هل تريد إغلاق هذه الجلسة؟ لن يمكن إضافة وسائط إليها بعد ذلك.';

  @override
  String get resumeCapture => 'استئناف الالتقاط';

  @override
  String get startedAt => 'البداية';

  @override
  String get endedAt => 'النهاية';

  @override
  String get inspector => 'المفتش';

  @override
  String get positionLabel => 'الموقع';

  @override
  String get notAvailable => 'غير متاح';

  @override
  String get mediaTitle => 'الوسائط';

  @override
  String get noMedia => 'لا توجد وسائط';

  @override
  String get sourceGallery => 'مستورد (المعرض)';

  @override
  String get sourceCamera => 'كاميرا التطبيق';

  @override
  String get sha256Label => 'بصمة SHA-256';

  @override
  String get sizeLabel => 'الحجم';

  @override
  String get capturedAt => 'تاريخ الالتقاط';

  @override
  String get importedAt => 'تاريخ الاستيراد';

  @override
  String get annotate => 'إضافة تعليقات';

  @override
  String annotationCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count تعليقات',
      one: 'تعليق واحد',
      zero: 'لا توجد تعليقات',
    );
    return '$_temp0';
  }

  @override
  String get videoPlaybackUnavailable =>
      'تشغيل الفيديو غير متاح هنا (عرض تجريبي في المتصفح).';

  @override
  String get showAnnotations => 'إظهار التعليقات';

  @override
  String get annotationTitle => 'التعليقات التوضيحية';

  @override
  String get toolFreehand => 'رسم حر';

  @override
  String get toolArrow => 'سهم';

  @override
  String get toolCircle => 'دائرة';

  @override
  String get toolLabel => 'نص';

  @override
  String get undo => 'تراجع';

  @override
  String get clearAll => 'مسح الكل';

  @override
  String get labelText => 'نص التسمية';

  @override
  String get annotationNotice =>
      'تُحفظ التعليقات بشكل منفصل: لا يتم تعديل الصورة الأصلية أبدًا.';

  @override
  String get annotationsSaved => 'تم حفظ التعليقات';

  @override
  String get color => 'اللون';

  @override
  String get discardChangesQuestion => 'هل تريد تجاهل التغييرات غير المحفوظة؟';

  @override
  String get discard => 'تجاهل';

  @override
  String get ok => 'موافق';

  @override
  String get historyTitle => 'سجل عمليات المسح';

  @override
  String get searchHint => 'بحث (المرجع، المنطقة، الملاحظات، المفتش)';

  @override
  String get filterAll => 'الكل';

  @override
  String get filterMine => 'جلساتي';

  @override
  String get period7 => '7 أيام';

  @override
  String get period30 => '30 يومًا';

  @override
  String get periodAll => 'كل الفترات';

  @override
  String get noSessions => 'لا توجد جلسات';

  @override
  String get noSessionsHint => 'ستظهر هنا جلسات المسح لهذا الموقع.';

  @override
  String get noSessionsMatch => 'لا توجد جلسات مطابقة للمرشحات.';

  @override
  String mediaCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count وسائط',
      one: 'وسيط واحد',
      zero: 'لا وسائط',
    );
    return '$_temp0';
  }

  @override
  String get errorConcurrent =>
      'تم تعديل هذا العنصر في الأثناء. أعيد تحميل البيانات، حاول مجددًا.';

  @override
  String get errorPermission => 'إجراء غير مسموح به لدورك.';

  @override
  String errorValidation(String details) {
    return 'بيانات غير صالحة: $details';
  }

  @override
  String get sessionNotFound => 'الجلسة غير موجودة';

  @override
  String get selectSiteFirst => 'اختر موقعًا أولاً.';

  @override
  String get manageSites => 'إدارة المواقع';

  @override
  String get sourceLabel => 'المصدر';

  @override
  String get filterClosed => 'المغلقة';

  @override
  String get filterOpen => 'الجارية';

  @override
  String get indicatorInspectionCover => 'غطاء / فتحة تفتيش دائرية';

  @override
  String get indicatorManhole => 'فتحة تفتيش';

  @override
  String get indicatorConcreteRepair => 'ترميم خرساني';

  @override
  String get indicatorSurfaceCrack => 'شق أو فاصل';

  @override
  String get indicatorWaterStain => 'أثر رطوبة محتمل';

  @override
  String get indicatorPipeAccessPoint => 'نقطة وصول مرئية إلى أنبوب';

  @override
  String get indicatorSurfaceMarking => 'علامة أرضية';

  @override
  String get descInspectionCover =>
      'تم رصد محيط دائري: غطاء أو فتحة تفتيش دائرية محتملة.';

  @override
  String get descManhole => 'فتحة تفتيش مرئية على السطح.';

  @override
  String get descConcreteRepair => 'منطقة خرسانة مرممة (ملمس أو لون مختلف).';

  @override
  String get descSurfaceCrack => 'خط داكن ورفيع: شق أو فاصل محتمل.';

  @override
  String get descWaterStain => 'منطقة داكنة منتشرة: أثر رطوبة محتمل.';

  @override
  String get descPipeAccessPoint =>
      'وصول مرئي إلى أنبوب (فوهة، فتحة مفتوحة، مخرج).';

  @override
  String descSurfaceMarking(String colour) {
    return 'علامة مطلية على الأرض ($colour).';
  }

  @override
  String get actionCover =>
      'التحقق من المخططات؛ عدم الفتح إلا بإذن، والفحص بالكاميرا لتحديد الأنبوب وعمقه.';

  @override
  String get actionConcreteRepair =>
      'مراجعة سجل الأشغال: قد يشير الترميم الخطي إلى خندق أنابيب قديم.';

  @override
  String get actionCrack =>
      'قياس الشق ومتابعته وفحص الرطوبة. يُمنع الحفر بالقرب منه دون تحقق.';

  @override
  String get actionWaterStain =>
      'قياس الرطوبة (جهاز قياس) والبحث عن تسرب ومقارنته بمخططات الشبكة.';

  @override
  String get actionAccessPoint =>
      'تحديد الأنبوب (المادة، القطر) وتسجيل موقعه على خريطة الشبكة.';

  @override
  String get actionMarking =>
      'التعرف على معنى العلامة لدى فريق الصيانة أو في المخططات.';

  @override
  String get colourRed => 'أحمر';

  @override
  String get colourOrange => 'برتقالي';

  @override
  String get colourYellow => 'أصفر';

  @override
  String get colourGreen => 'أخضر';

  @override
  String get colourBlue => 'أزرق';

  @override
  String get colourPurple => 'بنفسجي';

  @override
  String get aiAnalysisTitle => 'تحليل الذكاء الاصطناعي';

  @override
  String get analyzeImage => 'تحليل';

  @override
  String get aiDisclaimer =>
      'فرضيات مستخلصة من مؤشرات مرئية على السطح. لا تؤكد وجود أنبوب ولا مساره ولا عمقه.';

  @override
  String analyzerHeuristic(String id, String version) {
    return 'تحليل الصورة على الجهاز · $id $version · درجات تقديرية غير معايرة';
  }

  @override
  String get runAnalysis => 'بدء التحليل';

  @override
  String get analyzing => 'جارٍ التحليل…';

  @override
  String get noDetection =>
      'لم يتم رصد أي مؤشر تلقائيًا. هذا لا يعني عدم وجود شبكة.';

  @override
  String saveHypotheses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'حفظ $count فرضيات',
      one: 'حفظ فرضية واحدة',
      zero: 'لم يتم اختيار أي فرضية',
    );
    return '$_temp0';
  }

  @override
  String get hypothesesSaved => 'تم حفظ الفرضيات (الحالة: مشتبه به)';

  @override
  String alreadyAnalyzed(String id, String version) {
    return 'تم تحليل هذه الصورة مسبقًا باستخدام $id $version.';
  }

  @override
  String get analysisUnsupported =>
      'تنسيق الصورة غير مدعوم في التحليل (مثل HEIC).';

  @override
  String get analysisTooSmall => 'الصورة صغيرة جدًا للتحليل.';

  @override
  String get addManualObservation => 'إضافة ملاحظة يدوية';

  @override
  String get drawBoxHint => 'ارسم مستطيلًا حول المؤشر المرئي.';

  @override
  String get indicatorLabel => 'نوع المؤشر';

  @override
  String get commentLabel => 'تعليق';

  @override
  String get manualObservation => 'ملاحظة يدوية';

  @override
  String get observationSaved => 'تم حفظ الملاحظة';

  @override
  String scoreLabel(int percent) {
    return 'الدرجة $percent %';
  }

  @override
  String get recommendedAction => 'الإجراء الموصى به';

  @override
  String get savedObservations => 'الملاحظات المحفوظة';

  @override
  String get candidates => 'نتائج التحليل (غير محفوظة)';

  @override
  String get reviewPending => 'قيد المراجعة';

  @override
  String get reviewConfirmed => 'تم تأكيد المؤشر المرئي';

  @override
  String get reviewDismissed => 'مستبعد';

  @override
  String get confirmVisual => 'تأكيد المؤشر';

  @override
  String get dismiss => 'استبعاد';

  @override
  String get confirmVisualNote => 'يؤكد المؤشر المرئي فقط، وليس الأنبوب.';

  @override
  String get allIndicators => 'كل المؤشرات';

  @override
  String get noObservations => 'لا توجد ملاحظات';

  @override
  String get noObservationsHint => 'حلل صور جلسة ما لاقتراح فرضيات.';

  @override
  String get openPhoto => 'عرض الصورة';

  @override
  String get analyzedAt => 'تاريخ التحليل';

  @override
  String get networkMapTitle => 'خريطة الشبكة';

  @override
  String get networksListTitle => 'الشبكات';

  @override
  String get newNetwork => 'شبكة جديدة';

  @override
  String get editNetwork => 'تعديل الشبكة';

  @override
  String get editRoute => 'تعديل المسار';

  @override
  String get pipeIdLabel => 'معرّف الأنبوب';

  @override
  String get materialLabel => 'المادة';

  @override
  String get materialOther => 'أخرى';

  @override
  String get materialUnknown => 'غير معروف';

  @override
  String get diameterLabel => 'القطر';

  @override
  String get evidenceSection => 'مستوى الدليل';

  @override
  String get sourceTypeLabel => 'مصدر المعلومة';

  @override
  String get verificationStatusLabel => 'حالة التحقق';

  @override
  String get sourceAiHypothesis => 'فرضية ذكاء اصطناعي';

  @override
  String get sourceVisualObservation => 'ملاحظة بصرية';

  @override
  String get sourceEngineeringDrawing => 'مخطط / وثائق';

  @override
  String get sourceFieldVerification => 'تحقق ميداني';

  @override
  String get sourceGprSurvey => 'مسح بالرادار GPR';

  @override
  String get knownDepthLabel => 'العمق المعروف';

  @override
  String get knownDepthHelp =>
      'فقط قيمة مأخوذة من مخطط أو قياس ميداني أو مسح GPR.';

  @override
  String get depthNotAllowedHelp =>
      'لا يمكن إدخال العمق: هذا المصدر لا يتيح معرفة العمق.';

  @override
  String get depthReferenceLabel => 'مرجع العمق';

  @override
  String get depthReferenceHint => 'رقم المخطط، تقرير الحفر، المسح…';

  @override
  String get inspectorStatusNotice =>
      'بصفتك مفتشًا، تسجل فرضيات. يتم التأكيد من قبل الصيانة أو HSE أو المسؤول.';

  @override
  String get startPointLabel => 'نقطة البداية';

  @override
  String get startPointHint => 'مثال: الصمام V12';

  @override
  String get endPointLabel => 'نقطة النهاية';

  @override
  String get endPointHint => 'مثال: الفتحة R3';

  @override
  String get attachedPhotos => 'الصور المرتبطة';

  @override
  String get createAndDrawRoute => 'إنشاء ورسم المسار';

  @override
  String get modeLocal => 'محلي (داخلي)';

  @override
  String get modeGps => 'GPS (خارجي)';

  @override
  String get layers => 'الطبقات';

  @override
  String get layerDrawing => 'المخطط المستورد';

  @override
  String get layerReferences => 'النقاط المرجعية';

  @override
  String get layerRejected => 'المسارات المرفوضة';

  @override
  String get drawRouteHint => 'المس الخريطة لإضافة نقاط المسار (دقة 0.1 م).';

  @override
  String get addReferenceHint => 'المس موقع النقطة المرجعية.';

  @override
  String get routeSaved => 'تم حفظ المسار';

  @override
  String get saveRoute => 'حفظ المسار';

  @override
  String routePoints(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count نقاط',
      one: 'نقطة واحدة',
      zero: 'لا نقاط',
    );
    return '$_temp0';
  }

  @override
  String get lengthLabel => 'الطول';

  @override
  String get addMyPosition => 'إضافة موقعي GPS';

  @override
  String get newReferencePoint => 'نقطة مرجعية جديدة';

  @override
  String get referenceName => 'الاسم';

  @override
  String get referenceNameHint => 'مثال: العمود C4';

  @override
  String get referenceSaved => 'تم حفظ النقطة المرجعية';

  @override
  String get importDrawing => 'استيراد مخطط';

  @override
  String get drawingName => 'اسم المخطط';

  @override
  String get drawingNumber => 'رقم المخطط';

  @override
  String get drawingRevision => 'المراجعة';

  @override
  String drawingNotCalibrated(String name) {
    return 'المخطط « $name » غير معاير: لا يتم عرضه.';
  }

  @override
  String get calibrate => 'معايرة';

  @override
  String get calibrateDrawingTitle => 'معايرة المخطط';

  @override
  String get calibrationHelp =>
      'المس نقطتين متباعدتين في المخطط تعرف إحداثياتهما المحلية (مثل عمودين)، ثم أدخل هذه الإحداثيات بالأمتار.';

  @override
  String calibrationPointN(int n) {
    return 'نقطة المعايرة $n';
  }

  @override
  String get calibrationPointHelp => 'الإحداثيات المحلية الحقيقية لهذه النقطة:';

  @override
  String calibrationResult(String pxPerMeter, String rotation) {
    return 'المقياس: $pxPerMeter بكسل لكل متر · الدوران $rotation°';
  }

  @override
  String get calibrationSaved => 'تم حفظ المعايرة';

  @override
  String get valCalibrationTooClose =>
      'يجب أن تكون نقطتا المعايرة متباعدتين بمتر واحد على الأقل.';

  @override
  String get valCalibrationIdentical => 'نقطتا المعايرة متطابقتان.';

  @override
  String get gpsMapUnavailableTitle => 'خريطة GPS غير مهيأة';

  @override
  String get gpsMapUnavailableBody =>
      'تستخدم الخريطة الخارجية Google Maps وتتطلب مفتاح API خاصًا بمشروعك (انظر docs/GOOGLE_MAPS_SETUP.md). يبقى الوضع المحلي متاحًا.';

  @override
  String get startShort => 'البداية';

  @override
  String get endShort => 'النهاية';

  @override
  String get add => 'إضافة';

  @override
  String get depthUnknown => 'العمق: غير موثق';

  @override
  String depthDocumented(String meters, String reference) {
    return 'العمق: $meters م (مرجع $reference)';
  }

  @override
  String depthShort(String meters) {
    return 'عمق $meters م';
  }

  @override
  String get noRouteYet => 'لا يوجد مسار: استخدم « تعديل المسار ».';

  @override
  String segmentN(int n) {
    return 'المقطع $n';
  }

  @override
  String get inheritedFromNetwork => 'موروث من الشبكة';

  @override
  String get setEvidence => 'دليل المقطع';

  @override
  String get segmentSaved => 'تم حفظ دليل المقطع';

  @override
  String detachedSegments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مقاطع موثقة لم تعد تطابق المسار الحالي.',
      one: 'مقطع موثق واحد لم يعد يطابق المسار الحالي.',
    );
    return '$_temp0';
  }

  @override
  String get noNetworks => 'لا توجد شبكات';

  @override
  String get valDepthRequiresSource =>
      'لا يمكن أن يأتي العمق إلا من مخطط أو تحقق ميداني أو مسح GPR.';

  @override
  String get valDepthReferenceRequired => 'حدد مرجع العمق (مخطط، تقرير…).';

  @override
  String get valDepthOutOfRange => 'عمق غير صالح (0 إلى 50 م).';

  @override
  String get valAiCannotBeConfirmed =>
      'لا يمكن توثيق فرضية الذكاء الاصطناعي أو التحقق منها: غيّر المصدر.';

  @override
  String get valDiameterOutOfRange => 'قطر غير صالح.';

  @override
  String get valRouteNeeds2Points => 'يتطلب المسار نقطتين على الأقل.';

  @override
  String get invalidNumber => 'رقم غير صالح';

  @override
  String get filterAllMasc => 'الكل';

  @override
  String get allMaterials => 'كل المواد';

  @override
  String get hseTitle => 'مخاطر HSE';

  @override
  String get riskZonesTitle => 'مناطق الخطر';

  @override
  String get correctiveActionsTitle => 'الإجراءات التصحيحية';

  @override
  String get newZone => 'منطقة خطر جديدة';

  @override
  String get createZone => 'إنشاء المنطقة';

  @override
  String zoneCreated(String code) {
    return 'تم إنشاء المنطقة $code';
  }

  @override
  String get zoneCode => 'رمز المنطقة';

  @override
  String get zoneName => 'اسم المنطقة';

  @override
  String get zoneTypeLabel => 'نوع المنطقة';

  @override
  String get riskLevelLabel => 'مستوى الخطر';

  @override
  String get riskLow => 'منخفض';

  @override
  String get riskMedium => 'متوسط';

  @override
  String get riskHigh => 'مرتفع';

  @override
  String get riskCritical => 'حرج';

  @override
  String get zoneDrillingProhibited => 'منع الحفر';

  @override
  String get zoneUndergroundUtility => 'شبكة مدفونة';

  @override
  String get zoneOpen => 'نشطة';

  @override
  String get zoneClosed => 'مرفوعة';

  @override
  String get closeZone => 'رفع المنطقة';

  @override
  String get reopenZone => 'إعادة تفعيل المنطقة';

  @override
  String corridorBuffer(String meters) {
    return 'ممر ±$meters م';
  }

  @override
  String corridorDescription(String meters) {
    return 'ممر منع بعرض ±$meters م حول مسار الشبكة (المسار مثبت عند إنشاء المنطقة).';
  }

  @override
  String polygonDescription(int count) {
    return 'منطقة مرسومة على الخريطة ($count رؤوس).';
  }

  @override
  String openActionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count إجراءات جارية',
      one: 'إجراء واحد جارٍ',
    );
    return '$_temp0';
  }

  @override
  String get createCorridor => 'ممر منع الحفر';

  @override
  String corridorDefaultName(String pipeId) {
    return 'منع الحفر – $pipeId';
  }

  @override
  String get bufferLabel => 'العرض من كل جانب';

  @override
  String get bufferHelp =>
      'مسافة الأمان من كل جانب من المسار (المسارات تقريبية).';

  @override
  String get valBufferOutOfRange => 'عرض غير صالح (0 إلى 20 م).';

  @override
  String get valPolygonNeeds3Points => 'تتطلب المنطقة 3 نقاط على الأقل.';

  @override
  String get drawZoneHint =>
      'المس الخريطة لرسم حدود المنطقة (3 نقاط على الأقل).';

  @override
  String get layerZones => 'مناطق الخطر';

  @override
  String get checkDrillingPoint => 'فحص نقطة حفر';

  @override
  String get drillCheckHint => 'المس موقع الحفر المخطط له.';

  @override
  String get drillPoint => 'نقطة الحفر';

  @override
  String networkAtDistance(String pipeId, String meters) {
    return '$pipeId على بعد $meters م';
  }

  @override
  String get drillNothingRecordedTitle =>
      'لا توجد منطقة أو شبكة مسجلة على بعد أقل من 2 م';

  @override
  String get drillNothingRecordedBody =>
      'هذا لا يضمن عدم وجود شبكة: مسارات التطبيق غير كاملة أو تقديرية. يبقى التحقق الميداني وإذن الحفر إلزاميين.';

  @override
  String get showClosedZones => 'إظهار المناطق المرفوعة';

  @override
  String get noZones => 'لا توجد مناطق خطر';

  @override
  String get noActions => 'لا توجد إجراءات';

  @override
  String get newAction => 'إجراء جديد';

  @override
  String get actionTitleLabel => 'الإجراء المطلوب';

  @override
  String get actionTitleHint => 'مثال: تعليم المنطقة على الأرض';

  @override
  String get assignToMe => 'أنا المسؤول عن هذا الإجراء';

  @override
  String get responsibleLabel => 'المسؤول';

  @override
  String get deadlineLabel => 'الموعد النهائي';

  @override
  String get actionOpen => 'للتنفيذ';

  @override
  String get actionInProgress => 'جارٍ';

  @override
  String get actionDone => 'منجز';

  @override
  String get actionValidated => 'معتمد';

  @override
  String get actionCancelled => 'ملغى';

  @override
  String get actionOverdue => 'متأخر';

  @override
  String get actionsActive => 'للمعالجة';

  @override
  String get actionsCompleted => 'المنجزة';

  @override
  String get startAction => 'بدء';

  @override
  String get markDone => 'تحديد كمنجز';

  @override
  String get validateAction => 'اعتماد';

  @override
  String get reopen => 'إعادة فتح';

  @override
  String get cancelAction => 'إلغاء الإجراء';

  @override
  String get inspectionComments => 'تعليقات التفتيش';

  @override
  String get noComments => 'لا توجد تعليقات';

  @override
  String get addInspectionComment => 'إضافة تعليق تفتيش';

  @override
  String get arDisclaimer =>
      'يضع الواقع المعزز معلومات مسجلة مسبقًا (مسارات، مناطق). لا يكشف أي شيء تحت الخرسانة؛ وتعتمد الدقة على المحاذاة.';

  @override
  String get arUnavailableTitle => 'الواقع المعزز غير متاح';

  @override
  String get arUnavailablePlatform =>
      'يتوفر الواقع المعزز في هذا الإصدار على iPhone / iPad (ARKit). على Android، لا توجد بعد إضافة ARCore متوافقة ومدعومة: استخدم خريطة الشبكة ثنائية الأبعاد.';

  @override
  String get arUnavailableDevice => 'هذا الجهاز لا يدعم تتبع ARKit.';

  @override
  String arWouldShow(int networks, int zones) {
    return 'العناصر القابلة للعرض: $networks شبكة و$zones منطقة خطر نشطة.';
  }

  @override
  String get openNetworkMap => 'فتح خريطة الشبكة';

  @override
  String get arChooseReferences => 'نقاط المحاذاة';

  @override
  String get arChooseReferencesHelp =>
      'اختر نقطتين مرجعيتين متباعدتين على الأقل يمكن الوصول إليهما على الأرض (أعمدة، زوايا). ستلمس بعد ذلك موقعهما الحقيقي على الشاشة.';

  @override
  String get arNeedReferences =>
      'أضف أولاً نقطتين مرجعيتين على الأقل في خريطة الشبكة.';

  @override
  String get arStartAlignment => 'بدء المحاذاة';

  @override
  String arTapReference(String name) {
    return 'المس الأرض عند « $name ».';
  }

  @override
  String get arTapMarker => 'المس الأرض في موقع العلامة.';

  @override
  String arAlignmentQuality(String cm, int count) {
    return 'انحراف المحاذاة: $cm سم ($count نقاط)';
  }

  @override
  String get arAlignmentPoor =>
      'المحاذاة غير دقيقة: أعدها قبل الاعتماد على المواقع.';

  @override
  String get arPlaceMarker => 'وضع علامة';

  @override
  String get arRealign => 'إعادة المحاذاة';

  @override
  String get arEstimated => 'تقديري (مشتبه به)';

  @override
  String get arRiskAreas => 'مناطق الخطر';

  @override
  String get markerFromAr => 'علامة موضوعة بالواقع المعزز';

  @override
  String get reportTitle => 'تقرير تفتيش الشبكات المدفونة';

  @override
  String get reportNone => 'لا يوجد عنصر.';

  @override
  String reportGenerated(String date) {
    return 'أُنشئ في $date';
  }

  @override
  String get reportField => 'البند';

  @override
  String get reportValue => 'القيمة';

  @override
  String get reportReference => 'المرجع';

  @override
  String get reportDate => 'التاريخ';

  @override
  String get reportPeriod => 'الفترة';

  @override
  String get reportDisclaimer =>
      'يميز هذا التقرير بين الملاحظات البصرية والفرضيات الناتجة عن تحليل الصور والمعلومات المأخوذة من المخططات والتحققات الميدانية. لا تشكل الفرضيات والمسارات التقديرية كشفًا للأنابيب تحت الخرسانة. لا يُذكر أي عمق دون مصدر معتمد.';

  @override
  String get reportSummary => 'الملخص';

  @override
  String get reportItem => 'العنصر';

  @override
  String get reportCount => 'العدد';

  @override
  String get reportMapNote =>
      'خريطة بالإحداثيات المحلية للموقع (بالأمتار). الألوان: برتقالي مشتبه به، أزرق موثق، أخضر متحقق منه، رمادي مرفوض؛ أحمر: مناطق الخطر.';

  @override
  String get reportObservations => 'الملاحظات البصرية والفرضيات';

  @override
  String get reportOrigin => 'المصدر';

  @override
  String get reviewStatusLabel => 'المراجعة';

  @override
  String get reportAiNote =>
      'درجات التحليل التلقائي: تقديرية وغير معايرة، ترتب الفرضيات وليست احتمالات.';

  @override
  String get reportStatus => 'الحالة';

  @override
  String get reportPhotos => 'الصور';

  @override
  String reportOtherMedia(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count وسائط أخرى (فيديوهات أو صور غير معروضة)، معرفة ببصماتها:',
      one: 'وسيط آخر (فيديو أو صورة غير معروضة)، معرف ببصمته:',
    );
    return '$_temp0';
  }

  @override
  String get reportSignatures => 'التوقيعات';

  @override
  String get reportSignName => 'الاسم';

  @override
  String get reportSignature => 'التوقيع';

  @override
  String get reportsTitle => 'تقارير PDF';

  @override
  String get newReport => 'تقرير جديد';

  @override
  String get generateReport => 'إنشاء التقرير';

  @override
  String get generatingReport => 'جارٍ إنشاء التقرير…';

  @override
  String reportReady(String reference) {
    return 'تم حفظ التقرير $reference';
  }

  @override
  String get noReports => 'لا توجد تقارير';

  @override
  String get reportIncludePhotos => 'تضمين الصور';

  @override
  String get reportPeriodHelp =>
      'تُضمَّن جلسات المسح التي بدأت خلال الفترة. الشبكات والمناطق والإجراءات: الحالة الحالية للموقع.';

  @override
  String get openReport => 'فتح / مشاركة';

  @override
  String get reportFingerprint => 'بصمة SHA-256 لملف PDF';

  @override
  String get choosePeriod => 'اختيار الفترة';

  @override
  String reportPhotoLimit(int count) {
    return 'تُعرض $count صورة كحد أقصى؛ وتُدرج البقية مع بصمتها.';
  }

  @override
  String get reportGridStep => 'الشبكة:';

  @override
  String pendingUploads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count وسائط ملتقطة لم تُرسل بعد.',
      one: 'وسيط واحد ملتقط لم يُرسل بعد.',
    );
    return '$_temp0';
  }

  @override
  String get sendNow => 'إرسال الآن';

  @override
  String pendingSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم إرسال $count وسائط',
      one: 'تم إرسال وسيط واحد',
      zero: 'لم يُرسل أي وسيط (الشبكة غير متاحة؟)',
    );
    return '$_temp0';
  }
}
