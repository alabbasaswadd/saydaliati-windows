import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/domain/catalog_pricing.dart';
import 'package:saydaliati/features/catalog/domain/net_price_hint.dart';
import 'package:saydaliati/features/catalog/presentation/ensure_catalog_rate.dart';
import 'package:saydaliati/features/catalog/presentation/opening_batches_dialog.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/manufacturers/manufacturer_providers.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/purchases/domain/entities/create_purchase_input.dart';
import 'package:saydaliati/features/purchases/domain/opening_balance_pricing.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:uuid/uuid.dart';

/// يتبنّى دواءً من الكاتلوغ العام ويفتحه بالكمية الموجودة على الرفّ.
///
/// هذا مسارُ الصندوق لا مسارُ الكاتلوغ. مَن مسح علبةً عند الصندوق فقيل له
/// «غير موجود» يحمل العلبة بيده ومخزونَها على رفّه، وإرسالُه إلى استمارةٍ
/// بستّة حقول في منتصف البيع يُضيّع البيعة. فيُسأل هنا السؤالَ الوحيد الذي
/// لا يُستنتَج: **كم عندك منه الآن** — ويُسجَّل الجواب فاتورةَ أوّل مدّة،
/// وهو ما يكونه المخزونُ المملوك سلفاً فعلاً.
///
/// يعيد [Medicine] المُنشأ (جاهزاً لوضعه على الفاتورة)، أو `null` إن تراجع
/// الصيدلي أو رفض الخادم.
/// [confirmFirst] يعرض نافذة «وجدناه في الكاتلوغ» قبل سؤال الكمية.
///
/// تلزم مسارَ المسح: الدواء ظهر من تلقائه ولم يطلبه أحد، فيُطابَق اسمُه
/// بالعلبة أولاً. ولا تلزم مَن اختاره بنفسه من قائمة الكاتلوغ — تأكيدُ ما
/// نقرتَه للتوّ نقرةٌ ضائعة، وتضيع عشراً لمن يُضيف عشرة أدوية.
Future<Medicine?> addCatalogItemWithOpeningQuantity({
  required BuildContext context,
  required WidgetRef ref,
  required CatalogItem item,
  String? scannedBarcode,
  bool confirmFirst = true,
}) async {
  if (confirmFirst) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _FoundInCatalogDialog(item: item),
    );
    if (confirmed != true || !context.mounted) return null;
  }

  await ensureCatalogRate(context, ref, [item]);
  if (!context.mounted) return null;

  // الحوار يحفظ بنفسه ولا يُغلق إلا بعد أن يتمّ الحفظ، فينتظر الصيدلي حيث هو
  // بدل أن يرى نافذةً تختفي ولا يدري أكُتب شيء أم لا.
  return showOpeningBatchesDialog(
    context,
    medicineName: item.displayName,
    onSave: (batches) => _createWithOpeningBatches(
      context: context,
      ref: ref,
      item: item,
      batches: batches,
      scannedBarcode: scannedBarcode,
    ),
  );
}

/// يُنشئ دواء الصيدلية من مدخل الكاتلوغ، ثم يفتحه بـ**فاتورة أول مدّة**
/// بالكمية [quantity].
///
/// نداءان بهذا الترتيب لأنهما يجيبان سؤالين مختلفين: الأول يُنشئ الدواء بلا
/// مخزون (وضع الكمية صفر في نقطة الكاتلوغ)، والثاني يُسجّل مخزوناً تملكه
/// الصيدلية **مقابل رأس المال** لا مقابل مورّدٍ لم تشترِ منه. واستلامُه
/// كفاتورة شراء كان يخترع فاتورةً لا وجود لها.
/// [catalogSalePriceInBase] بعملات الصيدلية كما هي الآن.
double catalogSalePriceNow(WidgetRef ref, CatalogItem item) =>
    catalogSalePriceInBase(
      item,
      ref.read(baseCurrencyProvider),
      ref.read(currenciesProvider).value ?? const <Currency>[],
    );

/// يُنشئ دواء الصيدلية من صنف الكاتلوغ **بلا مخزون**، ويعيده جاهزاً لسطر
/// فاتورة (بوحداته). الخادم يعيد استعمال الدواء إن كان مُضافاً من قبل،
/// فلا تكرار.
///
/// الكمية صفرٌ عن قصد: تصل على سطر الفاتورة التي يُضاف إليها، فتُقيَّد
/// (مقابل رأس المال أو المورّد) لا أن تظهر في المخزون بلا مستند.
///
/// يرمي عند رفض الخادم؛ ويعيد `null` إن لم يعُد الدواء بوحداتٍ يُسعَّر بها.
Future<Medicine?> createMedicineFromCatalog({
  required WidgetRef ref,
  required CatalogItem item,
  String? scannedBarcode,
}) async {
  final barcode = item.barcode.trim().isNotEmpty
      ? item.barcode.trim()
      : (scannedBarcode ?? '').trim();
  final medicineId = await ref.read(catalogRemoteDataSourceProvider).addToStock(
        catalogId: item.id,
        quantity: 0,
        purchasePrice: 0,
        salePrice: catalogSalePriceNow(ref, item),
        barcode: barcode,
      );

  // سحبُ الدواء المُنشأ إلى الكاش حتى تُعرَف وحداته — سطرُ الفاتورة يحتاج
  // واحدةً منها.
  await ref.read(medicineCatalogProvider.notifier).insertNew(medicineId);

  // شركةُ الدواء الجديد قد تكون جديدةً على الصيدلية — وقائمةُ الشركات
  // مُبقاةٌ حيّة، فبلا إبطالٍ لا تظهر شريحتُها في نقطة البيع حتى إعادة
  // التشغيل، ويبقى الدواء بلا لونٍ ولا تصفية.
  //
  // **لكن لا يُبطَل إلا إن كانت جديدةً فعلاً.** الإبطالُ يُعيد جلبَ القائمة
  // من الخادم، وجُلُّ ما يُضاف من الكاتلوغ شركاتُه معروفةٌ عند الصيدلية —
  // فرحلةُ شبكةٍ كاملة تُدفع في كلّ إضافةٍ ثمناً لحالةٍ نادرة.
  final known = ref.read(manufacturersProvider).value;
  final name = item.manufacturerName.trim();
  if (known == null ||
      name.isEmpty ||
      !known.any((m) => m.name.trim() == name)) {
    ref.invalidate(manufacturersProvider);
  }

  return (ref.read(medicineCatalogProvider).value ?? const <Medicine>[])
      .where((m) => m.id == medicineId)
      .firstOrNull;
}

Future<Medicine?> _createWithOpeningBatches({
  required BuildContext context,
  required WidgetRef ref,
  required CatalogItem item,
  required List<OpeningBatchInput> batches,
  String? scannedBarcode,
}) async {
  final base = ref.read(baseCurrencyProvider);
  final salePrice = catalogSalePriceNow(ref, item);

  final barcode = item.barcode.trim().isNotEmpty
      ? item.barcode.trim()
      : (scannedBarcode ?? '').trim();

  try {
    final created = await createMedicineFromCatalog(
      ref: ref,
      item: item,
      scannedBarcode: scannedBarcode,
    );

    final warehouseId = await ref.read(defaultWarehouseIdProvider.future);
    if (created == null ||
        created.units.isEmpty ||
        base == null ||
        warehouseId == null ||
        warehouseId.isEmpty) {
      // الدواء موجود، والدفعة لم تُقيَّد. يُقال ذلك صراحةً لا أن يُدّعى
      // النجاح — على الصيدلي أن يعرف أن عدّ الرفّ ما يزال ناقصاً.
      if (context.mounted) {
        AppSnackbar.error(
          context,
          'أُضيف الدواء، ولم تُقيَّد كمية أول المدّة — أدخلها من المخزون.',
        );
      }
      return created;
    }

    // الوحدة الأساسية، وهي التي يُعَدّ بها الرفّ.
    final unit = created.units.firstWhere(
      (u) => u.conversionFactor == 1,
      orElse: () => created.units.firstWhere(
        (u) => u.isDefault,
        orElse: () => created.units.first,
      ),
    );
    // سعرُ النت إن عُرف وشملته الباقة، وإلا فالتقدير من سعر المبيع.
    // المحافظة غير متاحة في نسخة ويندوز، فتُستعمل النسبة الوطنية — انظر
    // [OpeningBalancePricing.discountFor]. والكلفة تبقى قابلة للتعديل من
    // شاشة فواتير أول المدّة.
    final cost = netPriceHintOfItem(
          item,
          access: ref.read(planAccessProvider),
          base: base,
          currencies: ref.read(currenciesProvider).value ?? const <Currency>[],
        ).forUnit(unit) ??
        OpeningBalancePricing.suggestedCost(salePrice, '');
    final totalQuantity = batches.fold<double>(0, (sum, b) => sum + b.quantity);

    final result = await ref.read(purchaseRepositoryProvider).create(
          CreatePurchaseInput(
            // مفتاحُ تكرارٍ لكل محاولة: إعادةُ إرسال النداء نفسه (مهلةُ
            // شبكةٍ في طبقة النقل) لا تُنشئ قيدَي أول مدةٍ مزدوجين.
            clientRequestId: const Uuid().v4(),
            currencyId: base.id,
            warehouseId: warehouseId,
            purchaseDate: DateTime.now(),
            totalAmount: totalQuantity * cost,
            paymentMethod: PaymentMethod.cash,
            isOpeningBalance: true,
            // سطرٌ لكل دفعة: الخادم يجمع المخزون بمفتاح
            // (مستودع + دواء + صلاحية + وحدة)، فالتواريخ المختلفة تُنشئ
            // دفعاتٍ مستقلّة — وهو المقصود.
            lines: [
              for (final batch in batches)
                CreatePurchaseLineInput(
                  medicineId: created.id,
                  unitId: unit.unitId,
                  unitPrice: cost,
                  quantity: batch.quantity,
                  expiryDate: batch.expiry,
                  // الباركود يُلحَق بالسطر الأول وحده: تكرارُه على كل سطر
                  // يطلب من الخادم كتابته مرّاتٍ بلا فائدة.
                  scannedBarcode: identical(batch, batches.first) &&
                          created.barcode.trim().isEmpty &&
                          barcode.isNotEmpty
                      ? barcode
                      : null,
                ),
            ],
          ),
        );

    final outcome = created;
    await result.fold(
      (_) async {
        ref
          ..invalidate(stockListProvider)
          ..invalidate(inventoryReportProvider)
          ..invalidate(purchasesListProvider)
          ..invalidate(openingBalancesListProvider)
          ..invalidate(dashboardProvider);
        // **قراءةٌ في الخلفية لا في الطريق.** كانت تُنتظَر هنا رحلةُ شبكةٍ
        // ثالثة قبل أن يصل الدواءُ إلى الفاتورة، وما تُحدِّثه (سجلُّ الدواء
        // بعد فاتورة أول المدّة) ليس ممّا يُقرأ في السطر الذي يُضاف للتوّ:
        // اسمُه ووحداتُه وسعرُه جاءت مع إنشائه. فتمضي الإضافةُ ويُحدَّث
        // السجلُّ بعدها.
        unawaited(
          ref.read(medicineCatalogProvider.notifier).insertNew(created.id),
        );
        if (context.mounted) {
          AppSnackbar.success(
            context,
            'أُضيف «${item.displayName}» إلى مخزونك بكمية '
            '${Formatters.qty(totalQuantity)}'
            '${batches.length > 1 ? ' في ${batches.length} دفعات' : ''}',
          );
        }
      },
      (failure) async {
        if (context.mounted) showFailureSnackbar(context, failure);
      },
    );
    return outcome;
  } catch (e) {
    if (context.mounted) showFailureSnackbar(context, e);
    return null;
  }
}

// ── «وجدناه في الكاتلوغ» ──────────────────────────────────────────────────

/// جوابُ مسحٍ لم يُصب، ومعه الاسمُ الذي يُطابقه الصيدلي بالعلبة التي بيده
/// قبل أن يلتزم بشيء.
class _FoundInCatalogDialog extends StatelessWidget {
  const _FoundInCatalogDialog({required this.item});

  final CatalogItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;

    return Dialog(
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: semantic.success.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: AppSizes.iconLg,
                    color: semantic.success,
                  ),
                ),
              ),
              AppSpacing.vMd,
              Center(
                child: Text(
                  'وجدناه في الكاتلوغ',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              AppSpacing.vSm,
              // الاسم هو مقصد هذا الحوار: به يُطابق الصيدلي العلبةَ التي
              // بيده قبل أن يُضيف شيئاً.
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: AppRadius.brMd,
                  border: Border.all(color: semantic.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.displayName,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (item.manufacturerName.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          item.manufacturerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: semantic.textSecondary),
                        ),
                      ),
                  ],
                ),
              ),
              AppSpacing.vSm,
              Text(
                'هذا الدواء ليس في مخزونك بعد. أضِفه الآن وأكمل البيع.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: semantic.textSecondary),
              ),
              AppSpacing.vXl,
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: AppSizes.buttonHeightSm,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text(AppStrings.cancel),
                      ),
                    ),
                  ),
                  AppSpacing.hMd,
                  Expanded(
                    child: SizedBox(
                      height: AppSizes.buttonHeightSm,
                      child: FilledButton.icon(
                        onPressed: () => Navigator.pop(context, true),
                        icon: const Icon(
                          Icons.add_business_outlined,
                          size: AppSizes.iconSm,
                        ),
                        label: const Text('أضِفه إلى مخزوني'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

