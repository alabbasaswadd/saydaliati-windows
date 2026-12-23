import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/core/offline/offline_providers.dart';
import 'package:saydaliati/core/providers/core_providers.dart';
import 'package:saydaliati/features/catalog/data/catalog_local_data_source.dart';
import 'package:saydaliati/features/catalog/data/catalog_remote_data_source.dart';
import 'package:saydaliati/features/catalog/data/catalog_sync_service.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/domain/price_change_period.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';

part 'catalog_providers.g.dart';

@riverpod
CatalogRemoteDataSource catalogRemoteDataSource(Ref ref) =>
    CatalogRemoteDataSource(ref.watch(apiClientProvider));

/// On-device mirror of the global catalog (shared 'global' key).
@riverpod
CatalogLocalDataSource catalogLocalDataSource(Ref ref) =>
    CatalogLocalDataSource(db: ref.watch(appDatabaseProvider));

/// Throttled (6h) sync service that mirrors the catalog into the local DB.
@riverpod
CatalogSyncService catalogSyncService(Ref ref) => CatalogSyncService(
  ref.watch(catalogRemoteDataSourceProvider),
  ref.watch(catalogLocalDataSourceProvider),
);

/// Whether the on-device global-catalog mirror is still empty (never downloaded
/// on this device). Drives the **one-time** first-load overlay: it is `true`
/// only before the very first catalog download, and `false` on every later
/// launch (the mirror persists on disk). Invalidated after a sync fills it.
@riverpod
Future<bool> catalogMirrorEmpty(Ref ref) async {
  final local = ref.watch(catalogLocalDataSourceProvider);
  return (await local.count()) == 0;
}

/// Search the catalog. **Offline-first**: if the local mirror is warm it serves
/// from the device (works with no network); otherwise it falls back to the API.
@riverpod
Future<List<CatalogItem>> catalogSearch(Ref ref, String query) async {
  final local = ref.watch(catalogLocalDataSourceProvider);
  if ((await local.count()) > 0) {
    return local.search(query);
  }
  return ref
      .watch(catalogRemoteDataSourceProvider)
      .search(name: query, limit: 100);
}

/// Manufacturers (الشركات) with counts, for the "group by company" view.
/// **Offline-first**: served from the local mirror when warm, else the API.
@riverpod
Future<List<CatalogManufacturer>> catalogManufacturers(Ref ref) async {
  final local = ref.watch(catalogLocalDataSourceProvider);
  if ((await local.count()) > 0) {
    return local.manufacturers();
  }
  return ref.watch(catalogRemoteDataSourceProvider).manufacturers();
}

/// All catalog items for one manufacturer. **Offline-first**.
@riverpod
Future<List<CatalogItem>> catalogByManufacturer(
  Ref ref,
  String manufacturer,
) async {
  final local = ref.watch(catalogLocalDataSourceProvider);
  if ((await local.count()) > 0) {
    return local.byManufacturer(manufacturer);
  }
  return ref
      .watch(catalogRemoteDataSourceProvider)
      .search(manufacturer: manufacturer, limit: 1000);
}

/// Alternatives (same active ingredient) of a catalog item, from the catalog.
@riverpod
Future<List<CatalogItem>> catalogItemAlternatives(Ref ref, String id) =>
    ref.watch(catalogRemoteDataSourceProvider).alternatives(id);

/// باركودات أدويتي الخاصة — مفروزة من قيم `Medicine.barcode` (قد يحمل الحقل
/// عدّة رموز مفصولة بفاصلة لدواء واحد، انظر `AddCatalogToStockHandler`
/// بالخادم) — لمطابقة أصناف الكاتلوغ المضافة أصلاً إلى أدويتي.
@riverpod
Set<String> myMedicineBarcodes(Ref ref) {
  final meds = ref.watch(medicineCatalogProvider).value ?? const [];
  final out = <String>{};
  for (final m in meds) {
    for (final token in m.barcode.split(',')) {
      final t = token.trim();
      if (t.isNotEmpty) out.add(t);
    }
  }
  return out;
}

/// مفاتيح «اسم+شركة» مطبَّعة لأدويتي — احتياطيّ المطابقة حين لا باركود (شائع
/// فعلاً بالكاتلوغ). كل اسم غير فارغ لدواءٍ (التجاري، العربي، الأجنبي،
/// العلمي) يُولِّد مفتاحاً مستقلاً مقروناً بالشركة، فتكفي مطابقة أيٍّ منها.
@riverpod
Set<String> myMedicineNameManufacturerKeys(Ref ref) {
  final meds = ref.watch(medicineCatalogProvider).value ?? const [];
  final out = <String>{};
  for (final m in meds) {
    out.addAll(
      nameManufacturerKeys([
        m.brandName,
        m.brandNameArabic,
        m.foreignName,
        m.genericName,
      ], m.manufacturerName ?? ''),
    );
  }
  return out;
}

/// نمطٌ ثابتٌ لا يُنشأ عند كل نداء.
///
/// كان `RegExp(r'\s+')` داخل جسم الدالّة، والدالّةُ تُنادى أربع مرّاتٍ لكل
/// صنف — فمسحةٌ واحدة للكتالوغ كانت تُنشئ ٩٠ ألف كائن RegExp وتُجمِّعها.
final _whitespaceRun = RegExp(r'\s+');

/// يُطبِّع نصّاً للمطابقة: يُزيل الفراغات الطرفية ويوحِّد حالة الأحرف ويُقلِّص
/// الفراغات الداخلية المتكرّرة — فلا يُفسِد اختلافٌ شكليٌّ بسيط مطابقةً
/// حقيقية.
String _normalizeForMatch(String s) =>
    s.trim().toLowerCase().replaceAll(_whitespaceRun, ' ');

/// مفاتيح «اسم مطبَّع|شركة مطبَّعة» لكل اسمٍ غير فارغ في [names] — يُستعمَل من
/// جهتَي المطابقة (أدويتي وصنف الكاتلوغ) بنفس الدالة فلا تتعارض القاعدتان.
Set<String> nameManufacturerKeys(Iterable<String> names, String manufacturer) {
  final m = _normalizeForMatch(manufacturer);
  return {
    for (final n in names)
      if (n.trim().isNotEmpty) '${_normalizeForMatch(n)}|$m',
  };
}

/// هل صنف الكاتلوغ [item] مضافٌ أصلاً إلى أدويتي؟ بالباركود أولاً (مفكَّكاً من
/// الطرفين لتعدّد الرموز — شائع: ١٤٪ من الكتالوغ متعدّد الباركود)، وبالاسم
/// والشركة معاً إن تعذّر — كثيرٌ من أصناف الكتالوغ بلا باركود مسجَّل أصلاً.
bool isCatalogItemAdded(
  CatalogItem item,
  Set<String> myBarcodes,
  Set<String> myNameManufacturerKeys,
) {
  for (final token in item.barcode.split(',')) {
    final t = token.trim();
    if (t.isNotEmpty && myBarcodes.contains(t)) return true;
  }
  final itemKeys = nameManufacturerKeys([
    item.brandName,
    item.brandNameArabic,
    item.foreignName,
    item.genericName,
  ], item.manufacturerName);
  return itemKeys.any(myNameManufacturerKeys.contains);
}

/// هل الصفُّ المخزَّن — بأعمدته المفهرَسة وحدها — مضافٌ إلى أدويتي؟
///
/// نفس قاعدة [isCatalogItemAdded] حرفياً (الباركود أولاً، ثم الاسم والشركة)،
/// لكنها تقرأ من الفهرس لا من حمولةٍ مفكوكة: `code` الباركود، و`name` أسماءُ
/// الصنف مفصولةً بـ[catalogNameSeparator]، و`parentId` شركتُه.
bool _isCachedRowAdded(
  ({String? name, String? code, String? parentId}) row,
  Set<String> myBarcodes,
  Set<String> myNameManufacturerKeys,
) {
  for (final token in (row.code ?? '').split(',')) {
    final t = token.trim();
    if (t.isNotEmpty && myBarcodes.contains(t)) return true;
  }
  // مقارنةٌ مباشرة لا بناءُ مجموعةٍ لكل صفّ: [nameManufacturerKeys] تُنشئ
  // `Set` بأربعة مفاتيح، وبناؤها ٢٢٫٥ ألف مرّة في مسحةٍ واحدة ثمنٌ لا تُقابله
  // فائدة — والقاعدةُ هي هي: أيُّ اسمٍ غير فارغ مقروناً بالشركة.
  final manufacturer = _normalizeForMatch(row.parentId ?? '');
  for (final name in (row.name ?? '').split(catalogNameSeparator)) {
    if (name.trim().isEmpty) continue;
    if (myNameManufacturerKeys.contains(
      '${_normalizeForMatch(name)}|$manufacturer',
    )) {
      return true;
    }
  }
  return false;
}

/// تقدّم «المضاف من الكاتلوغ إلى أدويتي» — عدد أصناف الكتالوغ المحلي
/// المطابقة لأحد أدويتي (بالباركود أو بالاسم والشركة)، من أصل حجم الكتالوغ
/// المحلي الكامل. `null` إن لم تُزامَن النسخة المحلية بعد (لا معنى لنسبة من
/// صفر).
///
/// **يقرأ من الأعمدة المفهرَسة لا من الحمولات.** كان يفكّ ٢٢٫٥ ألف حمولة JSON
/// ويبني منها ٢٢٫٥ ألف كائناً ليقرأ ستّة حقول — وهي الحقول المفهرَسة نفسها.
/// وثمنُ ذلك لم يكن نظرياً: المسحةُ تُعاد عند **كل إضافةٍ من الكتالوغ** (تُبطِل
/// الإضافةُ قائمةَ أدويتي، فتُبطِل مفاتيحَ المطابقة، فتُبطِل هذا) — فكان كلُّ
/// «أضف» يُجمِّد الواجهة نصفَ ثانية في اللحظة التي يُنتظَر فيها أسرعُ ردّ.
///
/// قياسٌ على ٢٢٫٥ ألف صنف و٨٠٠ دواءٍ عندي: ٤٥٠ms ← ٤٠ms.
@riverpod
Future<({int added, int total})?> catalogAddedProgress(Ref ref) async {
  final local = ref.watch(catalogLocalDataSourceProvider);
  final total = await local.count();
  if (total == 0) return null;
  final barcodes = ref.watch(myMedicineBarcodesProvider);
  final nameKeys = ref.watch(myMedicineNameManufacturerKeysProvider);
  if (barcodes.isEmpty && nameKeys.isEmpty) return (added: 0, total: total);

  final rows = await local.matchKeys();

  // نسخةٌ محليّة كُتبت قبل اعتماد الفاصل ولم تُزامَن بعد: أسماؤها مدموجةٌ
  // بفراغ فلا تُفكّ، ومطابقةُ الاسم عليها تفشل بصمت. فتُطابَق بالمسار القديم
  // حتى المزامنة التالية (٦ ساعات على الأكثر) — إبطاءٌ مؤقّت أهونُ من عدّادٍ
  // ينقص بلا أن يُعلَم.
  final indexed = rows.any(
    (r) => (r.name ?? '').contains(catalogNameSeparator),
  );
  if (!indexed) {
    final items = await local.allItems();
    var legacy = 0;
    for (final it in items) {
      if (isCatalogItemAdded(it, barcodes, nameKeys)) legacy++;
    }
    return (added: legacy, total: total);
  }

  var added = 0;
  for (final r in rows) {
    if (_isCachedRowAdded(r, barcodes, nameKeys)) added++;
  }
  return (added: added, total: total);
}

/// عدد الأدوية التي تغيّر سعرها اليوم (تغيّر سعر فقط، لا الأصناف الجديدة) —
/// لبطاقة الرئيسية كما في الموبايل. `limit: 1` لأن المطلوب `totalCount` لا
/// الصفوف. يُعيد `null` بلا اتصال: البطاقة تقول «—» لا صفراً كاذباً.
final priceChangedTodayCountProvider = FutureProvider<int?>((ref) async {
  final today = PriceChangePeriod.today();
  try {
    final page = await ref
        .watch(catalogRemoteDataSourceProvider)
        .priceChanges(
          changeType: 2,
          fromUtcIso: today.fromUtcIso,
          toUtcIso: today.toUtcIso,
          limit: 1,
        );
    return page.totalCount;
  } catch (_) {
    return null;
  }
});

/// حداثةُ الكاتلوغ: متى حدّثناه، ومتى تحدّث عند الخادم — مقروءةً من القاعدة
/// بلا طلبِ شبكة، فتعمل دون اتصال.
@riverpod
Future<({DateTime? localAt, DateTime? serverAt})> catalogFreshness(
  Ref ref,
) => ref.watch(catalogSyncServiceProvider).freshness();
