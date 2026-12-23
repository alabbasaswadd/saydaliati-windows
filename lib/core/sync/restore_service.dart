import 'package:drift/drift.dart';
import 'package:saydaliati/core/offline/cache/entity_cache.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';
import 'package:saydaliati/core/sync/delta_sync_service.dart';
import 'package:saydaliati/core/sync/full_pull.dart';
import 'package:saydaliati/core/sync/sync_cursor_store.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/core/sync/sync_models.dart';

/// ردٌّ فارغ على نسخةٍ عامرة — يُرفع من السحب ويُترجَم إلى
/// [RestoreResult.serverEmpty]، فلا يختلط بعطل الشبكة في مسارٍ واحد.
class _ServerEmpty implements Exception {
  const _ServerEmpty();
}

/// نتيجةُ إعادة تخزينِ نوعٍ واحد.
enum RestoreResult {
  /// نزل النوعُ كاملاً وحلّ محلَّ النسخة المحلّية.
  done,

  /// الخادمُ ردّ قائمةً فارغة والنسخةُ المحلّية فيها صفوف — فأُبقيت كما هي.
  serverEmpty,

  /// عطلُ شبكةٍ أو خادم. النسخةُ المحلّية لم تُمَسّ.
  failed,

  /// لا اتصال (أو وضعُ «دون اتصال» اليدويّ).
  offline,
}

class RestoreOutcome {
  const RestoreOutcome(this.result, {this.rows = 0, this.at});

  final RestoreResult result;

  /// عددُ الصفوف التي كُتبت محلّياً.
  final int rows;

  /// وقتُ إعادة التخزين — يُحفظ ويُعرض في القائمة.
  final DateTime? at;

  bool get ok => result == RestoreResult.done;
}

/// ختمُ آخر إعادة تخزينٍ لكل نوع.
///
/// مفتاحٌ مُسبَّق بـ`restore:` في [SyncMetaEntries]، فلا يصطدم بمفتاحِ
/// `EntityCache.markPulled` (اسمُ النوع مجرَّداً) ولا بمفتاح [SyncCursorStore]
/// (`delta:`) — ثلاثةُ معانٍ في جدولٍ واحد، لكلٍّ مفتاحُه.
class RestoreStampStore {
  const RestoreStampStore({required this.db, required this.tenantId});

  final AppDatabase db;
  final String tenantId;

  static const String _prefix = 'restore:';

  static String _key(String entityType) => '$_prefix$entityType';

  Future<DateTime?> read(String entityType) async {
    final row =
        await (db.select(db.syncMetaEntries)..where(
              (t) =>
                  t.key.equals(_key(entityType)) & t.tenantId.equals(tenantId),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(row.lastPullAt);
  }

  /// أختامُ الأنواع كلِّها بطلبٍ واحد — القائمةُ تُعرض دفعةً فلا تُسأل صفّاً
  /// صفّاً.
  Future<Map<String, DateTime>> readAll() async {
    final rows =
        await (db.select(db.syncMetaEntries)..where(
              (t) => t.key.like('$_prefix%') & t.tenantId.equals(tenantId),
            ))
            .get();
    return {
      for (final row in rows)
        row.key.substring(_prefix.length): DateTime.fromMillisecondsSinceEpoch(
          row.lastPullAt,
        ),
    };
  }

  Future<void> write(String entityType, DateTime at) async {
    await db
        .into(db.syncMetaEntries)
        .insertOnConflictUpdate(
          SyncMetaEntriesCompanion.insert(
            key: _key(entityType),
            tenantId: tenantId,
            lastPullAt: at.millisecondsSinceEpoch,
          ),
        );
  }
}

/// **إعادةُ تخزين البيانات**: يُنزّل نوعاً كاملاً من الخادم ويُحلّه محلَّ
/// النسخة المحلّية، بطلبٍ صريحٍ من المستخدم.
///
/// وهي ليست «مزامنةً أقوى». المزامنة التفاضلية تسأل عمّا تغيّر بعد مؤشّر
/// الجهاز؛ فإن كان الخللُ في المؤشّر نفسه — ملفٌّ استُعيد من نسخةٍ احتياطية،
/// أو سحبةٌ قديمة كُتبت ناقصةً، أو صفٌّ عُدّل على الخادم بما لا يُحرّك مؤشّره —
/// فلا سحبةَ فرقٍ تُصلحه مهما أُعيدت. وهذا هو الباب: تُنسى الحالةُ المحلّية
/// ويُبنى النوعُ من الخادم من جديد.
///
/// **ولا يُمحى شيءٌ قبل أن يصل بديلُه.** السحبُ أوّلاً، ثمّ الاستبدال في
/// معاملةٍ واحدة ([EntityCache.replaceAll]) — فانقطاعٌ في المنتصف يترك
/// الصيدليةَ على نسختها القديمة كاملةً، لا على نصفِ نسخة.
class RestoreService {
  const RestoreService({
    required this._caches,
    required this._pulls,
    required this._custom,
    required this._cursors,
    required this._stamps,
    required this._delta,
  });

  final Map<String, EntityCache<Map<String, dynamic>>> _caches;
  final Map<String, FullPull> _pulls;

  /// أنواعٌ لها طريقُها الخاصّ — الكاتلوغُ العامّ يُعاد تخزينه بمسار المزامنة
  /// التفاضلية من الصفر لا بطلبٍ واحدٍ بعدّة ميغابايت.
  final Map<String, Future<int> Function()> _custom;

  final SyncCursorStore _cursors;
  final RestoreStampStore _stamps;
  final DeltaSyncService _delta;

  Future<DateTime?> lastRestoredAt(String entityType) =>
      _stamps.read(entityType);

  Future<Map<String, DateTime>> allStamps() => _stamps.readAll();

  Future<RestoreOutcome> restore(String entityType) async {
    try {
      final custom = _custom[entityType];
      final rows = custom != null
          ? await custom()
          : await _restoreCached(entityType);

      final at = DateTime.now();
      await _stamps.write(entityType, at);
      return RestoreOutcome(RestoreResult.done, rows: rows, at: at);
    } on _ServerEmpty {
      return const RestoreOutcome(RestoreResult.serverEmpty);
    } catch (_) {
      return const RestoreOutcome(RestoreResult.failed);
    }
  }

  /// يُرجع عددَ الصفوف المكتوبة.
  Future<int> _restoreCached(String entityType) async {
    final cache = _caches[entityType];
    final pull = _pulls[entityType];
    if (cache == null || pull == null) {
      throw ArgumentError('نوعٌ لا يُعاد تخزينه: $entityType');
    }

    // **رأسُ الخادم يُقرأ قبل السحب لا بعده.** صفٌّ يتغيّر أثناء السحب قد
    // يفوت هذه النسخة؛ ومؤشّرٌ أُخذ بعدها كان سيقول «أنا على اطّلاعٍ بذلك
    // التغيير» فيضيع إلى الأبد. وأُخِذ قبلها: السحبةُ التفاضلية التالية
    // تُعيده — صفٌّ يُجلب مرّتين لا صفٌّ يسقط.
    final head = await _delta.fetchCursors();

    final rows = await pull();

    // ردٌّ ناجح بقائمةٍ فارغة غالباً عطلُ توكنٍ أو خادمٍ عابر، لا صيدليةٌ
    // فُرِّغت. ومحوُ الأدوية على هذا يُقعد البيعَ كلَّه.
    if (rows.isEmpty && (await cache.count()) > 0) throw const _ServerEmpty();

    await cache.replaceAll(rows);
    await _resetCursor(entityType, head);
    return rows.length;
  }

  Future<void> _resetCursor(String entityType, SyncCursors? head) async {
    // نوعٌ لا يُسحب تفاضلياً (الحسابات) لا مؤشّرَ له أصلاً.
    if (!SyncEntityTypes.all.contains(entityType)) return;

    // تعذّر فحصُ المؤشّرات: يُمحى المؤشّر فتبدأ السحبةُ التالية من الصفر —
    // سحبةٌ زائدةٌ واحدة، لا صفٌّ ضائع. (والغيابُ هنا ليس صفراً: انظر
    // [SyncCursorStore].)
    if (head == null) {
      await _cursors.remove(entityType);
      return;
    }

    await _cursors.write(
      entityType,
      head.cursors[entityType] ?? head.prunedThrough,
    );
  }
}
