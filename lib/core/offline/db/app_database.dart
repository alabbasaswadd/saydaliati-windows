import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// A generic cache row for reference/catalog data (products, categories, units,
/// suppliers, …). The full wire DTO is kept as JSON in [payloadJson] so we reuse
/// each feature's existing `fromJson/toJson`; [name]/[code]/[parentId] are
/// lightweight indexed columns for offline search and filtering without decoding
/// JSON. Everything is scoped by [tenantId].
///
/// **الفهارس ليست زينة هنا.** المفتاح الأساسي `(entityType, id, tenantId)`
/// يُفيد قراءةَ صفٍّ بمعرّفه لا غير: كلُّ استعلامٍ آخر يُصفّي بـ
/// `(entityType, tenantId)` بلا `id`، وجميعُ صفوف الكاتلوغ تحمل النوع نفسه —
/// فبادئةُ المفتاح لا تستبعد صفّاً واحداً ويُمسَح الجدول كلُّه (٢٢٫٥ ألف
/// صفّ) في كل مرّة.
///
/// وكان التوثيق هنا يصف الأعمدة بأنها «مفهرَسة» ولا فهرس في الجدول أصلاً.
///
/// والتعريفُ هنا يبني فهارسَ القاعدة الجديدة؛ أما القائمةُ فتُضمَن عند كل
/// فتحة في [AppDatabase._ensureIndexes] بالأسماء والأعمدة نفسها.
///
/// قياسٌ على ٢٢٫٥ ألف صفّ (قبل ← بعد): العدّ 15ms ← 0 · صفحة 8ms ← 0 ·
/// أصناف شركة 5ms ← 0 · باركود 5ms ← 0 · تجميع الشركات 13ms ← 8ms.
@TableIndex(name: 'cache_scope', columns: {#entityType, #tenantId})
@TableIndex(name: 'cache_parent', columns: {#entityType, #tenantId, #parentId})
@TableIndex(name: 'cache_code', columns: {#entityType, #tenantId, #code})
class CacheEntries extends Table {
  /// The entity family (e.g. products, categories, units).
  TextColumn get entityType => text()();
  TextColumn get id => text()();
  TextColumn get tenantId => text()();
  TextColumn get name => text().nullable()();
  TextColumn get code => text().nullable()();
  TextColumn get parentId => text().nullable()();
  TextColumn get payloadJson => text()();
  IntColumn get syncedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {entityType, id, tenantId};
}

/// The write queue. Each row is one pending create/update the app will POST/PUT
/// when it is online. [id] is the client-generated entity GUID (so re-sending is
/// idempotent), and [payloadJson] is the exact request body to send.
class OutboxEntries extends Table {
  TextColumn get id => text()();
  TextColumn get tenantId => text()();

  /// A label for the operation, e.g. createSale | updateProduct.
  TextColumn get kind => text()();
  TextColumn get payloadJson => text()();

  /// Another outbox id that must sync first (e.g. a sale targeting an offline
  /// product create).
  TextColumn get dependsOn => text().nullable()();

  /// pending | syncing | failed | done.
  TextColumn get status => text().withDefault(const Constant('pending'))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();

  /// Business-error code from the API (match by code, never by text).
  TextColumn get serverErrorCode => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Bookkeeping for the last successful catalog pull, per type and tenant.
class SyncMetaEntries extends Table {
  /// The cached entity type (products, categories, …).
  TextColumn get key => text()();
  TextColumn get tenantId => text()();
  IntColumn get lastPullAt => integer()();

  /// كاسرُ تعادلِ المزامنة التفاضلية (معرّفُ آخر صفٍّ في الصفحة)، مقروناً
  /// بـ[lastPullAt] وهو عندئذٍ `UpdatedOn` ذلك الصفّ لا وقتَ سحبٍ بالساعة.
  ///
  /// للكاتلوغ العام وحده: مؤشّرُه `(since, sinceId)` يُعاد إلى
  /// `/MedicineCatalog/sync`، فحدُّ صفحةٍ يقع داخل دفعةٍ متعادلة التوقيت لا
  /// يُسقط صفوفاً. وبقيّةُ الأنواع مؤشّرُها رقمٌ متسلسل يُحفظ في
  /// [SyncCursorStore]، و[lastPullAt] عندها وقتُ سحبٍ عاديّ.
  TextColumn get cursorId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {key, tenantId};
}

@DriftDatabase(tables: [CacheEntries, OutboxEntries, SyncMetaEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 3;

  /// ترقيتان: فهارسُ [CacheEntries] (٢)، وعمودُ كاسرِ التعادل في
  /// [SyncMetaEntries] (٣). لا تُمَسُّ بيانات في أيٍّ منهما.
  ///
  /// **وكلتاهما تُنفَّذ بما يحتمل أن يكون قد نُفِّذ.** كان هنا أن
  /// «`IF NOT EXISTS` ضمناً عبر `m.create`» وليس كذلك: `m.create` تُصدر
  /// `CREATE INDEX` مجرّدةً فترمي «index already exists». وملفٌّ يحمل الأثر
  /// ورقمَ مخطّطٍ أقدم ليس فرضاً نظرياً — ترقيةٌ انقطعت بعد `ALTER TABLE`
  /// وقبل كتابة الرقم تتركه كذلك، ونسخةٌ احتياطية تُستعاد كذلك. ورميُها
  /// يقع عند **كل** فتحة: تطبيقٌ لا يُقلع، لا ترقيةٌ تفوت.
  ///
  /// فالفهارس تُضمَن عند كل فتحة بـ`IF NOT EXISTS` (تُصيب كلَّ جهازٍ مهما
  /// كان رقمُ مخطّطه)، والعمودُ يُسأل عن وجوده قبل إضافته.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 3 && !await _hasColumn('sync_meta_entries', 'cursor_id')) {
        await m.addColumn(syncMetaEntries, syncMetaEntries.cursorId);
      }
    },
    beforeOpen: (details) => _ensureIndexes(),
  );

  /// فهارسُ [CacheEntries] — بأسمائها وأعمدتها كما في `@TableIndex` أعلاه،
  /// فالقاعدةُ الجديدة (`createAll`) والقديمةُ (هنا) تنتهيان إلى الشيء نفسه.
  Future<void> _ensureIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS cache_scope '
      'ON cache_entries (entity_type, tenant_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS cache_parent '
      'ON cache_entries (entity_type, tenant_id, parent_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS cache_code '
      'ON cache_entries (entity_type, tenant_id, code)',
    );
    // الفهرس الغطائي للبحث: يحمل name وcode وid كلّها فمسحةُ `%term%` تمسح
    // الفهرسَ ولا تلمس صفًّا — كانت تقرأ payload_json لكلّ صنف. يُنشأ هنا
    // وحده (لا @TableIndex فوق الجدول): إضافتُه هناك تستلزم توليد كود،
    // وهذه الدالة تُنفَّذ عند كل فتحةٍ فتضمنه للقواعد الجديدة والقديمة سواء.
    await customStatement(
      'CREATE INDEX IF NOT EXISTS cache_search '
      'ON cache_entries (entity_type, tenant_id, name, code, id)',
    );
    // فهرسُ تعبيرٍ لا عمودٌ جديد: يُبنى من الحمولات الموجودة على كلّ جهاز بلا
    // هجرةٍ ولا إعادة تنزيل، وجزئيٌّ على الكاتلوغ وحده.
    // الاسمُ يتغيّر مع التعبير: `IF NOT EXISTS` ينظر إلى الاسم وحده.
    await customStatement('DROP INDEX IF EXISTS cache_entries_catalog_rank');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS cache_entries_catalog_price_rank '
      'ON cache_entries (entity_type, tenant_id, $_catalogRankSql, name, id) '
      "WHERE entity_type = 'catalog'",
    );
  }

  /// رتبةُ الصنف في تصفّح الكاتلوغ: ما له سعرُ نت أوّلاً، وفي كلّ قسمٍ ما يبدأ
  /// اسمُه بالعربية قبل اللاتينيّ — فرزُ الاسم وحده يضع الحروف اللاتينية أوّلاً.
  ///
  /// نصٌّ واحد للفهرس وللاستعلام: SQLite يستعمل فهرسَ التعبير حين يطابقه
  /// التعبيرُ في السؤال، وأيُّ اختلافٍ يردّه إلى مسحٍ وفرزٍ للجدول كلّه.
  static const String _catalogRankSql =
      "((CASE WHEN json_extract(payload_json, '\$.pricePharmacist') > 0 "
      "OR json_extract(payload_json, '\$.netPrice') > 0 "
      'THEN 0 ELSE 2 END) + '
      "(CASE WHEN (name >= '\u0621' AND name < '\u064B') "
      "OR (json_extract(payload_json, '\$.brandNameArabic') >= '\u0621' "
      "AND json_extract(payload_json, '\$.brandNameArabic') < '\u064B') "
      'THEN 0 ELSE 1 END))';

  static const Expression<int> catalogRank =
      CustomExpression<int>(_catalogRankSql);

  /// هل يحمل الجدولُ هذا العمود؟ `PRAGMA table_info` يُعدّد أعمدة الجدول
  /// باسمها، وهو السؤال الوحيد الذي يسبق إضافةَ عمودٍ في SQLite.
  Future<bool> _hasColumn(String table, String column) async {
    final rows = await customSelect("PRAGMA table_info('$table')").get();
    return rows.any((row) => row.read<String>('name') == column);
  }

  /// Opens (or creates) the on-device SQLite store. `drift_flutter` handles the
  /// platform-specific path and native libraries. On the web it needs the
  /// `web` options pointing at the drift worker + sqlite3 WASM assets, which
  /// ship in `web/` (served next to the app, relative to its base href).
  static QueryExecutor _open() => driftDatabase(
    name: 'saydaliati_offline',
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
    ),
  );
}
