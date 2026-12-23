import 'package:saydaliati/core/errors/exceptions.dart';
import 'package:saydaliati/features/catalog/data/catalog_local_data_source.dart';
import 'package:saydaliati/features/catalog/data/catalog_remote_data_source.dart';

enum CatalogSyncStatus { upToDate, updated, failed }

/// نتيجةُ [CatalogSyncService.sync]: هل تغيّرت المرآةُ فعلاً، وبكم صفّ.
///
/// [CatalogSyncStatus.failed] لمن يحتاج أن يفرّق عطلَ شبكةٍ حقيقياً عن «لا
/// جديد»؛ و[sync] نفسها لا تُرجعه قطّ (تترك الاستثناء يصعد)، بل يصنعه
/// المستدعي الذي يبتلع الأعطال.
class CatalogSyncOutcome {
  const CatalogSyncOutcome._(this.status, this.changedCount);

  const CatalogSyncOutcome.upToDate() : this._(CatalogSyncStatus.upToDate, 0);

  const CatalogSyncOutcome.updated(int changedCount)
    : this._(CatalogSyncStatus.updated, changedCount);

  const CatalogSyncOutcome.failed() : this._(CatalogSyncStatus.failed, 0);

  final CatalogSyncStatus status;

  /// الصفوفُ التي كُتبت أو حُذفت في هذه السحبة.
  final int changedCount;

  bool get didChange => status == CatalogSyncStatus.updated;
}

/// يُبقي المرآةَ المحلية للكاتلوغ العام مطابقةً للخادم.
///
/// **الخادمُ هو من يقرّر** (`check-update`، يقارن آخرَ تغيّرٍ عنده بمؤشّر
/// الجهاز) — فلا مهلةَ ساعاتٍ على العميل بعد اليوم. مهلةُ الستّ ساعات كانت
/// تجمع عيبين: تُؤخّر تحديثَ أسعارٍ وقع فعلاً إلى ستّ ساعات، ثمّ تسحب ٢٢٫٥
/// ألف صنفٍ كاملةً حين تنقضي ولو لم يتغيّر حرفٌ واحد.
///
/// وحين يقول «نعم»، يُسحب الفرقُ وحده (`/sync`، [_take] صفّاً في الصفحة):
/// الصفوفُ الفعّالة تُكتب فوق ما عندنا، والمؤرشَفةُ تُحذف.
///
/// **والبدءُ من الصفر يمرّ بالطريق نفسه** (`since = null`): مرآةٌ فارغة تنزل
/// على صفحاتٍ من ألف، لا بطلبٍ واحدٍ بعدّة ميغابايت.
///
/// والمؤشّر لا يتقدّم إلا بعد كتابةِ صفحته: انقطاعٌ في المنتصف يترك المرآة
/// حيث كانت، وتُكمل السحبةُ التالية من هناك بدل أن تبدأ من جديد.
class CatalogSyncService {
  CatalogSyncService(this._remote, this._local);

  final CatalogRemoteDataSource _remote;
  final CatalogLocalDataSource _local;

  static const int _take = 1000;

  /// حدُّ صفحاتٍ احترازيّ: خللٌ يُبقي `hasMore` صحيحاً بلا تقدّمٍ في المؤشّر
  /// كان سيدور بلا نهاية.
  static const int _maxPages = 200;

  /// هل عند الخادم جديد؟ سؤالٌ ببضعة بايتات، آمنٌ أن يُسأل عند كل فتحة.
  Future<bool> needsUpdate() async {
    final cursor = await _local.cursor();
    final check = await _checkUpdate(cursor?.since, await _local.count());
    return check.needsUpdate;
  }

  /// يسحب ما تغيّر، إن تغيّر شيء. آمنٌ أن يُستدعى عند كل فتحة أو استئناف —
  /// الفحصُ نفسه بضعةُ بايتات ولا يفعل شيئاً بعده حين لا جديد.
  ///
  /// يرمي عند عطل الشبكة أو الخادم: المستدعي الذي يريد ابتلاعَه يلتقطه حول
  /// هذا النداء، ومن يريد إظهارَه يستطيع.
  ///
  /// و[force] يتخطّى الفحص إلى السحب: إعادةُ التخزين طلبٌ صريح من المستخدم،
  /// وفحصٌ يقيس «كم عندك؟» بـ«كم عندي؟» كان سيردّ «لا جديد» على مرآةٍ عددُها
  /// صحيحٌ ومحتواها ليس كذلك — وهي الحالةُ التي جاءت إعادةُ التخزين لها.
  Future<CatalogSyncOutcome> sync({
    bool force = false,
    void Function(double progress)? onProgress,
  }) async {
    final localCount = await _local.count();
    final cursor = await _local.cursor();

    final check = force ? null : await _checkUpdate(cursor?.since, localCount);
    // ختمُ الخادم يُحفظ ولو لم يكن ثمّة جديد: «لا جديد» خبرٌ عن وقتٍ أيضاً،
    // وبه تُقاس تأخّرُنا دون سؤال الشبكة مرّةً أخرى.
    final serverAt = check?.lastUpdatedOn;
    if (serverAt != null) await _local.saveServerUpdatedAt(serverAt);
    if (check != null && !check.needsUpdate) {
      await _local.saveLastSyncedAt(DateTime.now());
      return const CatalogSyncOutcome.upToDate();
    }

    // تقديرٌ خشن للشريط لا أكثر: «ما تغيّر» ليس مقاماً لـ«حجم الكاتلوغ».
    final estimatedRemaining = ((check?.count ?? localCount) - localCount)
        .abs()
        .clamp(_take, 1 << 30)
        .toDouble();

    var since = cursor?.since;
    var sinceId = cursor?.sinceId;
    var pulled = 0;

    for (var page = 0; page < _maxPages; page++) {
      final batch = await _remote.syncPage(
        since: since,
        sinceId: sinceId,
        take: _take,
      );

      if (batch.items.isNotEmpty) {
        final active = <Map<String, dynamic>>[];
        for (final item in batch.items) {
          if (item['isActive'] == true) {
            active.add(item);
            continue;
          }
          final id = item['id'] as String?;
          if (id != null) await _local.removeById(id);
        }
        if (active.isNotEmpty) await _local.upsertAll(active);
        pulled += batch.items.length;

        // بعد كتابة الصفحة كاملةً وحدها يتقدّم المؤشّر.
        since = batch.cursor;
        sinceId = batch.cursorId;
        if (since != null) await _local.saveCursor(since, sinceId);
      }

      onProgress?.call((pulled / estimatedRemaining).clamp(0.0, 0.99));
      if (!batch.hasMore) break;
    }

    onProgress?.call(1);
    await _local.saveLastSyncedAt(DateTime.now());
    return pulled > 0
        ? CatalogSyncOutcome.updated(pulled)
        : const CatalogSyncOutcome.upToDate();
  }

  /// متى حدّثنا الكاتلوغَ آخرَ مرّة، ومتى تحدّث عند الخادم.
  ///
  /// الرقمان مخزَّنان لا محسوبان في اللحظة: تُقرأ الحالةُ وتُعرض بلا طلبِ
  /// شبكة، وتبقى مقروءةً دون اتصال.
  Future<({DateTime? localAt, DateTime? serverAt})> freshness() async => (
        localAt: await _local.lastSyncedAt(),
        serverAt: await _local.serverUpdatedAt(),
      );

  /// **إعادةُ تخزين المرآة — تفاضليةً لا من الصفر.**
  ///
  /// كانت تمحو المؤشّر فتُنزّل ٢٢٫٥ ألف صنفٍ كاملةً في كلّ مرّة. والصوابُ أنّ
  /// «إعادة التخزين» طلبُ مطابقةٍ لا طلبُ تنزيل: يُسحب ما تغيّر بعد مؤشّرنا
  /// فيُضاف الجديدُ ويُعدَّل المعدَّلُ ويُحذف المؤرشَف — وهو ما يفعله الموبايل.
  ///
  /// وتتخطّى الفحصَ وحدَه ([sync] بـ`force`): الفحصُ يقيس «كم عندك؟» فيردّ
  /// «لا جديد» على مرآةٍ عددُها صحيحٌ ومحتواها ليس كذلك، وهي حالةُ مَن ضغط
  /// الزرّ.
  ///
  /// **ومرآةٌ فارغةٌ مؤشّرُها كذبة**، فيُمحى عندها وحدها ليبدأ التنزيلُ من
  /// أوّل الكاتلوغ — لا سبيل غيرَه حين لا يكون عندنا شيءٌ أصلاً.
  Future<CatalogSyncOutcome> restore({
    void Function(double progress)? onProgress,
  }) async {
    if ((await _local.count()) == 0) await _local.clearCursor();
    return sync(force: true, onProgress: onProgress);
  }

  /// **خادمٌ لا يعرف الفحص لا يعني أنه لا يعرف المزامنة.** نسخةٌ منشورة أقدم
  /// تردّ 404 على `check-update` وحدها، وكان ذلك سيُسقط المزامنةَ قبل أن
  /// تبدأ: الكاتلوغ يبقى فارغاً على الجهاز إلى الأبد لغياب نقطةِ تحسين، لا
  /// لغياب `/sync` نفسها. فحين يغيب الفحصُ نمضي إلى السحب، والمؤشّرُ يمنع
  /// إعادةَ تنزيل ما عندنا.
  ///
  /// وأعطالُ الشبكة لا تُبلع هنا: انقطاعٌ أو خطأُ خادمٍ يصعد إلى المستدعي.
  Future<CatalogUpdateCheck> _checkUpdate(
    DateTime? since,
    int localCount,
  ) async {
    try {
      return await _remote.checkUpdate(since: since, count: localCount);
    } on NotFoundException {
      return CatalogUpdateCheck(
        needsUpdate: true,
        count: localCount,
        lastUpdatedOn: null,
      );
    }
  }
}
