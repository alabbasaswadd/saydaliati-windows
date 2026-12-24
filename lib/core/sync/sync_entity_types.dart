/// أسماء الأنواع المُزامَنة. هي نفسها أسماء جداول الكاش المحلّي
/// ([EntityCache.entityType]) وأسماءُ مسارات الخادم (`/Sync/{type}`) — اسمٌ
/// واحد في الأطراف الثلاثة، فلا جدولَ ترجمةٍ بينها يتخلّف أحدُ طرفيه.
abstract final class SyncEntityTypes {
  const SyncEntityTypes._();

  static const String medicines = 'medicines';
  static const String stocks = 'stocks';
  static const String customers = 'customers';
  static const String categories = 'categories';
  static const String units = 'units';
  static const String currencies = 'currencies';

  /// دليلُ الحسابات. لا يُسحب تفاضلياً (لا `/Sync/accounts` على الخادم)،
  /// لكنّه يُعاد تخزينه كاملاً كغيره — فهو مطلوبٌ في كلّ سندٍ وفاتورةٍ آجلة.
  static const String accounts = 'accounts';

  /// الكاتلوغ العامّ. مرآةٌ مشتركة بين الصيدليات كلِّها (لا بياناتِ مستأجر)،
  /// ومؤشّرُه ومسارُه غيرُ مؤشّرات هذه الأنواع.
  static const String catalog = 'catalog';

  /// إعلانُ «تغيّرت الصلاحيات» — بلا فرقٍ يُسحب: لا جدولَ كاش ولا مؤشّرَ
  /// له، ومعالجتُه إبطالُ `/auth/me` وقوائمِ الإدارة فحسب. بدونه كان المنحُ
  /// لا يصل الواجهةَ أبداً (403 وحدها تُبطل الكاش، والمنحُ لا يولّدها).
  static const String permissions = 'permissions';

  /// أنواعُ إعلانٍ بلا فرق — تُعالَج بإبطالٍ مباشر في
  /// `LiveSyncController._onAnnouncement` ولا تدخل طابورَ السحب.
  static const List<String> announceOnly = [permissions];

  /// ترتيبُ السحب عند الفتح: ما تعتمد عليه الشاشاتُ أوّلاً.
  static const List<String> all = [
    currencies,
    units,
    categories,
    medicines,
    stocks,
    customers,
  ];

  /// ما يُعاد تخزينه محلّياً بطلبِ المستخدم — [all] وما لا سحبَ تفاضلياً له.
  ///
  /// الترتيبُ ترتيبُ العرض في القائمة أيضاً: الأصغرُ والأكثرُ اعتماداً عليه
  /// أوّلاً، والكاتلوغُ العامّ آخراً لأنه أثقلُها بفارقٍ بعيد.
  static const List<String> restorable = [
    currencies,
    units,
    categories,
    medicines,
    stocks,
    customers,
    accounts,
    catalog,
  ];
}
