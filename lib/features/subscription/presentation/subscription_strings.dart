import 'package:saydaliati/features/subscription/plan_access.dart';

/// نصوصُ شاشة «باقتي».
abstract final class SubscriptionStrings {
  const SubscriptionStrings._();

  static const String title = 'باقتي';
  static const String titleHint = 'باقتك الحالية وكل الباقات';
  static const String currentPlan = 'باقتك الحالية';
  static const String usage = 'استخدامك';
  static const String allPlans = 'الباقات';
  static const String compare = 'مقارنة كاملة';
  static const String monthly = 'شهري';
  static const String yearly = 'سنوي';
  static const String perMonth = 'شهرياً';
  static const String perYear = 'سنوياً';
  static const String free = 'مجانية';
  static const String freeForever = 'دائماً، بلا اشتراك';
  static const String unlimited = 'بلا حد';
  static const String soon = 'قريباً';
  static const String included = 'مشمولة';
  static const String notIncluded = 'غير مشمولة';
  static const String noEnd = 'بلا تاريخ انتهاء';
  static const String renew = 'جدّد الاشتراك';
  static const String gift = 'هدية مجانية';
  static const String active = 'نشطة';
  static const String trialing = 'تجريبية';
  static const String pastDue = 'انتهت المدة';
  static const String expired = 'انتهى الاشتراك';
  static const String openWhatsAppFailed = 'تعذّر فتح واتساب';
  static const String unavailableTitle = 'الباقات غير متاحة الآن';
  static const String unavailable =
      'لم تصل هذه الميزة إلى الخادم بعد. جرّب لاحقاً.';

  static const String notInPlan = 'هذه الميزة غير متاحة في باقتك الحالية.';
  static const String seePlans = 'عرض الباقات';
  static const String later = 'لاحقاً';
  static const String recheck = 'تحقّق من الاشتراك';
  static const String stillLocked = 'باقتك الحالية لا تشمل نسخة ويندوز بعد.';

  /// [serverName]: اسمُ ميزةٍ أُضيفت بعد نشر هذه النسخة، كما يرسله الخادم.
  static String featureTitle(String? key, [String? serverName]) => switch (key) {
        PlanKeys.export => 'تصدير التقارير',
        PlanKeys.accounts => 'إضافة مستخدم',
        PlanKeys.salesAlerts => 'إشعار مبيعات المستخدمين',
        PlanKeys.advisorChat => 'المستشار الذكي',
        PlanKeys.analyzers => 'محلّل المخزون',
        PlanKeys.accounting => 'محلّل المحاسبة',
        PlanKeys.windows => 'نسخة ويندوز',
        PlanKeys.netPrices => 'أسعار النت',
        PlanKeys.accountStatement => 'كشف حساب',
        _ => serverName ?? 'غير متاح في باقتك',
      };

  static String featureMessage(String? key) => switch (key) {
        PlanKeys.export =>
          'تصدير التقارير وكشوف الحساب إلى PDF و Excel غير متاح في باقتك الحالية.',
        PlanKeys.salesAlerts =>
          'وصول إشعار عند كل بيعة أو مصروف يسجّله مستخدموك غير متاح في باقتك الحالية.',
        PlanKeys.advisorChat =>
          'يجيبك عن مبيعاتك ومخزونك وأرباحك من أرقام صيدليتك. غير متاح في باقتك الحالية.',
        PlanKeys.analyzers =>
          'توقّع النفاد وتحليل الصلاحية ودقّة التوقعات غير متاحة في باقتك الحالية.',
        PlanKeys.accounting =>
          'تحليل الأرباح والهوامش وفحص الفواتير غير متاح في باقتك الحالية.',
        PlanKeys.windows =>
          'العمل من برنامج الحاسوب غير متاح في باقتك الحالية. بياناتك محفوظة، ويمكنك المتابعة من تطبيق الهاتف.',
        PlanKeys.netPrices =>
          'سعر النت وهامش الربح عليه، واقتراحه سعراً للشراء في فواتيرك، غير متاحة في باقتك الحالية.',
        PlanKeys.accountStatement =>
          'اختيار الصندوق أو أي حساب، ومعرفة ما دخل إليه وما خرج منه وكم صار رصيده، غير متاح في باقتك الحالية.',
        _ => notInPlan,
      };

  static const String welcomeIntro =
      'خذ دقيقة لتعرف ما الذي صار متاحاً لك، ميزةً ميزة.';
  static const String welcomeAlsoTitle = 'ومعك أيضاً';
  static const String welcomeSoonTitle = 'قادم إلى باقتك قريباً';
  static const String welcomeWhere =
      'تجد كل هذا في أي وقت داخل «$title».';
  static const String welcomeStart = 'اعرض المزايا';
  static const String welcomeNext = 'التالي';
  static const String welcomeBack = 'السابق';
  static const String welcomeSkip = 'تخطّي';
  static const String welcomeDone = 'ابدأ الاستخدام';
  static String welcomeTitle(String plan) => 'باقة $plan صارت فعّالة';
  static String welcomeFeatures(String plan) => 'مزايا باقة $plan';

  static String unlockedBy(String plan) => 'تجدها في باقة $plan';
  static String availableIn(String plan) => 'متاح في باقة $plan';

  static const String netSuggested = 'سعر النت، مقترح لك ويمكنك تعديله';
  static const String netUse = 'استخدمه';
  static const String netUpsellBody =
      'يُكتب هنا وحده بدل أن تبحث عنه. اضغط لترى الباقة.';
  static String netIs(String amount) => 'سعر النت $amount';
  static String netForThisMedicine(String? plan) => plan == null
      ? 'سعر النت لهذا الدواء متاح في باقة أعلى'
      : 'سعر النت لهذا الدواء متاح في باقة $plan';
  static String netForInvoice(String? plan) => plan == null
      ? 'سعر النت لأصناف في هذه الفاتورة متاح في باقة أعلى'
      : 'سعر النت لأصناف في هذه الفاتورة متاح في باقة $plan';
  static String accountsFull(int limit) => limit <= 1
      ? 'باقتك الحالية بحساب واحد. رقِّ اشتراكك لإضافة مستخدمين.'
      : 'بلغت حدّ الحسابات في باقتك ($limit). رقِّ اشتراكك لإضافة المزيد، أو عطّل حساباً لا يُستعمل.';

  static String everythingIn(String plan) => 'كل ما في $plan، وأيضاً:';
  static String request(String plan) => 'اطلب باقة $plan';
  static String usedOf(int used, int limit) => '$used من $limit';
  static String endsOn(DateTime d) => 'تنتهي ${date(d)}';
  static String graceUntil(DateTime d) => 'مزاياك مستمرة حتى ${date(d)}';
  static String expiredOn(String plan, DateTime? d) =>
      d == null ? 'انتهى اشتراك $plan' : 'انتهى اشتراك $plan في ${date(d)}';
  static String equalsMonthly(String price) => 'أي $price شهرياً';
  static String orYearly(String price) => 'أو $price سنوياً';
  static String resets(DateTime d) => 'تتجدّد ${date(d)}';

  static String date(DateTime d) => '${d.day}/${d.month}/${d.year}';

  static String daysLeft(int n) => switch (n) {
        <= 0 => 'ينتهي اليوم',
        1 => 'يبقى يوم واحد',
        2 => 'يبقى يومان',
        _ when n % 100 >= 3 && n % 100 <= 10 => 'يبقى $n أيام',
        _ => 'يبقى $n يوماً',
      };

  static String save(int months) => switch (months) {
        1 => 'وفّر شهراً',
        2 => 'وفّر شهرين',
        _ => 'وفّر $months أشهر',
      };

  static String requestMessage(String plan, String period, String pharmacy) =>
      'مرحباً، أرغب بالاشتراك في باقة $plan ($period)'
      '${pharmacy.isEmpty ? '' : ' لصيدلية $pharmacy'}.';
}
