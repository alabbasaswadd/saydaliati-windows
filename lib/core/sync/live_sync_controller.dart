import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/core/config/app_config.dart';
import 'package:saydaliati/core/offline/cache/cache_freshness.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/offline/offline_providers.dart';
import 'package:saydaliati/core/session/session_controller.dart';
import 'package:saydaliati/core/session/session_state.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/core/sync/sync_providers.dart';
import 'package:saydaliati/core/sync/sync_realtime_service.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';

part 'live_sync_controller.g.dart';

/// حالةُ المزامنة الحيّة — لمؤشّرٍ صغير في الواجهة.
class LiveSyncState {
  const LiveSyncState({
    this.connected = false,
    this.syncing = false,
    this.lastSyncedAt,
  });

  /// القناةُ مفتوحة: التغيير من الجهاز الآخر يصل في لحظته.
  final bool connected;

  /// سحبةُ فرقٍ جارية.
  final bool syncing;

  final DateTime? lastSyncedAt;

  LiveSyncState copyWith({
    bool? connected,
    bool? syncing,
    DateTime? lastSyncedAt,
  }) => LiveSyncState(
    connected: connected ?? this.connected,
    syncing: syncing ?? this.syncing,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
  );
}

/// يُبقي كاشَ هذا الجهاز مطابقاً للخادم بأقلّ ما يمكن من الطلبات.
///
/// ثلاثةُ أبوابٍ للتحديث، لا رابع:
/// * **إعلانٌ على القناة** ما دام التطبيق مفتوحاً — فيصل تغييرُ الجهاز الآخر
///   في لحظته.
/// * **فحصٌ عند الفتح والاستئناف** — طلبٌ واحد صغير يقول أيُّ الأنواع تحرّك،
///   فإن لم يتحرّك شيءٌ انتهى الأمر عنده. وهو ما يُغطّي ما فات التطبيقَ وهو
///   مغلق.
/// * **عودةُ الاتصال** — ما جرى أثناء الانقطاع يُسحب دفعةً واحدة.
///
/// وليس فيها استطلاعٌ دوريّ: مئاتُ الصيدليات × جهازين تستطلع كلّ ربع دقيقة
/// تعني عشراتِ الطلبات في الثانية بلا انقطاع، أكثرُها يردّ «لا جديد».
@Riverpod(keepAlive: true)
class LiveSyncController extends _$LiveSyncController {
  SyncRealtimeService? _channel;
  Timer? _debounce;
  final Set<String> _queued = {};
  bool _running = false;
  bool _again = false;

  /// الفتحُ يقرأ الحسابَ بنفسه.
  DateTime _accountReadAt = DateTime.now();

  @visibleForTesting
  static Duration accountGap = const Duration(minutes: 1);

  /// نافذةُ تجميع: فاتورةٌ واحدة تُعلن الأدويةَ والكمياتِ معاً، وحفظةٌ واحدة
  /// قد تُعلن أكثر. فتُجمَّع الإعلاناتُ المتلاحقة في سحبةٍ واحدة.
  static const Duration _window = Duration(milliseconds: 400);

  @override
  LiveSyncState build() {
    // الجلسة تفتح القناة وتُغلقها: توكنٌ ذهب يعني قناةً لا تصلح، ومستأجراً
    // جديداً يعني مجموعةً أخرى على الخادم.
    ref.listen(sessionControllerProvider, (previous, next) {
      if (next.value is Authenticated) {
        unawaited(_openChannel());
        unawaited(refreshNow());
      } else {
        unawaited(_closeChannel());
      }
    });

    // وضعُ «دون اتصال» اليدويّ يُغلق القناة كما يُغلقها انقطاعُ الشبكة.
    ref.listen(effectiveOnlineProvider, (previous, next) {
      if (next == true) {
        unawaited(_openChannel());
        unawaited(refreshNow());
      } else {
        unawaited(_closeChannel());
      }
    });

    ref.onDispose(() {
      _debounce?.cancel();
      unawaited(_channel?.dispose());
    });

    if (ref.read(sessionControllerProvider).value is Authenticated) {
      unawaited(_openChannel());
    }
    return const LiveSyncState();
  }

  // ───────────────────────────── القناة ─────────────────────────────

  Future<void> _openChannel() async {
    if (_channel != null) return;
    if (!_signedInAndOnline) return;

    final session = ref.read(sessionControllerProvider.notifier);
    final channel = SyncRealtimeService(
      baseUrl: AppConfig.apiBaseUrl,
      tokenProvider: session.awaitToken,
      onCacheChanged: _onAnnouncement,
      // أوّلُ اتصالٍ وكلُّ عودةٍ بعد انقطاع: ما جرى في الفجوة لم يصل إعلانُه.
      onReconnected: () {
        _refreshAccount();
        unawaited(refreshNow());
      },
    );
    _channel = channel;
    await channel.connect();
    if (!ref.mounted) return;
    state = state.copyWith(connected: channel.isConnected);
  }

  /// عودةُ النافذة إلى المقدّمة. تُعيد فتح القناة إن كانت مغلقة — أوّلُ
  /// محاولةِ فتحٍ قد تكون فشلت والخادمُ نائم، و`withAutomaticReconnect` لا
  /// يعمل قبل اتصالٍ ناجحٍ واحد — ثم تسحب ما فات.
  Future<void> resume() async {
    _refreshAccount();
    await _openChannel();
    await refreshNow();
  }

  /// الباقةُ والصلاحيات لا مؤشّرَ لهما: ما أُعلن والقناةُ مغلقة لا يُستدرك إلّا
  /// بقراءةٍ جديدة. وأشيعُه: يطلب الصيدلي الباقةَ في واتساب ثمّ يعود وقد فُعّلت.
  /// مخنوقٌ لأن «العودة» على الويب وويندوز تقع مع كلِّ تبدّلِ تركيز.
  void _refreshAccount() {
    if (!_signedInAndOnline) return;
    final now = DateTime.now();
    if (now.difference(_accountReadAt) < accountGap) return;
    _accountReadAt = now;
    ref.invalidate(currentUserProvider);
    ref.invalidate(mySubscriptionProvider);
  }

  Future<void> _closeChannel() async {
    final channel = _channel;
    _channel = null;
    _debounce?.cancel();
    _queued.clear();
    await channel?.dispose();
    if (ref.mounted) state = state.copyWith(connected: false);
  }

  void _onAnnouncement(SyncAnnouncement announcement) {
    final types = announcement.types;
    // الإعلانُ الغنيّ: صفوفُ المخزون المتغيّرة وصلت في الرسالة نفسِها —
    // تُطبَّق محليّاً وتُختم حداثتُها فتقرأ الشاشةُ الكاشَ: صفرُ طلبات
    // شبكة للحالة الغالبة (فاتورةٌ تلمس بضعَ دفعات). فشلُ التطبيق يسقط
    // إلى سحبة الدلتا كأنّ الحمولة لم تصل.
    final stocksInline = announcement.hasStockPayload;
    if (stocksInline) unawaited(_applyStockPayload(announcement));

    // أنواعُ إعلانٍ بلا فرق (الصلاحيات): لا مؤشّرَ لها يُسحب — إبطالٌ
    // مباشرٌ يعيد جلبَ مصدرها (/auth/me) فيظهر الإسنادُ على الواجهة
    // لحظةَ وقوعه بدل انتظار إعادة تشغيل.
    for (final t in types.where(SyncEntityTypes.announceOnly.contains)) {
      invalidateForType(ref, t);
    }
    _queued.addAll(types.where((t) =>
        SyncEntityTypes.all.contains(t) &&
        !(stocksInline && t == SyncEntityTypes.stocks)));
    if (_queued.isEmpty) return;
    _debounce?.cancel();
    _debounce = Timer(_window, () => unawaited(_drain()));
  }

  /// يكتب صفوفَ المخزون المرفقةَ في الكاش ويختم حداثتَها ويُبطل شاشاتِها.
  ///
  /// لا يُمَسُّ مؤشّرُ الدلتا: الصفوفُ المدفوعة تحسينُ فوريةٍ، والسحبةُ
  /// التفاضلية التالية تعيدها بمعرّفاتها — والكتابةُ متكرّرةُ التطبيق
  /// بلا ضرر، فلا ثقبَ بين الطريقين.
  Future<void> _applyStockPayload(SyncAnnouncement announcement) async {
    try {
      final cache = ref.read(cachesByTypeProvider)[SyncEntityTypes.stocks];
      if (cache == null) return;
      if (announcement.stockUpserts.isNotEmpty) {
        await cache.upsertAll(announcement.stockUpserts);
      }
      for (final id in announcement.stockDeletes) {
        await cache.removeById(id);
      }
      CacheFreshness.stamp(SyncEntityTypes.stocks);
      if (!ref.mounted) return;
      invalidateForType(ref, SyncEntityTypes.stocks);
      state = state.copyWith(lastSyncedAt: DateTime.now());
    } catch (_) {
      // تعذّر التطبيقُ المحلي: تُسحب دلتا المخزون كأنّ الحمولة لم تصل.
      _queued.add(SyncEntityTypes.stocks);
      _debounce?.cancel();
      _debounce = Timer(_window, () => unawaited(_drain()));
    }
  }

  bool get _signedInAndOnline =>
      ref.read(effectiveOnlineProvider) &&
      ref.read(currentTenantKeyProvider) != 'default';

  // ───────────────────────────── السحب ─────────────────────────────

  /// فحصُ الفتح والاستئناف: طلبٌ واحد يقول أيُّ الأنواع تحرّك، ثم سحبُ ما
  /// تحرّك منها وحده. آمنٌ أن يُستدعى كثيراً — لا شيءَ تحرّك ⇒ طلبٌ واحدٌ
  /// صغير وانتهى.
  Future<void> refreshNow() async {
    if (!_signedInAndOnline) return;

    final delta = ref.read(deltaSyncServiceProvider);
    final cursors = await delta.fetchCursors();
    if (!ref.mounted) return;

    // خادمٌ لا يعرف الفحص (أقدم من هذه النسخة) أو انقطاعٌ عابر: لا يُسحب شيءٌ
    // هنا. المزامنةُ الكاملة تبقى طريقَ هذه الحالة، ولا نُضاعف طلباتِ خادمٍ
    // متعثّرٍ بسحب كلّ الأنواع عليه.
    if (cursors == null) return;

    final store = ref.read(syncCursorStoreProvider);
    final stale = <String>[];
    for (final type in SyncEntityTypes.all) {
      if (cursors.changedSince(type, await store.read(type))) stale.add(type);
    }
    if (stale.isEmpty) {
      if (ref.mounted) state = state.copyWith(lastSyncedAt: DateTime.now());
      return;
    }

    _queued.addAll(stale);
    await _drain();
  }

  /// يسحب ما في الطابور. سحبةٌ واحدةٌ في كلّ وقت: إعلانٌ يصل أثناء السحب
  /// يُضاف إلى الطابور وتُعاد الدورةُ بعده، لا أن تتزاحم سحبتان على الكاش.
  Future<void> _drain() async {
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    if (ref.mounted) state = state.copyWith(syncing: true);

    try {
      do {
        _again = false;
        final batch = _queued.toList();
        _queued.clear();
        if (batch.isEmpty) break;

        final changed = <String>{};
        final delta = ref.read(deltaSyncServiceProvider);
        // بالترتيب المعلن لا بالتوازي: الكاش قاعدةُ بياناتٍ واحدة، وسحبتان
        // متوازيتان تتزاحمان على كتابتها بلا فائدةٍ تُذكر.
        for (final type in SyncEntityTypes.all) {
          if (!batch.contains(type)) continue;
          final outcome = await delta.syncType(type);
          if (!ref.mounted) return;
          // فشلٌ ⇒ المؤشّر لم يتقدّم، وتُعاد المحاولة عند أوّل إعلانٍ أو فتحة.
          if (outcome.changed) changed.add(type);
        }

        if (changed.isNotEmpty) _invalidate(changed);
      } while (_again || _queued.isNotEmpty);
    } finally {
      _running = false;
      if (ref.mounted) {
        state = state.copyWith(syncing: false, lastSyncedAt: DateTime.now());
      }
    }
  }

  /// يُعيد قراءةَ الشاشات التي تقرأ من الأنواع التي تغيّرت وحدها — لا كلَّ
  /// شيء: إبطالُ مزوّدٍ يُعيد بناءَ شجرته، وإبطالُ ما لم يتغيّر وميضٌ بلا سبب.
  void _invalidate(Set<String> types) {
    for (final type in types) {
      invalidateForType(ref, type);
    }
  }
}
