/// All user-facing Arabic copy lives here.
///
/// Arabic is the only language in the MVP, so there is no translation layer to
/// maintain — but keeping every string in one file still makes copy review and
/// tone checks possible without reading widget code.
class S {
  S._();

  static const appName = 'سابقوا';
  static const tagline = 'خيرٌ نعمله معاً';
  static const welcomeSub = 'سجّل عاداتك اليومية، وتابع تقدّمك مع أصدقائك.';

  // Splash. The verse is القرآن 83:26; verify the script against a mushaf
  // before any release.
  static const verse = 'وَفِي ذَٰلِكَ فَلْيَتَنَافَسِ الْمُتَنَافِسُونَ';
  static const verseRef = 'سورة المطففين · 26';

  // Onboarding / identity
  static const yourName = 'اسمك';
  static const nameHint = 'اكتب اسمك';
  static const createGroup = 'أنشئ مجموعتي';
  static const joinGroup = 'انضم لمجموعة';
  static const continueBtn = 'متابعة';
  static const orLabel = 'أو';
  static const nameTooShort = 'الاسم قصير جداً';
  static const nameTooLong = 'الاسم طويل جداً (30 حرفاً كحد أقصى)';

  // Tabs
  static const today = 'اليوم';
  static const groups = 'المجموعات';
  static const profile = 'حسابي';

  // Today
  static const pointsToday = 'نقاط اليوم';
  static const weekProgress = 'تقدّم الأسبوع';
  static const weekPointsLabel = 'نقاط الأسبوع';
  static const pointsUnit = 'نقطة';
  static const ofMax = 'من';
  static const allDone = 'أتممت عادات/عبادات اليوم';
  static const nothingToday = 'لا عبادات لهذا اليوم';
  static const backfillTitle = 'أمس';
  static const offlineNote = 'يمكنك التسجيل بدون إنترنت، وسيُحفظ عند الاتصال.';

  // Empty states
  static const noGroupsTitle = 'لم تنضم لمجموعة بعد';
  static const noGroupsSub =
      'أنشئ مجموعة وشارك رمزها مع أصدقائك، أو انضم برمز وصلك.';
  static const noCheckins = 'بداية أسبوع جديد. أول تسجيلة تنطلق منها.';
  static const noHabits = 'لم تُختر عبادات بعد.';

  // Create group
  static const newGroup = 'مجموعة جديدة';
  static const groupName = 'اسم المجموعة';
  static const groupNameHint = 'مثال: أصحاب الخير';
  static const weekStart = 'بداية الأسبوع';
  static const habitsTitle = 'عادات / عبادات';
  static const searchHints = 'ابحث عن عادة/عبادة';
  static const filterAll = 'الكل';
  static const filterRemaining = 'المتبقية';
  static const noResults = 'لا نتائج';
  static const noRemaining = 'أتممت كل ما يظهر';
  static const habitsSub =
      'اختر ما تتابعونه في هذه المجموعة، ويمكنك تعديل أي عادة قبل الإنشاء.';
  static const addCustomHabit = 'أضف عادة/عبادة خاصة';
  static const customHabitHint = 'مثال: الاتصال بالجدة';
  static const create = 'إنشاء';
  static const groupCreated = 'تم إنشاء المجموعة';

  // Join
  static const joinByCode = 'الانضمام برمز';
  static const codeLabel = 'رمز المجموعة';
  static const codeHint = '6 أحرف';
  static const join = 'انضمام';
  static const invalidCode = 'الرمز غير صحيح. تأكد منه وحاول مرة أخرى.';
  static const alreadyMember = 'أنت عضو في هذه المجموعة بالفعل.';
  static const groupFull = 'هذه المجموعة مكتملة.';
  static const groupLimit = 'وصلت للحد الأقصى من المجموعات (10).';
  static const leaveGroupFirst = 'غادر مجموعة أخرى أولاً.';

  // Group screen
  static const leaderboard = 'ترتيب الأسبوع';
  static const weekTotal = 'مجموع المجموعة';
  static const members = 'الأعضاء';
  static const settings = 'الإعدادات';
  static const you = 'أنت';
  static const weekOf = 'أسبوع';
  static const thisWeek = 'هذا الأسبوع';
  static const lastWeek = 'الأسبوع الماضي';
  static const habitBreakdown = 'عبادات الأسبوع';
  static const breakdownHint = 'المنجز من المتاح هذا الأسبوع';
  static const noHabitCounts = 'لا تسجيلات هذا الأسبوع.';

  // Settings
  static const groupSettings = 'إعدادات المجموعة';
  static const showRankings = 'إظهار الترتيب';
  static const showRankingsSub = 'عند الإخفاء تظهر الأسماء والنقاط بدون ترتيب.';
  static const memberList = 'الأعضاء';
  static const shareCode = 'شارك الرمز';
  static const copyCode = 'نسخ الرمز';
  static const codeCopied = 'تم نسخ الرمز';
  static const regenerateCode = 'رمز جديد';
  static const regenerateWarn = 'سيتوقف الرمز القديم عن العمل.';
  static const leaveGroup = 'مغادرة المجموعة';
  static const leaveConfirm =
      'هل تريد مغادرة المجموعة؟ ستبقى تسجيلاتك محفوظة لك.';
  static const removeMember = 'إزالة';
  static const removeMemberConfirm = 'إزالة هذا العضو من المجموعة؟';
  static const admin = 'مشرف';
  static const founder = 'المؤسس';
  static const manageMember = 'إدارة العضو';
  static const promoteToAdmin = 'ترقية إلى مشرف';
  static const demoteAdmin = 'إلغاء الإشراف';
  static const promoted = 'أصبح مشرفاً للمجموعة';
  static const demoted = 'أُلغي إشرافه';
  static const lastAdmin = 'لا يمكن إلغاء آخر مشرف في المجموعة.';
  static const promoteNote =
      'المؤسس وحده يضيف المشرفين، والمشرفون يساعدون في كل شيء آخر.';
  static const weekStartNote = 'تغيير بداية الأسبوع يبدأ من الأسبوع القادم.';

  // Habits editing
  static const habitName = 'اسم العادة/العبادة';
  static const habitNote = 'تفاصيل (اختياري)';
  static const habitNoteHint = 'مثال: صفحة واحدة بعد الفجر';
  static const newHabit = 'عادة جديدة';
  static const newCustomHabit = 'عادة/عبادة خاصة';
  static const newCustomHabitSub = 'الاسم، التفاصيل، التكرار ووقت اليوم';
  static const pickOneDay = 'اختر يوماً واحداً على الأقل';
  static const reminderSection = 'تذكير المجموعة';
  static const reminderEnable = 'تذكير بهذه العادة';
  static const reminderGroupNote = 'وقت ورسالة واحدة لكل أعضاء المجموعة';
  static const reminderMessage = 'رسالة التذكير';
  static const reminderMessageHint = 'مثال: لا تنسَ وردك اليوم';
  static const reminderQuote = 'آية أو حديث (اختياري)';
  static const reminderQuoteHint = 'اكتب النص كما هو، ويُفضّل مع مصدره';
  static const reminderQuoteNone = 'بدون';
  static const weeklyHint =
      'تُحتسب مرة واحدة في الأسبوع، ويظهر زرّها حتى تُنجز.';
  static const frequency = 'التكرار';
  static const daily = 'يومي';
  static const weekly = 'أسبوعي';
  static const onDays = 'أيام محددة';
  static const timeOfDay = 'وقت اليوم';
  static const edit = 'تعديل';
  static const remove = 'إزالة';
  static const add = 'إضافة';
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const delete = 'حذف';
  static const habitLimit = 'الحد الأقصى 20 عبادة للمجموعة.';
  static const customLimit = 'الحد الأقصى 8 عادات/عبادات خاصة.';
  static const removeHabitConfirm =
      'إزالة العادة من المجموعة؟ تبقى التسجيلات السابقة.';

  // Profile
  static const name = 'الاسم';
  static const avatar = 'اللون';
  static const customColor = 'لون مخصص';
  static const badges = 'الأوسمة';
  static const levelLabel = 'المستوى';
  static const pointsToNext = 'نقطة للمستوى القادم';
  static const topLevel = 'أعلى مستوى';
  static const totalPointsLabel = 'مجموع النقاط';

  /// Streaks read badly with a bare number, so give Arabic its three forms.
  static String streakDays(int count) {
    if (count == 1) return 'يوم واحد متتالٍ';
    if (count == 2) return 'يومان متتاليان';
    if (count <= 10) return '$count أيام متتالية';
    return '$count يوماً متتالياً';
  }

  static const reminders = 'التذكير اليومي';
  static const reminderOn = 'مفعّل';
  static const reminderOff = 'مغلق';
  static const reminderTime = 'وقت التذكير';
  static const reminderBody = 'لا تنسَ تسجيل عادات اليوم';
  static const reminderNote = 'تذكير محلي على هذا الجهاز فقط.';
  static const googleLink = 'احفظ حسابك';
  static const googleLinkSub =
      'اربط حسابك بجوجل حتى لا تفقد بياناتك إذا غيّرت هاتفك أو حذفت التطبيق.';
  static const googleLinkBtn = 'الربط بجوجل';
  static const googleLinked = 'حسابك مرتبط بجوجل';
  static const continueWithGoogle = 'المتابعة بجوجل';
  static const changeAccount = 'تغيير الحساب';
  static const secureAccountNote =
      'الدخول بجوجل يحفظ بياناتك، ويؤكد بريدك دون خطوات إضافية.';
  static const emailVerified = 'بريد موثّق عبر جوجل';
  static const verifyTitle = 'أكّد بريدك';
  static const verifyBody =
      'أرسلنا رابط تأكيد إلى بريدك. افتحه ثم اضغط «تحققت»، ولن يُطلب منك مرة أخرى.';
  static const verifySend = 'أرسل رابط التأكيد';
  static const verifyCheck = 'تحققت';
  static const verifySent = 'أُرسل رابط التأكيد إلى بريدك';
  static const verifyNotYet =
      'لم يُؤكَّد البريد بعد. افتح الرابط ثم أعد المحاولة.';
  static const phoneSaved = 'يظهر رقمك لأعضاء مجموعاتك';
  static const editInfo = 'تعديل الاسم والرقم';
  static const googleHint =
      'إن كان لديك حساب سابق سنستعيده، وإن لم يكن سننشئ حساباً جديداً.';
  static const googleSwitchTitle = 'هذا الحساب له بيانات سابقة';
  static const googleSwitchBody =
      'حساب جوجل هذا مرتبط بحساب آخر فيه مجموعاتك ونقاطك. هل تريد الدخول إليه؟';
  static const googleSwitchConfirm = 'الدخول إلى الحساب';
  static const googleFailed =
      'تعذّر الربط. تأكد من إعدادات جوجل وحاول مرة أخرى.';
  static const googleNotConfigured = 'الربط بجوجل غير مهيّأ في هذا الإصدار.';
  static const popupBlocked =
      'المتصفح منع نافذة الدخول. اسمح بالنوافذ المنبثقة لهذا الموقع ثم أعد المحاولة.';
  static const reminderDenied =
      'لم يُمنح إذن الإشعارات. يمكنك تفعيله من إعدادات الهاتف.';
  static const groupsCount = 'مجموعات';

  /// Arabic counts do not pluralise like English: 1 is "عضو واحد", 2 is
  /// "عضوان", 3–10 take the plural, 11+ the singular accusative.
  static String materialsCount(int count) {
    if (count == 1) return 'مقرر واحد';
    if (count == 2) return 'مقرران';
    if (count <= 10) return '$count مقررات';
    return '$count مقرراً';
  }

  static String membersLabel(int count) {
    if (count == 1) return 'عضو واحد';
    if (count == 2) return 'عضوان';
    if (count <= 10) return '$count أعضاء';
    return '$count عضواً';
  }

  static const anonymousNote =
      'حسابك محفوظ على هذا الجهاز. لا تحذف التطبيق قبل ربط الحساب.';
  static const deleteAccount = 'حذف حسابي';
  static const deleteAccountSub = 'سيُحذف اسمك وتسجيلاتك نهائياً.';
  static const deleteConfirm = 'هل أنت متأكد؟ لا يمكن التراجع عن هذا الإجراء.';
  static const deleteNote =
      'ستُحذف تسجيلاتك، وستتغيّر نقاط المجموعات في الأسابيع الماضية.';

  // Generic
  static const ok = 'حسناً';
  static const updateTitle = 'تحديث متاح';
  static const updateHowTo =
      'سيُفتح المتصفح لتحميل الملف. ثبّته فوق النسخة الحالية — بياناتك ومجموعاتك تبقى كما هي.';
  static const updateNow = 'تحميل التحديث';
  static const updateLater = 'لاحقاً';
  static const updateFailed = 'تعذّر فتح رابط التحميل.';
  static const upToDate = 'أنت على أحدث نسخة';
  static const versionLabel = 'الإصدار';
  static const privacyPolicy = 'سياسة الخصوصية';
  static const phoneLabel = 'رقم الهاتف';
  static const phoneAdd = 'أضف رقمك';
  static const phoneHint = '+213555123456';
  static const phoneInvalid = 'أدخل الرقم مع رمز الدولة، مثل +213555123456';
  static const phoneNote =
      'اختياري. يراه أعضاء مجموعاتك، ويُستخدم لتذكير القيام.';
  static const logout = 'تسجيل الخروج';
  static const logoutBody =
      'ستُنهي جلستك على هذا الجهاز. يمكنك الدخول مجدداً بحساب جوجل.';
  static const qiyamSection = 'توزيع الاتصال للقيام';
  static const qiyamEnable = 'يتصل عضو ببقية المجموعة';
  static const qiyamEnableSub = 'بالتبناوب، عضو واحد كل ليلة، قبيل وقت القيام.';
  static const qiyamTime = 'وقت القيام';
  static const dutyMine = 'الليلة تتصل أنت بالمجموعة';
  static const dutyOther = 'الليلة يتصل بكم';
  static const dutyNoPhone = 'لا يوجد رقم';
  static const dutyCall = 'اتصال';
  static const dutyCalled = 'تم الاتصال';
  static const dutyDecline = 'لا أستطيع الليلة';
  static const dutyNext = 'التالي';
  static const dutyShowAll = 'عرض الجميع';
  static const dutyCollapse = 'طيّ';
  static const dutyAllCalled = 'تم الاتصال بالجميع';
  static const dutyOf = 'من';
  static const dutyDeclineConfirm =
      'سيُحوَّل الدور إلى العضو التالي، ويُعلم بقية المجموعة. متابعة؟';
  static const dutyAdmin = 'متصل الليلة';
  static const undo = 'تراجع';
  static const privacyPolicyUrl = 'https://sabikou-app.web.app/privacy.html';

  // Challenges
  static const challenges = 'التحديات';
  static const challengesEnabled = 'تحديات المجموعة';
  static const challengesEnabledSub =
      'تحدٍّ جماعي في يوم محدد، مثل الصلاة على النبي ٣٥٠ مرة يوم الجمعة.';
  static const challengeNew = 'تحدٍّ جديد';
  static const materials = 'المقررات';
  static const materialNew = 'مقرر جديد';
  static const materialTitle = 'عنوان المقرر';
  static const materialTitleHint = 'مثال: حلقة تفسير سورة الفاتحة';
  static const materialDetails = 'الوصف (اختياري)';
  static const materialDetailsHint = 'ما الذي نقرأه أو نشاهده؟';
  static const materialLink = 'الرابط';
  static const materialLinkHint = 'https://youtu.be/…';
  static const materialInvalidLink = 'أدخل رابطاً صحيحاً يبدأ بـ https://';
  static const materialPeriod = 'الفترة';
  static const materialDay = 'يوم';
  static const materialWeek = 'أسبوع';
  static const materialDate = 'التاريخ';
  static const materialEmpty = 'لا مقررات بعد';
  static const materialEmptySub =
      'يضيف مشرف المجموعة رابطاً أو فيديو، ويضع له يوماً أو أسبوعاً.';
  static const materialOpen = 'فتح الرابط';
  static const materialDone = 'أنجزته';
  static const materialUndone = 'تراجعت عن الإنجاز';
  static const materialPoint = '+١ نقطة';
  static const materialProgress = 'أتمّه';
  static const materialUpcoming = 'قادم';
  static const materialPast = 'سابق';
  static const materialCreated = 'أُضيف المقرر';
  static const materialUnit = 'مقرر';
  static const materialAdminOnly =
      'المشرفون فقط يضيفون المقررات. اطلب من مشرف مجموعتك إضافة أول مقرر.';
  static const confirmDeleteMaterial =
      'حذف هذا المقرر؟ ستُحذف علامات الإنجاز المرتبطة به.';
  static const materialRemoved = 'حُذف المقرر';
  static const materialLinkFailed = 'تعذّر فتح الرابط.';
  static const challengeTitle = 'عنوان التحدي';
  static const challengeTitleHint = 'مثال: الصلاة على النبي ٣٥٠ مرة';
  static const challengeDetails = 'تفاصيل (اختياري)';
  static const challengeDetailsHint = 'ما المطلوب بالضبط؟';
  static const weight = 'الوزن';
  static const weightHint = 'نقاط لكل إتمام';
  static const challengeWeightHint = 'نقاط تُضاف مرة واحدة عند إتمام العدد';
  static const materialWeightHint = 'نقاط تُضاف عند إنجاز المقرر';
  static String weightPoints(int weight) => '$weight $pointsUnit';
  static const challengeTarget = 'العدد المطلوب';
  static const challengeDays = 'الأيام';
  static const challengeWindow = 'الوقت';
  static const challengeActive = 'مفعّل';
  static const challengeNone = 'لا توجد تحديات بعد.';
  static const challengeDeleteConfirm =
      'حذف هذا التحدي؟ ستبقى التسجيلات السابقة.';
  static const challengeMarkDone = 'تم';
  static const challengeDone = 'أتممته، تقبّل الله';
  static const markAllDone = 'أنهيت';
  static const challengeFinished = 'انتهى';
  static const challengeNobodyYet = 'لم يتمّه أحد بعد';
  static const challengeCompletedBy = 'أتمّه';
  static const reset = 'إعادة';
  static const challengeTargetInvalid = 'أدخل عدداً أكبر من صفر';
  static const challengeWindowInvalid = 'وقت النهاية يجب أن يكون بعد البداية';
  static const challengeAtLeastOneDay = 'اختر يوماً واحداً على الأقل';
  static const challengeDaysConsecutive =
      'لنافذة تمتد أكثر من يوم، اختر أياماً متتالية.';
  static const fromDay = 'من';
  static const toDay = 'إلى';
  static const checkUpdates = 'التحقّق من التحديثات';
  static const errorGeneric = 'حدث خطأ. حاول مرة أخرى.';
  static const retry = 'إعادة المحاولة';
  static const loading = 'جارٍ التحميل…';
  static const done = 'تم';
  static const back = 'رجوع';

  static const slotLabels = <String, String>{
    'night': 'ليل',
    'preDawn': 'قبل الفجر',
    'dawn': 'الفجر',
    'morning': 'صباح',
    'daytime': 'النهار',
    'evening': 'مساء',
    'anytime': 'أي وقت',
  };

  static const slotOrder = <String>[
    'preDawn',
    'dawn',
    'morning',
    'daytime',
    'evening',
    'night',
    'anytime',
  ];

  static const frequencyLabels = <String, String>{
    'daily': daily,
    'weekdays': onDays,
    'weekly': weekly,
  };
}
