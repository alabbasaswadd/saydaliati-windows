import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/core/offline/cache/entity_cache.dart';
import 'package:saydaliati/core/offline/offline_providers.dart';
import 'package:saydaliati/core/providers/core_providers.dart';
import 'package:saydaliati/core/sync/delta_sync_service.dart';
import 'package:saydaliati/core/sync/full_pull.dart';
import 'package:saydaliati/core/sync/restore_service.dart';
import 'package:saydaliati/core/sync/sync_cursor_store.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/features/accounts/account_providers.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/categories/category_providers.dart';
import 'package:saydaliati/features/currencies/currency_providers.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/customers/customer_providers.dart';
import 'package:saydaliati/features/medicine_units/unit_providers.dart';
import 'package:saydaliati/features/medicines/medicine_providers.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/roles/roles_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';
import 'package:saydaliati/features/users/user_providers.dart';

part 'sync_providers.g.dart';

@Riverpod(keepAlive: true)
SyncCursorStore syncCursorStore(Ref ref) => SyncCursorStore(
  db: ref.watch(appDatabaseProvider),
  tenantId: ref.watch(currentTenantKeyProvider),
);

/// كاشُ كلِّ نوع، مأخوذاً من مصدر بياناته المحلّي نفسِه — لا نسخةً ثانيةً
/// منه: أعمدةُ البحث تُملأ هناك، ونسخةٌ تنحرف عنها تكتب صفوفاً لا يجدها
/// البحث.
///
/// فيه ما يُسحب تفاضلياً ([SyncEntityTypes.all]) وما يُعاد تخزينه وحسب
/// (الحسابات) — والمزامنةُ التفاضلية لا تُسأل إلا عن الأولى.
@Riverpod(keepAlive: true)
Map<String, EntityCache<Map<String, dynamic>>> cachesByType(Ref ref) => {
  SyncEntityTypes.medicines: ref.watch(medicineLocalDataSourceProvider).cache,
  SyncEntityTypes.stocks: ref.watch(stockLocalDataSourceProvider).cache,
  SyncEntityTypes.customers: ref.watch(customerLocalDataSourceProvider).cache,
  SyncEntityTypes.categories: ref.watch(categoryLocalDataSourceProvider).cache,
  SyncEntityTypes.units: ref.watch(unitLocalDataSourceProvider).cache,
  SyncEntityTypes.currencies: ref.watch(currencyLocalDataSourceProvider).cache,
  SyncEntityTypes.accounts: ref.watch(accountLocalDataSourceProvider).cache,
};

@Riverpod(keepAlive: true)
DeltaSyncService deltaSyncService(Ref ref) => DeltaSyncService(
  api: ref.watch(apiClientProvider),
  cursors: ref.watch(syncCursorStoreProvider),
  caches: ref.watch(cachesByTypeProvider),
);

/// سحبُ كلِّ نوعٍ كاملاً من نقطته العادية — الطريقُ الذي لا يحتاج `/Sync`.
///
/// **موضعٌ واحدٌ لتعريفها.** يستعملها السحبُ الكامل القديم (حين يتعذّر الفرق)
/// وإعادةُ التخزين معاً؛ ونسختان منها كانتا ستنحرفان بصمت — حدُّ صفحةٍ
/// يُصحَّح في إحداهما دون الأخرى، فتختلف نتيجةُ البابين على البيانات نفسها.
@Riverpod(keepAlive: true)
Map<String, FullPull> fullPulls(Ref ref) => {
  SyncEntityTypes.currencies: () => pullAllPages(
    (limit, offset) => ref
        .read(currencyRemoteDataSourceProvider)
        .list(limit: limit, offset: offset),
  ),
  SyncEntityTypes.units: () => pullAllPages(
    (limit, offset) => ref
        .read(unitRemoteDataSourceProvider)
        .list(limit: limit, offset: offset),
  ),
  SyncEntityTypes.categories: () => pullAllPages(
    (limit, offset) => ref
        .read(categoryRemoteDataSourceProvider)
        .list(limit: limit, offset: offset),
  ),
  SyncEntityTypes.medicines: () => pullAllPages(
    (limit, offset) => ref
        .read(medicineRemoteDataSourceProvider)
        .list(limit: limit, offset: offset),
  ),
  SyncEntityTypes.stocks: () => pullAllPages(
    (limit, offset) => ref
        .read(stockRemoteDataSourceProvider)
        .list(limit: limit, offset: offset),
  ),
  SyncEntityTypes.customers: () => pullAllPages(
    (limit, offset) => ref
        .read(customerRemoteDataSourceProvider)
        .list(limit: limit, offset: offset),
  ),
  // `/Account` يردّ الدليلَ كاملاً بلا تصفيح — دليلُ حساباتٍ لا يبلغ المئات.
  SyncEntityTypes.accounts: () =>
      ref.read(accountRemoteDataSourceProvider).list(),
};

@Riverpod(keepAlive: true)
RestoreStampStore restoreStampStore(Ref ref) => RestoreStampStore(
  db: ref.watch(appDatabaseProvider),
  tenantId: ref.watch(currentTenantKeyProvider),
);

@Riverpod(keepAlive: true)
RestoreService restoreService(Ref ref) => RestoreService(
  caches: ref.watch(cachesByTypeProvider),
  pulls: ref.watch(fullPullsProvider),
  cursors: ref.watch(syncCursorStoreProvider),
  stamps: ref.watch(restoreStampStoreProvider),
  delta: ref.watch(deltaSyncServiceProvider),
  custom: {
    // الكاتلوغُ العامّ: ٢٢٫٥ ألف صنفٍ لا تُطلب بطلبٍ واحد، فيُعاد بناؤه
    // بمسار المزامنة التفاضلية نفسِه من مؤشّرٍ ممحوّ.
    SyncEntityTypes.catalog: () async {
      final outcome = await ref.read(catalogSyncServiceProvider).restore();
      return outcome.changedCount;
    },
  },
);

/// يُعيد قراءةَ الشاشات التي تقرأ من [entityType] وحدها — لا كلَّ شيء:
/// إبطالُ مزوّدٍ يُعيد بناءَ شجرته، وإبطالُ ما لم يتغيّر وميضٌ بلا سبب.
///
/// موضعٌ واحد تستعمله المزامنةُ الحيّة وإعادةُ التخزين: نوعٌ يُضاف ويُنسى في
/// أحدهما يعني شاشةً تعرض ما لم يعد موجوداً.
void invalidateForType(Ref ref, String entityType) {
  switch (entityType) {
    case SyncEntityTypes.medicines:
      ref.invalidate(medicineCatalogProvider);
    case SyncEntityTypes.stocks:
      // الكمياتُ في قوائم الأدوية وPOS تأتي من stockListProvider (خلاصة
      // المخزون) لا من حمولة الدواء — إبطالُ الكاتلوغ هنا كان يسحب
      // /Medicine كاملاً (عدة MB) مع كل تغيّر مخزون (أ2).
      ref.invalidate(stockListProvider);
    case SyncEntityTypes.customers:
      ref.invalidate(customersProvider);
    case SyncEntityTypes.currencies:
      ref.invalidate(currenciesProvider);
    case SyncEntityTypes.categories:
      ref.invalidate(categoriesProvider);
    case SyncEntityTypes.units:
      ref.invalidate(unitsProvider);
    case SyncEntityTypes.accounts:
      ref.invalidate(accountsListProvider);
    case SyncEntityTypes.catalog:
      ref.invalidate(catalogSearchProvider);
      ref.invalidate(catalogManufacturersProvider);
      ref.invalidate(catalogMirrorEmptyProvider);
    case SyncEntityTypes.permissions:
      // تغيّرت صلاحياتُ دورٍ أو مستخدم على جهازٍ آخر: يُعاد جلبُ
      // /auth/me (مصدرُ صلاحيات المستخدم الحالي) وقوائمِ الإدارة —
      // فيظهر المنحُ والسحبُ لحظتَهما بدل انتظار إعادة تشغيل.
      ref.invalidate(currentUserProvider);
      ref.invalidate(mySubscriptionProvider);
      ref.invalidate(rolesListProvider);
      ref.invalidate(staffUsersProvider);
  }
}
