import 'package:dio/dio.dart';

/// مفتاحُ حداثةٍ للمصنّعين — ليسوا نوعَ مزامنةٍ في SyncEntityTypes، لكن
/// قائمتَهم تُخزَّن وتُقرأ بنفس النمط فتحتاج مفتاحاً في هذا السجل.
const String kManufacturersCacheType = 'manufacturers';

/// سجلُّ حداثة الكاش في الذاكرة — قلبُ «cache-first بعتبة عمر» (أ2 في
/// تدقيق 2026-12-24).
///
/// **المشكلة التي يحلّها:** مزوّداتُ القوائم كانت network-first، فكلُّ
/// إبطالٍ — وأكثرُه يعقب مزامنةً تفاضلية كتبت الكاشَ للتوّ — يسحب القائمةَ
/// كاملةً من الشبكة ويُلغي توفيرَ الدلتا. ومتى تجلب المستودعاتُ من الكاش
/// يلزم جوابٌ صادق عن «هل الكاش مكتمل الآن؟».
///
/// **العقد:** [stamp] لا يضعه إلا مَن جعل الكاشَ مطابقاً للخادم فعلاً —
/// سحبٌ كامل نجح، أو مزامنةٌ تفاضلية طبّقت فرقَها (وسحبةٌ فارغة تأكيدُ
/// تطابقٍ لا أقلّ). و[expire] يضعه كلُّ ما قد يغيّر الخادمَ دون الكاش —
/// وتضمنه [CacheFreshnessInterceptor] عند **كل** كتابة HTTP ناجحة، فلا
/// شاشةَ تُنسى: ما مِن POST/PUT/PATCH/DELETE يفلت من عميل Dio الواحد.
///
/// في الذاكرة عمداً لا في SQLite: الغرضُ امتصاصُ عاصفة الإبطالات داخل
/// الجلسة نفسِها، وبعد إعادة التشغيل تُعاد المزامنةُ على كل حال.
abstract final class CacheFreshness {
  /// أطولُ من سلسلة الإبطالات التي تعقب عمليةً واحدة، وأقصرُ من أن تشيخ
  /// فيها قائمةُ صيدلية — نفسُ عتبة MedicineCatalog المجرَّبة.
  static const Duration ttl = Duration(minutes: 2);

  static final Map<String, DateTime> _syncedAt = {};
  static final Map<String, DateTime> _dirtyAt = {};

  /// «الكاشُ الآن مطابقٌ للخادم» — من سحبٍ كامل نجح أو دلتا طُبّقت.
  static void stamp(String entityType) =>
      _syncedAt[entityType] = DateTime.now();

  /// «كتابةٌ مسّت هذا النوعَ على الخادم» — القراءةُ التالية من الشبكة.
  static void expire(String entityType) =>
      _dirtyAt[entityType] = DateTime.now();

  /// طازجٌ: خُتم خلال [ttl] ولم تَعقُب الختمَ كتابة.
  static bool isFresh(String entityType) {
    final synced = _syncedAt[entityType];
    if (synced == null) return false;
    if (DateTime.now().difference(synced) >= ttl) return false;
    final dirty = _dirtyAt[entityType];
    return dirty == null || dirty.isBefore(synced);
  }

  /// عند الخروج: الحسابُ التالي يبدأ بلا أيّ افتراض حداثة.
  static void clear() {
    _syncedAt.clear();
    _dirtyAt.clear();
  }
}

/// الأنواعُ التي تمسّها كتابةٌ على [path] — بمقطع المتحكم الأول بعد
/// `/pharmacy-api/`. التوسيعُ هنا رخيص (سحبةٌ زائدة واحدة)، والتضييقُ
/// الخاطئ شاشةٌ تعرض قائمةً ناقصة — فالخريطةُ تميل عمداً إلى التوسيع:
/// المشتريات والمخزونُ يُسقطان الأدويةَ أيضاً لأن الخادم يعيد حسابَ كلفة
/// الدواء من دفعاته.
Set<String> cacheTypesTouchedByWrite(String path) {
  const marker = '/pharmacy-api/';
  final i = path.indexOf(marker);
  final rest = i < 0 ? path : path.substring(i + marker.length);
  final seg = rest.split('/').first.split('?').first;
  return switch (seg) {
    // البيع والشراء والتسديد تُرحَّل قيوداً فتُغيّر أرصدةَ الحسابات.
    'Sale' || 'SaleReturn' => const {'stocks', 'accounts'},
    'Purchase' ||
    'PurchaseReturn' ||
    'OpeningBalance' =>
      const {'stocks', 'medicines', 'accounts'},
    'Stock' ||
    'DamagedGoods' ||
    'MedicineCatalog' =>
      const {'stocks', 'medicines'},
    'Medicine' => const {'medicines'},
    'Customer' => const {'customers'},
    'Category' => const {'categories'},
    'Manufacturer' => const {kManufacturersCacheType},
    'MedicineUnit' => const {'units'},
    'Currency' => const {'currencies'},
    'Account' ||
    'Ledger' ||
    'Voucher' ||
    'Expense' ||
    'ExpenseCategory' =>
      const {'accounts'},
    _ => const <String>{},
  };
}

/// يُسقط حداثةَ الأنواع الممسوسة عند **كل** كتابة HTTP ناجحة — نقطةُ خنقٍ
/// واحدة بدل مطاردة عشرات الصفحات التي تكتب ثم تُبطل: ما مِن كتابةٍ تفلت
/// من عميل Dio.
class CacheFreshnessInterceptor extends Interceptor {
  const CacheFreshnessInterceptor();

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    if (response.requestOptions.method.toUpperCase() != 'GET') {
      for (final type in cacheTypesTouchedByWrite(response.requestOptions.path)) {
        CacheFreshness.expire(type);
      }
    }
    handler.next(response);
  }
}
