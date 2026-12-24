import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/offline/offline_providers.dart';
import 'package:saydaliati/core/offline/sync/sync_service.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/core/sync/sync_providers.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/customers/customer_providers.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';

part 'data_sync_controller.g.dart';

/// Progress of a full data sync (push queued writes, then pull catalogs).
class SyncProgress {
  const SyncProgress({
    this.running = false,
    this.step,
    this.lastSyncedAt,
    this.offline = false,
  });

  /// A sync is in progress.
  final bool running;

  /// Human label of the current step (e.g. "الأدوية"), for the UI.
  final String? step;

  /// When the last successful sync finished.
  final DateTime? lastSyncedAt;

  /// The last attempt was skipped because the app is offline.
  final bool offline;

  SyncProgress copyWith({
    bool? running,
    String? step,
    DateTime? lastSyncedAt,
    bool? offline,
  }) => SyncProgress(
    running: running ?? this.running,
    step: step ?? this.step,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    offline: offline ?? this.offline,
  );
}

/// The single orchestrator for keeping the local cache in sync with the server.
///
/// [syncAll] FIRST pushes queued writes (e.g. offline sales) so the server
/// applies them, THEN re-pulls the catalogs (currencies, medicines + prices,
/// customers, stock quantities, categories, units) into the local cache — so the
/// cache is corrected from the server right after invoices are posted.
///
/// Runs automatically at startup and whenever connectivity (or the manual work
/// mode) returns to online, and can be triggered manually from Settings.
@Riverpod(keepAlive: true)
class DataSyncController extends _$DataSyncController {
  @override
  SyncProgress build() {
    // A full data pull is EXPENSIVE (medicines + stock + the whole catalog), so
    // it must NOT run on every app open or on every reconnect. It runs ONLY:
    //   1) right after an actual login — the auth flow calls syncAll() after
    //      establish() succeeds (NOT on session-restore at cold start), and
    //   2) on manual refresh from Settings.
    // On a normal launch the app reads instantly from the warm local cache.
    return const SyncProgress();
  }

  /// يستبدل الكاش المحلي بردّ الخادم — إلا أن يكون [raw] فارغاً والكاش
  /// المحلي فيه بيانات أصلاً؛ عندها يُبقيها كما هي بدل محوها.
  ///
  /// ردٌّ ناجح (200) بقائمة فارغة أثناء المزامنة غالباً عطل مؤقت بالتوكن أو
  /// الشبكة — لا كتالوغاً فُرِّغ فعلياً على الخادم. وهذه الدالة تستدعي مصادر
  /// البيانات مباشرة لا عبر المستودعات، فتتجاوز أي حماية موضوعة هناك (راجع
  /// MedicineRepositoryImpl.getCatalog لنفس الإصلاح على ذلك المسار تحديداً) —
  /// فلا بدّ من نفس الحماية هنا أيضاً.
  Future<void> _replaceUnlessEmptyWipe(
    List<Map<String, dynamic>> raw,
    Future<List<Map<String, dynamic>>> Function() currentLocal,
    Future<void> Function(List<Map<String, dynamic>>) replaceAll,
  ) async {
    if (raw.isEmpty && (await currentLocal()).isNotEmpty) return;
    await replaceAll(raw);
  }

  Future<void> syncAll() async {
    if (state.running) return;
    // Only sync when signed in — the catalogs are authed endpoints, and running
    // them anonymously (before login) just produces 401s.
    if (ref.read(currentTenantKeyProvider) == 'default') return;
    if (!ref.read(effectiveOnlineProvider)) {
      state = state.copyWith(running: false, offline: true);
      return;
    }
    state = const SyncProgress(running: true);

    // 1) Push queued writes first (offline sales) so the server applies them
    //    before we re-pull authoritative data over the local cache.
    await ref.read(syncControllerProvider.notifier).pushNow();

    // 2) Pull each catalog into its local cache. Individual failures don't abort
    //    the whole sync — the others still refresh.
    //
    //    كلُّ نوعٍ يمرّ بالمزامنة التفاضلية أوّلاً: الكاشُ البارد يأتي كاملاً
    //    (الخادم يردّ `resyncRequired`) والدافئُ يأخذ ما تغيّر وحده. والسحبُ
    //    الكامل أدناه ([_legacyFullPull]) بقي للخوادم التي لا تعرف `/Sync`.
    // كشفُ القدرة مرةً واحدة (أ4): خادمٌ لا يعرف `/Sync` كان يكلّف 404
    // مهدوراً لكل نوعٍ قبل سقوطه للسحب الكامل — فحصُ المؤشّر وحده يجيب
    // عن الأنواع كلِّها بطلبٍ صغيرٍ واحد.
    final deltaAvailable =
        await ref.read(deltaSyncServiceProvider).fetchCursors() != null;

    Future<void> safe(Future<void> Function() task) async {
      try {
        await task();
      } catch (_) {
        // keep going; a single catalog failing shouldn't block the rest
      }
    }

    // Warm the main warehouse into local storage FIRST, so offline opens
    // right after login never falsely show "set the warehouse" (it's always
    // set server-side; it just wasn't cached until the first fetch).
    state = state.copyWith(step: 'المستودع');
    await safe(() async {
      ref.invalidate(defaultWarehouseProvider);
      await ref.read(defaultWarehouseProvider.future);
    });

    // الأنواع الستة معاً لا تتابعاً (أ4): مستقلةٌ تماماً والشبكةُ هي
    // المنتظَر — التتابعُ كان يجعل شاشةَ المزامنة بعد الدخول أطول 3–4×
    // مما يلزم. كتابات SQLite تتسلسل داخل drift فلا تَزاحُم عليها.
    state = state.copyWith(step: 'القوائم');
    await Future.wait([
      safe(() => _pull(SyncEntityTypes.currencies, delta: deltaAvailable)),
      safe(() => _pull(SyncEntityTypes.units, delta: deltaAvailable)),
      safe(() => _pull(SyncEntityTypes.categories, delta: deltaAvailable)),
      safe(() => _pull(SyncEntityTypes.medicines, delta: deltaAvailable)),
      safe(() => _pull(SyncEntityTypes.stocks, delta: deltaAvailable)),
      safe(() => _pull(SyncEntityTypes.customers, delta: deltaAvailable)),
    ]);

    // الكاتلوغ العام مرآةٌ مستقلّة (٢٢٫٥ ألف صنفٍ مشتركة بين كل الصيدليات،
    // لا بيانات مستأجر) فلها مؤشّرُها ومسارُها التفاضليّ الخاصّ — وأثقلُ
    // الجميع فيأتي وحده بعد أن صار كلُّ ما تعرضه الشاشات جاهزاً.
    state = state.copyWith(step: 'الكاتلوغ العام');
    await safe(() => ref.read(catalogSyncServiceProvider).sync());

    state = SyncProgress(running: false, lastSyncedAt: DateTime.now());
    _invalidateVisibleLists();
  }

  /// يسحب نوعاً واحداً تفاضلياً، فإن تعذّر سقط إلى السحب الكامل.
  ///
  /// **السقوط ليس احتياطاً نظرياً.** خادمٌ منشورٌ أقدم من هذه النسخة لا يعرف
  /// `/Sync` فيردّ 404؛ وبلا هذا السقوط يبقى كاشُ الجهاز فارغاً إلى الأبد
  /// ويُفتح التطبيق على صيدليةٍ بلا أدوية — عطلٌ أشدُّ ممّا جاء هذا كلُّه
  /// ليُصلحه.
  Future<void> _pull(String entityType, {bool delta = true}) async {
    if (delta) {
      final outcome = await ref
          .read(deltaSyncServiceProvider)
          .syncType(entityType);
      if (!outcome.failed) return;
    }
    await _legacyFullPull(entityType);
  }

  /// السحب الكامل القديم: الجدول كلُّه — **على صفحاته** — يحلّ محلّ الكاش.
  ///
  /// والنقاطُ نفسها التي تستعملها إعادةُ التخزين ([fullPullsProvider])، فلا
  /// تنحرف طريقتان على البيانات نفسها.
  Future<void> _legacyFullPull(String entityType) async {
    final pull = ref.read(fullPullsProvider)[entityType];
    if (pull == null) return;
    final cache = ref.read(cachesByTypeProvider)[entityType];
    if (cache == null) return;
    final raw = await pull();
    await _replaceUnlessEmptyWipe(raw, cache.getAll, cache.replaceAll);
  }

  /// Re-reads any on-screen lists from the freshly updated cache.
  void _invalidateVisibleLists() {
    ref.invalidate(medicineCatalogProvider);
    ref.invalidate(currenciesProvider);
    ref.invalidate(customersProvider);
    ref.invalidate(stockListProvider);
    // Re-evaluate the first-load gate: once the global catalog mirror is filled,
    // it is no longer empty, so the one-time overlay never shows again.
    ref.invalidate(catalogMirrorEmptyProvider);
  }
}
