import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';

/// ترقيةُ القاعدة من الإصدار ١ إلى ٢ — على قاعدةٍ قائمةٍ فيها بيانات.
///
/// القاعدةُ الجديدة تُنشأ بالفهارس من `onCreate`، فاختبارُها لا يُثبت شيئاً عن
/// جهاز مستخدمٍ قائم: هناك تجري `onUpgrade` على ملفٍّ فيه ٢٢ ألف صفّ، وفشلُها
/// يعني تطبيقاً لا يُقلع. فالمختبَرُ هنا هو المسار نفسه: قاعدةٌ بالإصدار ١ بلا
/// فهارس، تُفتَح بالمخطّط الجديد، فيجب أن تُنشأ الفهارس وتبقى البيانات.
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

  test('الترقية من ١ إلى ٢ تُنشئ الفهارس وتُبقي البيانات', () async {
    // قاعدةٌ كما كانت قبل التحديث: صفوفٌ موجودة، ولا فهارس، والإصدار ١.
    var db = AppDatabase(NativeDatabase(file));
    await db
        .customStatement(
          "INSERT INTO cache_entries (entity_type, id, tenant_id, name, code, "
          "parent_id, payload_json, synced_at) "
          "VALUES ('catalog', 'c1', 'global', 'دواء', '111', 'شركة', '{}', 0)",
        )
        .then((_) async {
          for (final i in ['cache_scope', 'cache_parent', 'cache_code']) {
            await db.customStatement('DROP INDEX IF EXISTS $i');
          }
          await db.customStatement('PRAGMA user_version = 1');
        });
    expect(await indexesOf(db), isEmpty, reason: 'التهيئة: قاعدةٌ بلا فهارس');
    await db.close();

    // الفتح بالمخطّط الجديد — هنا تجري الترقية.
    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final indexes = await indexesOf(db);

    expect(indexes, containsAll(['cache_scope', 'cache_parent', 'cache_code']));

    final rows = await db
        .customSelect(
          "SELECT id FROM cache_entries WHERE entity_type='catalog'",
        )
        .get();
    expect(rows.map((r) => r.read<String>('id')), [
      'c1',
    ], reason: 'الترقية مسّت البيانات — وهي لا تفعل غير إنشاء فهارس');
  });

  test('قاعدةٌ جديدة تُنشأ بالفهارس مباشرةً', () async {
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(
      await indexesOf(db),
      containsAll(['cache_scope', 'cache_parent', 'cache_code']),
    );
  });

  // فتحُ قاعدةٍ مرقّاة مرّةً أخرى يجب ألّا يحاول إنشاء الفهارس ثانيةً.
  test('الفتح بعد الترقية لا يُعيد الترقية', () async {
    var db = AppDatabase(NativeDatabase(file));
    await db.customStatement('PRAGMA user_version = 1');
    for (final i in ['cache_scope', 'cache_parent', 'cache_code']) {
      await db.customStatement('DROP INDEX IF EXISTS $i');
    }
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
  });
}
