import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/app/sync/data_sync_controller.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/core/sync/sync_providers.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// الأسعارُ التي سُحبت نُسخُ هذا الجهاز وهي محجوبةٌ عنها.
const String kLockedPricesPref = 'locked_catalog_prices';

const _priceKeys = [PlanKeys.netPrices];

/// يعيد سحبَ الأدوية والكاتلوغ حين تُفتح أسعارٌ بعد حجبها — كما في تطبيق الهاتف.
///
/// المزامنةُ التفاضلية تسحب ما تغيّر على الخادم، والترقيةُ لا تغيّر صنفاً:
/// بلا هذا يدفع الصيدلي ولا يرى سعراً حتى يتغيّر. والعلامةُ لا تُرفع إلّا بعد
/// سحبٍ اكتمل، فانقطاعٌ في منتصفه يُعاد عند الفتح التالي.
///
/// وانتهاءُ الباقة لا سحبَ فيه: الواجهةُ تحجب السعر بـ[PlanAccess.denies] لحظةَ
/// تغيّر الباقة، والعلامةُ تُكتب كي يعيد التفعيلُ التالي السحب.
final catalogPriceUnlockProvider = Provider<void>((ref) {
  var running = false;

  Future<void> apply(PlanAccess access) async {
    if (running) return;
    running = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final locked = _priceKeys.where(access.denies).toList();
      final before = prefs.getStringList(kLockedPricesPref) ?? const [];
      if (before.every(locked.contains)) {
        if (locked.length > before.length) {
          await prefs.setStringList(kLockedPricesPref, locked);
        }
        return;
      }

      // مزامنةٌ جارية بدأت قبل التفعيل سحبت الأسعارَ محجوبة: تُنتظر.
      while (ref.mounted && ref.read(dataSyncControllerProvider).running) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (!ref.mounted) return;

      // نسيانُ المؤشّرين يجعل السحبَ التالي كاملاً لا تفاضلياً.
      await ref
          .read(syncCursorStoreProvider)
          .remove(SyncEntityTypes.medicines);
      await ref.read(catalogLocalDataSourceProvider).clearCursor();
      await ref.read(dataSyncControllerProvider.notifier).syncAll();

      final done = ref.read(dataSyncControllerProvider);
      if (ref.mounted && !done.offline && done.lastSyncedAt != null) {
        await prefs.setStringList(kLockedPricesPref, locked);
      }
    } finally {
      running = false;
    }
  }

  ref.listen(planAccessProvider, (_, next) {
    if (next.isKnown) unawaited(apply(next));
  }, fireImmediately: true);
});
