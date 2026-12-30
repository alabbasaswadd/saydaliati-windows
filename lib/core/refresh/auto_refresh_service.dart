import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/core/sync/live_sync_controller.dart';
import 'package:saydaliati/features/accounts/account_providers.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/debts/debt_providers.dart';
import 'package:saydaliati/features/roles/roles_providers.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';
import 'package:saydaliati/features/users/user_providers.dart';
import 'package:saydaliati/features/vouchers/voucher_providers.dart';

part 'auto_refresh_service.g.dart';

/// مدة التحديث التلقائي الافتراضية — 5 دقائق.
const _kRefreshInterval = Duration(minutes: 5);

/// يُعيد تحميل البيانات المالية والإدارية كل 5 دقائق تلقائياً ما دام التطبيق
/// مفتوحاً، دون الحاجة لأي تدخّل من المستخدم.
///
/// البيانات الثقيلة (الأدوية/المخزون) تُحدَّث بالمزامنة الكاملة [DataSyncController]
/// ولا تُكرَّر هنا — ما يُحدَّث هنا فقط ما يتغيّر بكثرة خلال ساعات العمل.
@Riverpod(keepAlive: true)
class AutoRefreshService extends _$AutoRefreshService {
  Timer? _timer;

  @override
  void build() {
    _timer?.cancel();
    _timer = Timer.periodic(_kRefreshInterval, (_) => _refresh());
    ref.onDispose(() => _timer?.cancel());
  }

  void _refresh() {
    // القناةُ الحيّة مفتوحة ⇒ الأنواعُ المُزامَنة (العملات، الحسابات) وتبدّلُ
    // الصلاحيات تصل تغييراتُها لحظةَ وقوعها عبر الإعلانات — فإعادةُ تحميلها
    // دوريًّا فوق ذلك ازدواجٌ محض (أ3 في تدقيق 2026-12-24). تبقى في الدورة
    // الأنواعُ التي لا يغطيها سجلُّ المزامنة بعد (السندات، الذمم، طاقمُ
    // المستخدمين والأدوار كقوائم).
    final live = ref.read(liveSyncControllerProvider).connected;
    if (!live) {
      // صلاحياتُ المستخدم الحالي (/auth/me): شبكةُ أمانٍ حين لا قناة —
      // المنحُ لا يولّد 403 فلا يُبطل الكاشَ بنفسه.
      ref.invalidate(currentUserProvider);
      ref.invalidate(mySubscriptionProvider);
      ref.invalidate(currenciesProvider);
      ref.invalidate(accountsListProvider);
    }
    // كشفُ الحساب عائلةٌ بمفتاح الحساب: إبطالُها بلا وسيط كان يُعيد جلبَ
    // كلِّ كشفٍ مفتوحٍ في أي تبويب (والقشرة تُبقي التبويبات مركّبة) كلَّ
    // خمس دقائق — الكشفُ يتحدّث عند فتح شاشته وبإبطال accounts الحيّ.
    ref.invalidate(staffUsersProvider);
    ref.invalidate(rolesListProvider);
    ref.invalidate(vouchersListProvider);
    ref.invalidate(customerDebtsProvider);
    ref.invalidate(supplierDebtsProvider);
  }

  /// تحديث فوري (يمكن استدعاؤه يدوياً من أي مكان).
  void refreshNow() => _refresh();
}
