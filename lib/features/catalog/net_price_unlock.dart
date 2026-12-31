import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/app/sync/data_sync_controller.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/core/sync/sync_providers.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// سُحبت نُسخُ هذا الجهاز وأسعارُ النت محجوبةٌ عنها.
const String kNetPricesLockedPref = 'locked_net_prices';

/// يعيد سحبَ الكاتلوغ والأدوية حين تُفتح أسعارُ النت بعد حجبها.
///
/// المزامنةُ التفاضلية تسحب ما تغيّر على الخادم، والترقيةُ لا تغيّر صنفاً:
/// بلا هذا يدفع الصيدلي ولا يُقترح له سعرٌ حتى يتغيّر. والعلامةُ لا تُرفع إلّا
/// بعد سحبٍ نجح، فانقطاعٌ في منتصفه يُعاد عند الفتح التالي.
final netPriceUnlockProvider = Provider<void>((ref) {
  var running = false;

  Future<void> apply(PlanAccess access) async {
    if (!access.isKnown || running) return;
    running = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (access.denies(PlanKeys.netPrices)) {
        await prefs.setBool(kNetPricesLockedPref, true);
        return;
      }
      if (prefs.getBool(kNetPricesLockedPref) != true) return;

      final catalog = ref.read(catalogLocalDataSourceProvider);
      final cursors = ref.read(syncCursorStoreProvider);
      await catalog.clearCursor();
      await cursors.remove(SyncEntityTypes.medicines);
      await ref.read(dataSyncControllerProvider.notifier).syncAll();
      if (await catalog.cursor() == null ||
          await cursors.read(SyncEntityTypes.medicines) == null) {
        return;
      }
      await prefs.remove(kNetPricesLockedPref);
    } finally {
      running = false;
    }
  }

  ref.listen(planAccessProvider, (_, next) => unawaited(apply(next)),
      fireImmediately: true);
});
