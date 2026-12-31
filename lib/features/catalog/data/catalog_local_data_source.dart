import 'package:drift/drift.dart';
import 'package:saydaliati/core/offline/cache/entity_cache.dart';
import 'package:saydaliati/core/offline/cache/json_entity_cache.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';
import 'package:saydaliati/features/catalog/data/catalog_item_dto.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';

/// فاصلٌ بين أسماء الصنف داخل العمود المفهرَس `name`.
///
/// حرفُ تحكّمٍ (U+0001) لا يَرِد في اسم دواء، فيُسترجَع كلُّ اسمٍ على حدة من
/// العمود. وكان الفاصل فراغاً، فتندمج الأسماء الأربعة في نصٍّ واحد لا يُفكّ —
/// ولم يكن أمام مطابقة «مضافٌ إلى أدويتي» إلا فكُّ ٢٢٫٥ ألف حمولة JSON لتقرأ
/// حقولاً هي في العمود أصلاً.
///
/// البحث النصّي لا يتأثّر: `LIKE '%term%'` يرى الفاصل حرفاً كغيره، ومصطلحٌ
/// يمتدّ عبر اسمين لم يكن يُطابِق عبر الفراغ بمعنى مفيد أصلاً.
const catalogNameSeparator = '\u0001';

/// On-device mirror of the GLOBAL catalog (raw wire maps). It is tenant-independent
/// (the catalog is the same for everyone), so it is cached under a fixed 'global'
/// key — synced once per device, not per account. The indexed `name` column packs
/// all searchable names (arabic/latin/generic) so offline substring search covers
/// them; `code` is the barcode for offline scan lookup.
class CatalogLocalDataSource {
  CatalogLocalDataSource({required AppDatabase db})
    : _db = db,
      _cache = jsonEntityCache(
        db: db,
        tenantId: 'global',
        entityType: 'catalog',
        nameOf: (m) => [
          m['brandName'],
          m['brandNameArabic'],
          m['foreignName'],
          m['genericName'],
        ].where((e) => e != null).join(catalogNameSeparator),
        codeOf: (m) => m['barcode'] as String?,
        // Index the manufacturer so companies (الشركات) can be grouped and
        // filtered offline without decoding every payload.
        parentOf: (m) => (m['manufacturerName'] ?? '').toString(),
      );

  final EntityCache<Map<String, dynamic>> _cache;

  /// القاعدةُ نفسُها — لأختام الكاتلوغ في [SyncMetaEntries]. الكاتلوغُ مرآةٌ
  /// عامّة (`tenantId: 'global'`) فأختامُه كذلك.
  final AppDatabase _db;

  static const String _tenant = 'global';

  Future<int> count() => _cache.count();

  /// كامل الكاتلوغ المحلي مفكوكاً — لمطابقة «المضاف إلى أدويتي» بالاسم
  /// والشركة حين لا باركود (العمود المفهرَس للاسم مُدمَجٌ للبحث النصّي فقط،
  /// لا يصلح لمطابقة حقلٍ بعينه). نفس ما تحمّله شاشة «تصفّح الكل» أصلاً.
  /// مفاتيحُ المطابقة لكل صنف — من الأعمدة المفهرَسة وحدها، بلا فكّ حمولة.
  ///
  /// `name` يُفكّ بـ[catalogNameSeparator] إلى أسماء الصنف، و`code` باركوده
  /// (قد يحمل عدّة رموز بفواصل)، و`parentId` شركتُه. وهي كلُّ ما تحتاجه
  /// مطابقةُ «مضافٌ إلى أدويتي».
  Future<List<({String? name, String? code, String? parentId})>> matchKeys() =>
      _cache.indexedKeys();

  Future<List<CatalogItem>> allItems() async {
    // 22.5 ألف حمولة تُفكّ على عازلٍ خلفي لا على خيط الواجهة (أ6) —
    // قياسُ المشروع: 331ms فكًّا على الخيط الرئيسي لحظةَ فتح التصفح.
    final rows = await _cache.getAllRawDecoded();
    return rows.map(CatalogItemDto.fromJson).toList()..sort(CatalogItem.byRank);
  }

  Future<DateTime?> lastPulledAt() => _cache.lastPulledAt();
  Future<void> markPulled() => _cache.markPulled();
  Future<void> upsertAll(List<Map<String, dynamic>> items) =>
      _cache.upsertAll(items);
  Future<void> clear() => _cache.replaceAll(const []);

  /// مؤشّرُ المزامنة التفاضلية `(since, sinceId)` وحفظُه.
  Future<({DateTime since, String? sinceId})?> cursor() => _cache.cursor();
  Future<void> saveCursor(DateTime since, String? sinceId) =>
      _cache.saveCursor(since, sinceId);

  /// يمحو المؤشّر — تبدأ المرآةُ من أوّل الكاتلوغ.
  Future<void> clearCursor() => _cache.clearCursor();

  /// **ختمان لا ختم:** متى حدّثنا نحن، ومتى تحدّث الكاتلوغُ عند الخادم.
  ///
  /// الفرقُ بينهما هو الجواب عن «هل أنا متأخّر؟» بلا سؤال الشبكة: ختمُ الخادم
  /// يُحفظ كما جاء من `check-update`، وختمُنا وقتُ آخر سحبةٍ نجحت. ومؤشّرُ
  /// المزامنة ([cursor]) ثالثٌ غيرُهما: هو `UpdatedOn` آخرِ صنفٍ طُبِّق، لا
  /// وقتٌ بالساعة.
  Future<DateTime?> lastSyncedAt() => _stamp(_kSynced);
  Future<void> saveLastSyncedAt(DateTime at) => _saveStamp(_kSynced, at);

  Future<DateTime?> serverUpdatedAt() => _stamp(_kServer);
  Future<void> saveServerUpdatedAt(DateTime at) => _saveStamp(_kServer, at);

  static const String _kSynced = 'catalog:synced';
  static const String _kServer = 'catalog:server';

  Future<DateTime?> _stamp(String key) async {
    final row = await (_db.select(_db.syncMetaEntries)
          ..where((t) => t.key.equals(key) & t.tenantId.equals(_tenant)))
        .getSingleOrNull();
    return row == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(row.lastPullAt);
  }

  Future<void> _saveStamp(String key, DateTime at) async {
    await _db.into(_db.syncMetaEntries).insertOnConflictUpdate(
          SyncMetaEntriesCompanion.insert(
            key: key,
            tenantId: _tenant,
            lastPullAt: at.millisecondsSinceEpoch,
          ),
        );
  }

  /// يُسقط صنفاً من المرآة — صنفٌ أُرشِف على الخادم يصل في الفرق بـ
  /// `isActive = false` لا بصمتٍ، فيُحذف بدل أن يبقى معروضاً للبيع.
  Future<void> removeById(String id) => _cache.removeById(id);

  /// الحمولةُ الخام لصنفٍ بمعرّفه — لمقارنة سعره قبل أن يُكتب فوقه.
  Future<Map<String, dynamic>?> getRaw(String id) => _cache.getById(id);

  /// Offline search by name/barcode (capped). Empty term → a browsable first
  /// page (so the catalog tab shows drugs immediately, like the online path),
  /// never all ~22.5k decoded rows at once.
  Future<List<CatalogItem>> search(String term, {int limit = 100}) async {
    final t = term.trim();
    final rows = t.isEmpty
        ? await _cache.page(limit: limit, first: AppDatabase.catalogRank)
        : await _cache.search(t, limit: limit);
    return rows.map(CatalogItemDto.fromJson).toList()..sort(CatalogItem.byRank);
  }

  /// A page of the whole mirror (for lazy "browse all" scrolling) so the user
  /// can reach every one of the ~22.5k drugs without decoding them all at once.
  Future<List<CatalogItem>> page({
    required int limit,
    required int offset,
  }) async {
    final rows = await _cache.page(
      limit: limit,
      offset: offset,
      first: AppDatabase.catalogRank,
    );
    return rows.map(CatalogItemDto.fromJson).toList();
  }

  /// Exact offline barcode lookup (for scanning without network).
  ///
  /// مطابقةٌ تامّة على الفهرس أولاً (بحثُ موضع — يصيب الصنفَ أحاديَّ
  /// الباركود وهو الغالب)، فإن أخفقت سقطنا إلى بحثٍ محدود للصنف متعدّدِ
  /// الباركودات (code بفواصل) بتحقّق الرموز. كانت كلُّ مسحةٍ لا تصيب
  /// «أدويتي» في منتصف البيع تمسح المرآةَ كلَّها (٢٢٫٥ ألف حمولة) بلا سقف.
  Future<CatalogItem?> byBarcode(String barcode) async {
    final needle = barcode.trim();
    if (needle.isEmpty) return null;
    final exact = await _cache.byCode(needle);
    if (exact != null) return CatalogItemDto.fromJson(exact);
    final rows = await _cache.search(needle, limit: 25);
    for (final m in rows) {
      // الصنف قد يحمل عدّة باركودات مفصولة بفواصل (عبوات مختلفة).
      final tokens = (m['barcode'] ?? '').toString().split(',');
      if (tokens.any((t) => t.trim() == needle)) {
        return CatalogItemDto.fromJson(m);
      }
    }
    return null;
  }

  /// Offline manufacturers (الشركات) with their drug counts, from the indexed
  /// `parentId` column — no payloads decoded.
  Future<List<CatalogManufacturer>> manufacturers() async {
    final groups = await _cache.groupByParent();
    return groups
        .map((g) => CatalogManufacturer(name: g.name, count: g.count))
        .toList();
  }

  /// Offline: all catalog items of one manufacturer.
  Future<List<CatalogItem>> byManufacturer(
    String manufacturer, {
    int limit = 1000,
  }) async {
    final rows = await _cache.byParent(manufacturer, limit: limit);
    return rows.map(CatalogItemDto.fromJson).toList()..sort(CatalogItem.byRank);
  }
}

extension CatalogMedicineMatch on CatalogLocalDataSource {
  /// صنفُ الكاتلوغ الذي يقابل دواءً في مخزون الصيدلية، أو null.
  ///
  /// الباركود أوّلاً لأنه معرّف. والاسمُ احتياطٌ لما لا يطابقه باركود، بمطابقةٍ
  /// تامّة ونتيجةٍ وحيدة: عبوتان بالاسم نفسه لهما سعران، واختيارُ إحداهما
  /// تخمينٌ يعرض سعراً ليس لهذا الدواء.
  Future<CatalogItem?> matchMedicine({
    required List<String> barcodes,
    required String name,
    String? manufacturer,
  }) async {
    for (final code in barcodes) {
      final hit = await byBarcode(code);
      if (hit != null) return hit;
    }
    final key = _nameKey(name);
    if (key.isEmpty) return null;
    final company = _nameKey(manufacturer ?? '');
    final hits = (await search(name, limit: 100))
        .where((i) =>
            _nameKey(i.brandName) == key || _nameKey(i.brandNameArabic) == key)
        .where((i) => company.isEmpty || _nameKey(i.manufacturerName) == company)
        .toList();
    return hits.length == 1 ? hits.single : null;
  }

  static String _nameKey(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}
