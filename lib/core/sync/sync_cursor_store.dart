import 'package:drift/drift.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';

/// مؤشّرُ المزامنة التفاضلية لكل نوع — آخرُ رقمِ تغيّرٍ طبّقه هذا الجهاز.
///
/// **الغياب ليس صفراً.** صفٌّ غائب يعني «لم يُزامَن هذا النوع قطّ» فيُطلب
/// تحميلٌ كامل؛ أما `0` فمؤشّرٌ صحيح يعني «زامنتُ وسجلُّ الخادم كان فارغاً».
/// ولو خُلط بينهما لَسحب الجهاز جداولَه كاملةً في كل فتحةٍ على خادمٍ جديد.
class SyncCursorStore {
  const SyncCursorStore({required this.db, required this.tenantId});

  final AppDatabase db;
  final String tenantId;

  /// مفتاحٌ مُسبَّق كي لا يصطدم بمفاتيح [EntityCache.markPulled] وهي أسماء
  /// الأنواع مجرّدةً في الجدول نفسه.
  static String _key(String entityType) => 'delta:$entityType';

  Future<int?> read(String entityType) async {
    final row =
        await (db.select(db.syncMetaEntries)..where(
              (t) =>
                  t.key.equals(_key(entityType)) & t.tenantId.equals(tenantId),
            ))
            .getSingleOrNull();
    return row?.lastPullAt;
  }

  Future<void> write(String entityType, int cursor) async {
    await db
        .into(db.syncMetaEntries)
        .insertOnConflictUpdate(
          SyncMetaEntriesCompanion.insert(
            key: _key(entityType),
            tenantId: tenantId,
            lastPullAt: cursor,
          ),
        );
  }

  /// يمحو مؤشّرَ نوعٍ واحد — إعادةُ تخزينٍ تُنسي الجهازَ ما ظنّ أنه يعرفه.
  ///
  /// والمحوُ لا يُكتب صفراً: الغيابُ «لم أزامن قطّ» فيلزم تحميلٌ كامل، والصفرُ
  /// «زامنتُ وسجلُّ الخادم فارغ» فلا شيء يُسحب.
  Future<void> remove(String entityType) async {
    await (db.delete(db.syncMetaEntries)..where(
          (t) => t.key.equals(_key(entityType)) & t.tenantId.equals(tenantId),
        ))
        .go();
  }

  /// يمحو مؤشّرات هذا المستأجر — تسجيلُ خروجٍ أو كاشٌ أُفرِغ.
  Future<void> clear() async {
    await (db.delete(
      db.syncMetaEntries,
    )..where((t) => t.key.like('delta:%') & t.tenantId.equals(tenantId))).go();
  }
}
