import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';

/// ترقيةُ القاعدة على ملفٍّ قائمٍ فيه بيانات.
///
/// القاعدةُ الجديدة تُنشأ كاملةً من `onCreate`، فاختبارُها لا يُثبت شيئاً عن
/// جهاز مستخدمٍ قائم: هناك تجري `onUpgrade` على ملفٍّ فيه ٢٢ ألف صفّ، وفشلُها
/// يعني تطبيقاً لا يُقلع. فالمختبَرُ هنا هو المسار نفسه: ملفٌّ بإصدارٍ أقدم،
/// يُفتَح بالمخطّط الجديد، فيجب أن تُنشأ الفهارس ويُضاف عمودُ كاسر التعادل
/// وتبقى البيانات.
void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('saydaliati_migration');
    file = File('${dir.path}/test.sqlite');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<Set<String>> indexesOf(AppDatabase db) async {
    final rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND tbl_name = 'cache_entries' AND name NOT LIKE 'sqlite_%'",
        )
        .get();
    return {for (final r in rows) r.read<String>('name')};
  }

  Future<bool> hasCursorId(AppDatabase db) async {
    final rows = await db
        .customSelect("PRAGMA table_info('sync_meta_entries')")
        .get();
    return rows.any((r) => r.read<String>('name') == 'cursor_id');
  }

  /// يُرجع الملفَّ إلى حالِ جهازٍ على الإصدار ١: بلا فهارس، وبلا عمود كاسر
  /// التعادل، ورقمُ المخطّط ١.
  Future<void> downgradeToV1(AppDatabase db) async {
    // `cache_search` أُضيف لاحقاً — يُحذف أيضاً ليرجع الملفّ فعلاً إلى حال
    // الإصدار ١ (كان يبقى فتفشل التهيئة قبل أن تُختبر الترقية).
    for (final i in [
      'cache_scope',
      'cache_parent',
      'cache_code',
      'cache_search',
      'cache_entries_catalog_price_rank',
    ]) {
      await db.customStatement('DROP INDEX IF EXISTS $i');
    }
    await db.customStatement(
      'ALTER TABLE sync_meta_entries DROP COLUMN cursor_id',
    );
    await db.customStatement('PRAGMA user_version = 1');
  }

  test('الترقية من ١ تُنشئ الفهارس وعمودَ المؤشّر وتُبقي البيانات', () async {
    // قاعدةٌ كما كانت قبل التحديث: صفوفٌ موجودة، ولا فهارس، والإصدار ١.
    var db = AppDatabase(NativeDatabase(file));
    await db
        .customStatement(
          'INSERT INTO cache_entries (entity_type, id, tenant_id, name, code, '
          'parent_id, payload_json, synced_at) '
          "VALUES ('catalog', 'c1', 'global', 'دواء', '111', 'شركة', '{}', 0)",
        )
        .then((_) async => downgradeToV1(db));
    expect(await indexesOf(db), isEmpty, reason: 'التهيئة: قاعدةٌ بلا فهارس');
    expect(await hasCursorId(db), isFalse, reason: 'التهيئة: بلا عمود المؤشّر');
    await db.close();

    // الفتح بالمخطّط الجديد — هنا تجري الترقية.
    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final indexes = await indexesOf(db);

    expect(
      indexes,
      containsAll([
        'cache_scope',
        'cache_parent',
        'cache_code',
        'cache_search',
      'cache_entries_catalog_price_rank',
      ]),
    );
    expect(await hasCursorId(db), isTrue);

    final rows = await db
        .customSelect(
          "SELECT id FROM cache_entries WHERE entity_type='catalog'",
        )
        .get();
    expect(rows.map((r) => r.read<String>('id')), [
      'c1',
    ], reason: 'الترقية مسّت البيانات — وهي لا تفعل غير إنشاء فهارس');
  });

  test('قاعدةٌ جديدة تُنشأ بالفهارس والعمود مباشرةً', () async {
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(
      await indexesOf(db),
      containsAll(['cache_scope', 'cache_parent', 'cache_code']),
    );
    expect(await hasCursorId(db), isTrue);
  });

  /// ملفٌّ يحمل العمود ورقمَ مخطّطٍ أقدم: ترقيةٌ انقطعت بعد `ALTER TABLE`
  /// وقبل أن يُكتب رقمُ المخطّط، أو ملفٌّ نُسخ من جهازٍ أحدث. `addColumn`
  /// عليه ترمي «duplicate column name» — وهي تُرمى عند كل فتحة، فالتطبيق
  /// لا يُقلع أبداً لا أن ترقيةً تفوته.
  test('ملفٌّ فيه العمود ورقمُ مخطّطٍ أقدم يُفتَح ولا يرمي', () async {
    var db = AppDatabase(NativeDatabase(file));
    await db.customStatement('PRAGMA user_version = 1');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await hasCursorId(db), isTrue);
    expect(
      await indexesOf(db),
      containsAll(['cache_scope', 'cache_parent', 'cache_code']),
    );
  });

  // فتحُ قاعدةٍ مرقّاة مرّةً أخرى يجب ألّا يحاول إنشاء الفهارس ثانيةً.
  test('الفتح بعد الترقية لا يُعيد الترقية', () async {
    var db = AppDatabase(NativeDatabase(file));
    await downgradeToV1(db);
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    await indexesOf(db); // تُجري الترقية
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(
      await indexesOf(db),
      containsAll(['cache_scope', 'cache_parent', 'cache_code']),
    );
    expect(await hasCursorId(db), isTrue);
  });
}
