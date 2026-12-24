import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';
import 'package:saydaliati/core/offline/cache/cache_freshness.dart';
import 'package:saydaliati/core/offline/cache/entity_cache.dart';
import 'package:saydaliati/core/sync/sync_cursor_store.dart';
import 'package:saydaliati/core/sync/sync_models.dart';

/// نتيجةُ سحبِ نوعٍ واحد.
class DeltaSyncOutcome {
  const DeltaSyncOutcome({
    required this.changed,
    required this.rows,
    this.failed = false,
  });

  const DeltaSyncOutcome.unchanged() : this(changed: false, rows: 0);
  const DeltaSyncOutcome.failure()
    : this(changed: false, rows: 0, failed: true);

  /// تغيّر شيءٌ في الكاش فعلاً — الشاشاتُ المفتوحة تحتاج إعادةَ قراءة.
  final bool changed;

  /// عددُ الصفوف المكتوبة أو المحذوفة.
  final int rows;

  /// فشلت السحبة (شبكة/خادم). المؤشّر لم يتقدّم، فالمحاولةُ التالية تُكمل.
  final bool failed;
}

/// المزامنة التفاضلية: تسأل الخادمَ عمّا تغيّر بعد مؤشّر الجهاز وتكتبه في
/// الكاش، بدل سحب الجداول كاملةً.
///
/// **المؤشّر لا يتقدّم إلا بعد كتابةِ صفحته.** انقطاعٌ في منتصف السحب يترك
/// الكاش حيث كان، فتُكمل السحبةُ التالية من آخر صفحةٍ نجحت لا من الصفر.
class DeltaSyncService {
  const DeltaSyncService({
    required this._api,
    required this._cursors,
    required this._caches,
  });

  final ApiClient _api;
  final SyncCursorStore _cursors;
  final Map<String, EntityCache<Map<String, dynamic>>> _caches;

  static const int _take = 500;

  /// حدٌّ للصفحات في السحبة الواحدة. السحبُ يتوقّف حين يقول الخادم «لا مزيد»،
  /// وهذا الحدّ شبكةُ أمانٍ وحدها: خللٌ يُبقي `hasMore` صحيحاً بلا تقدّمٍ في
  /// المؤشّر كان سيدور بلا نهاية ويُغرق الخادم بالطلبات.
  static const int _maxPages = 200;

  /// يفحص بطلبٍ واحد أيُّ الأنواع تحرّك. يُرجع `null` إن تعذّر الفحص (خادمٌ
  /// أقدم لا يعرف المسار، أو انقطاع) — والمستدعي يقرّر: يسحب الكلّ أو يؤجّل.
  Future<SyncCursors?> fetchCursors() async {
    try {
      final data = await _api.get(ApiEndpoints.syncCursor);
      if (data is! Map) return null;
      return SyncCursors.fromJson(Map<String, dynamic>.from(data));
    } catch (_) {
      return null;
    }
  }

  /// يسحب فرقَ [entityType] ويطبّقه. آمنٌ أن يُستدعى على كلّ إعلانٍ أو فتحة:
  /// حين لا جديدَ ينتهي بطلبٍ واحدٍ فارغ.
  Future<DeltaSyncOutcome> syncType(String entityType) async {
    final cache = _caches[entityType];
    if (cache == null) return const DeltaSyncOutcome.unchanged();

    var cursor = await _cursors.read(entityType);
    var rows = 0;

    for (var page = 0; page < _maxPages; page++) {
      final EntityDelta delta;
      try {
        delta = await _fetch(entityType, cursor);
      } catch (_) {
        // الكاش كما هو والمؤشّر كما هو: السحبةُ التالية تُعيد المحاولة من
        // النقطة نفسها، فلا صفَّ يسقط بين محاولتين.
        return DeltaSyncOutcome(changed: rows > 0, rows: rows, failed: true);
      }

      if (delta.resyncRequired) {
        // ردٌّ فارغ مع طلب إعادة تحميل: الخادم قال «النوع كلّه هذا» وهو
        // لا شيء. محوُ الكاش عليه يُفرّغ أدويةَ صيدليةٍ على عطلٍ عابر، فيُترك
        // ما عندنا ويُعاد السؤال لاحقاً.
        if (delta.modified.isEmpty && (await cache.count()) > 0) {
          return DeltaSyncOutcome(changed: rows > 0, rows: rows, failed: true);
        }
        await cache.replaceAll(delta.modified);
        rows += delta.modified.length;
        cursor = delta.cursor;
        await _cursors.write(entityType, cursor);
        // الكاش صار نسخةَ الخادم — الإبطالُ التالي يقرأه ولا يجلب (أ2).
        CacheFreshness.stamp(entityType);
        return DeltaSyncOutcome(changed: true, rows: rows);
      }

      if (delta.modified.isNotEmpty) await cache.upsertAll(delta.modified);
      for (final id in delta.deleted) {
        await cache.removeById(id);
      }
      rows += delta.modified.length + delta.deleted.length;

      // بعد الكتابة وحدها يتقدّم المؤشّر.
      if (delta.cursor != cursor) {
        cursor = delta.cursor;
        await _cursors.write(entityType, cursor);
      }

      if (!delta.hasMore) break;
    }

    // نجاحٌ — ولو بصفر صفوف: سحبةٌ فارغة تأكيدُ تطابقٍ مع الخادم لا أقلّ،
    // فالإبطالُ الذي يعقبها يقرأ الكاشَ ولا يعيد تنزيل القائمة (أ2).
    CacheFreshness.stamp(entityType);
    return DeltaSyncOutcome(changed: rows > 0, rows: rows);
  }

  Future<EntityDelta> _fetch(String entityType, int? since) async {
    final data = await _api.get(
      ApiEndpoints.syncDelta(entityType),
      queryParameters: <String, dynamic>{
        // غيابُ `since` هو ما يقول «لم أزامن قطّ»؛ `0` مؤشّرٌ صحيح.
        'since': ?since,
        'take': _take,
      },
    );
    if (data is! Map) {
      throw const FormatException('ردُّ المزامنة ليس كائناً');
    }
    return EntityDelta.fromJson(Map<String, dynamic>.from(data));
  }
}
