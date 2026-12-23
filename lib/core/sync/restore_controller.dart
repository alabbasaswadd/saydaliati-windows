import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/offline/offline_providers.dart';
import 'package:saydaliati/core/sync/restore_service.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/core/sync/sync_providers.dart';

part 'restore_controller.g.dart';

/// حالةُ شاشة «إعادة تخزين البيانات».
class RestoreProgress {
  const RestoreProgress({
    this.running,
    this.queued = const <String>[],
    this.lastRestoredAt = const <String, DateTime>{},
    this.results = const <String, RestoreResult>{},
  });

  /// النوعُ الجاري الآن — واحدٌ في كلّ وقت.
  final String? running;

  /// ما ينتظر دورَه (من ضغطةِ «إعادة تخزين الكل»).
  final List<String> queued;

  /// آخرُ إعادةِ تخزينٍ نجحت لكل نوع، كما هي مخزَّنة في القاعدة.
  final Map<String, DateTime> lastRestoredAt;

  /// نتيجةُ آخر محاولةٍ في هذه الجلسة — لإظهار «تمّت» أو سببِ التعذّر.
  final Map<String, RestoreResult> results;

  bool get busy => running != null;

  bool isPending(String type) => queued.contains(type);

  RestoreProgress copyWith({
    String? running,
    bool clearRunning = false,
    List<String>? queued,
    Map<String, DateTime>? lastRestoredAt,
    Map<String, RestoreResult>? results,
  }) => RestoreProgress(
    running: clearRunning ? null : (running ?? this.running),
    queued: queued ?? this.queued,
    lastRestoredAt: lastRestoredAt ?? this.lastRestoredAt,
    results: results ?? this.results,
  );
}

/// يُدير إعادةَ التخزين: طابورٌ واحد، نوعٌ واحدٌ في كلّ وقت.
///
/// **لا توازي.** الكاشُ قاعدةُ بياناتٍ واحدة، و[RestoreService] يستبدل النوعَ
/// في معاملةٍ واحدة؛ فإعادتان متوازيتان تتزاحمان على القفل بلا فائدةٍ تُذكر،
/// وتُحمّلان خادماً واحداً سحبتين كاملتين معاً.
///
/// وهو `keepAlive` عمداً: نافذةٌ أُغلقت في منتصف السحب لا توقفه — إلغاءُ
/// استبدالٍ في منتصفه هو بالضبط ما يُنتج نسخةً نصفَ ممتلئة.
@Riverpod(keepAlive: true)
class RestoreController extends _$RestoreController {
  final List<String> _queue = [];
  bool _draining = false;

  @override
  RestoreProgress build() {
    unawaited(_loadStamps());
    return const RestoreProgress();
  }

  Future<void> _loadStamps() async {
    final stamps = await ref.read(restoreServiceProvider).allStamps();
    if (!ref.mounted) return;
    state = state.copyWith(lastRestoredAt: stamps);
  }

  /// يُعيد تخزينَ نوعٍ واحد (أو يضعه في الطابور إن كانت إعادةٌ جارية).
  Future<void> restore(String entityType) => restoreMany([entityType]);

  /// «إعادة تخزين الكل» — بالترتيب المعلن في [SyncEntityTypes.restorable].
  Future<void> restoreAll() => restoreMany(SyncEntityTypes.restorable);

  Future<void> restoreMany(List<String> types) async {
    for (final type in types) {
      if (type == state.running || _queue.contains(type)) continue;
      _queue.add(type);
    }
    state = state.copyWith(queued: List.of(_queue));
    if (_draining) return;

    _draining = true;
    try {
      while (_queue.isNotEmpty) {
        final type = _queue.removeAt(0);
        state = state.copyWith(running: type, queued: List.of(_queue));

        final outcome = await _run(type);
        if (!ref.mounted) return;

        state = state.copyWith(
          results: {...state.results, type: outcome.result},
          lastRestoredAt: outcome.at == null
              ? state.lastRestoredAt
              : {...state.lastRestoredAt, type: outcome.at!},
        );
        // الشاشاتُ المفتوحة على هذا النوع تقرأ نسخةً لم تعد موجودة.
        if (outcome.ok) invalidateForType(ref, type);
      }
    } finally {
      _draining = false;
      if (ref.mounted) {
        state = state.copyWith(clearRunning: true, queued: List.of(_queue));
      }
    }
  }

  Future<RestoreOutcome> _run(String entityType) async {
    // الخادمُ هو مصدرُ النسخة الجديدة: بلا اتصالٍ لا إعادةَ تخزين، ولا يُمَسّ
    // ما عند الجهاز.
    if (!ref.read(effectiveOnlineProvider) ||
        ref.read(currentTenantKeyProvider) == 'default') {
      return const RestoreOutcome(RestoreResult.offline);
    }
    return ref.read(restoreServiceProvider).restore(entityType);
  }
}
