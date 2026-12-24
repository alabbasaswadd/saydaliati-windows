import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/currencies/domain/currency_conversion.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/purchases/domain/entities/create_purchase_input.dart';
import 'package:saydaliati/features/purchases/domain/expiry_month.dart';
import 'package:saydaliati/features/purchases/domain/opening_balance_pricing.dart';
import 'package:saydaliati/features/purchases/presentation/widgets/month_year_picker.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:uuid/uuid.dart';

/// سعر بيع صنف الكاتلوغ بالعملة الأساسية — الكاتلوغ يُسعّر بعملته.
double catalogSalePriceInBase(
    CatalogItem item, Currency? base, List<Currency> currencies) {
  final v = item.pricePublic;
  if (v <= 0) return 0;
  final itemCurrency =
      currencies.where((c) => c.code == item.currency).firstOrNull;
  if (itemCurrency != null &&
      base != null &&
      itemCurrency.id != base.id &&
      itemCurrency.exchangeRate > 0) {
    return convertToBase(v, base, itemCurrency);
  }
  return v;
}

/// يطابق صنف الكاتلوغ بدواءٍ من أدويتي: الباركود، ثم الاسم التجاري مع الشركة.
///
/// **بلا الاسم العلمي** — بخلاف إشارة ✓ في الكاتلوغ ([isCatalogItemAdded]):
/// هنا المطابقة تقرّر على أيّ دواءٍ تُحجَز الكمية، وصنفان من الشركة نفسها
/// بالمادة الفعّالة نفسها (باراسيتامول ٥٠٠ و١٠٠٠) دواءان مختلفان.
Medicine? matchOwnedMedicine(CatalogItem item, List<Medicine> owned) {
  final tokens = item.barcode
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toSet();
  final keys = nameManufacturerKeys(
    [item.brandName, item.brandNameArabic, item.foreignName],
    item.manufacturerName,
  );
  for (final m in owned) {
    if (m.barcode
        .split(',')
        .map((e) => e.trim())
        .any((c) => c.isNotEmpty && tokens.contains(c))) {
      return m;
    }
  }
  for (final m in owned) {
    final mk = nameManufacturerKeys(
      [m.brandName, m.brandNameArabic, m.foreignName],
      m.manufacturerName ?? '',
    );
    if (mk.any(keys.contains)) return m;
  }
  return null;
}

/// سطرٌ في الإضافة الجماعية.
class _BulkLine {
  _BulkLine(this.item);
  final CatalogItem item;
  final qty = TextEditingController();
  DateTime? expiry;
  double get quantity => Formatters.parse(qty.text) ?? 0;
}

/// الإضافة الجماعية من الكاتلوغ — منقولة من الموبايل.
///
/// الأصناف المحدَّدة تُضاف إلى «أدويتي» دفعةً واحدة (ما كان مضافاً يُطابَق
/// ولا يُكرَّر)، وما كُتبت له كمية يُحجَز على **فاتورة أول مدة واحدة**
/// بدفعاته وتواريخه — بدل فتح كل صنفٍ وحده.
///
/// يعيد `true` إن حُفظ شيء.
Future<bool> showCatalogBulkAddDialog(
  BuildContext context,
  List<CatalogItem> items,
) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _BulkAddDialog(items: items),
    ) ??
    false;

class _BulkAddDialog extends ConsumerStatefulWidget {
  const _BulkAddDialog({required this.items});
  final List<CatalogItem> items;

  @override
  ConsumerState<_BulkAddDialog> createState() => _BulkAddDialogState();
}

class _BulkAddDialogState extends ConsumerState<_BulkAddDialog> {
  late final List<_BulkLine> _lines = [
    for (final it in widget.items) _BulkLine(it),
  ];
  bool _saving = false;
  String _progress = '';

  @override
  void dispose() {
    for (final l in _lines) {
      l.qty.dispose();
    }
    super.dispose();
  }

  Future<void> _pickExpiry(_BulkLine l) async {
    final pick = await showMonthYearPicker(context,
        initial: l.expiry, title: 'انتهاء ${l.item.displayName}');
    if (pick == null || !mounted) return;
    setState(() => l.expiry = pick.date);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _progress = '';
    });
    final currencies =
        ref.read(currenciesProvider).value ?? const <Currency>[];
    final base = currencies.where((c) => c.isBaseCurrency).firstOrNull ??
        currencies.firstOrNull;
    final remote = ref.read(catalogRemoteDataSourceProvider);
    final booked = <CreatePurchaseLineInput>[];
    var created = 0;
    var total = 0.0;

    try {
      // **الإنشاءُ أوّلاً كلُّه، ثمّ القراءةُ دفعةً واحدة.** كان كلُّ صنفٍ
      // يُنشأ ثمّ يُقرأ ثمّ تُنشَر الحالة: عشرون صنفاً = أربعون رحلةَ شبكةٍ
      // بالتتابع، وعشرون إعادةَ فرزٍ لقائمة الأدوية وإعادةَ بناءٍ لشبكة
      // الكروت خلف الحوار — فيبدو الجهازُ متجمّداً وهو يعمل.
      final createdIds = <String>[];
      for (var i = 0; i < _lines.length; i++) {
        final l = _lines[i];
        setState(() => _progress = '${i + 1} / ${_lines.length}');
        final owned =
            ref.read(medicineCatalogProvider).value ?? const <Medicine>[];
        if (matchOwnedMedicine(l.item, owned) != null) continue;
        final id = await remote.addToStock(
          catalogId: l.item.id,
          quantity: 0,
          purchasePrice: 0,
          salePrice: catalogSalePriceInBase(l.item, base, currencies),
          barcode: l.item.barcode,
        );
        createdIds.add(id);
        created++;
      }

      if (createdIds.isNotEmpty) {
        setState(() => _progress = 'قراءة الأصناف…');
        await ref.read(medicineCatalogProvider.notifier).insertAll(createdIds);
      }

      // وبعد أن صارت كلُّها في القائمة، تُبنى أسطرُ أول المدّة.
      final owned =
          ref.read(medicineCatalogProvider).value ?? const <Medicine>[];
      for (final l in _lines) {
        final medicine = matchOwnedMedicine(l.item, owned);
        if (medicine == null) {
          throw StateError('تعذّرت إضافة «${l.item.displayName}»');
        }
        if (l.quantity <= 0) continue;
        final units = medicine.units;
        if (units.isEmpty) {
          throw StateError('«${l.item.displayName}» بلا وحدة مسعَّرة');
        }
        // الكمية تُعدّ بالوحدة الأساسية (العلبة كما على الرفّ).
        final unit = units.firstWhere((u) => u.conversionFactor == 1,
            orElse: () => units.firstWhere((u) => u.isDefault,
                orElse: () => units.first));
        final cost =
            OpeningBalancePricing.suggestedCost(unit.salePrice, '');
        total += cost * l.quantity;
        booked.add(CreatePurchaseLineInput(
          medicineId: medicine.id,
          unitId: unit.unitId,
          unitPrice: cost,
          quantity: l.quantity,
          expiryDate: l.expiry,
        ));
      }

      if (booked.isNotEmpty) {
        final warehouseId = await ref.read(defaultWarehouseIdProvider.future);
        if (base == null || warehouseId == null || warehouseId.isEmpty) {
          throw StateError(base == null
              ? 'لا عملة أساسية — لم تُحفظ الكميات'
              : 'لا مستودع افتراضي — لم تُحفظ الكميات');
        }
        setState(() => _progress = 'فاتورة أول المدة…');
        final result =
            await ref.read(purchaseRepositoryProvider).create(CreatePurchaseInput(
                  clientRequestId: const Uuid().v4(),
                  currencyId: base.id,
                  warehouseId: warehouseId,
                  purchaseDate: DateTime.now(),
                  totalAmount: total,
                  paymentMethod: PaymentMethod.cash,
                  isOpeningBalance: true,
                  note: 'إضافة جماعية من الكاتلوغ',
                  lines: booked,
                ));
        final failure = result.fold((_) => null, (f) => f);
        if (failure != null) throw failure;
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      // ما أُنشئ من أدوية قبل الخطأ باقٍ — يُحدَّث العرض ليظهر.
      ref.invalidate(medicineCatalogProvider);
      showFailureSnackbar(context, e);
      return;
    }

    ref
      ..invalidate(medicineCatalogProvider)
      ..invalidate(stockListProvider)
      ..invalidate(inventoryReportProvider)
      ..invalidate(stocktakeProvider)
      ..invalidate(purchasesListProvider)
      ..invalidate(openingBalancesListProvider)
      ..invalidate(dashboardProvider);
    if (!mounted) return;
    AppSnackbar.success(
      context,
      'أُضيف $created دواء جديد'
      '${booked.isEmpty ? '' : '، و${booked.length} صنف بكمياته على فاتورة أول مدة'}',
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final owned = ref.watch(medicineCatalogProvider).value ?? const [];
    return AlertDialog(
      title: Text('إضافة ${_lines.length} صنف من الكاتلوغ'),
      content: SizedBox(
        width: 720,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'تُضاف كلها إلى أدويتي. اكتب كمية لما عندك منه على الرفّ فيُسجَّل '
              'فاتورةَ أول مدة واحدة؛ والفارغ يُضاف بلا مخزون.',
              style:
                  theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: ListView.separated(
                itemCount: _lines.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final l = _lines[i];
                  final isOwned = matchOwnedMedicine(l.item, owned) != null;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(l.item.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              Text(
                                isOwned
                                    ? 'موجود في أدويتي'
                                    : l.item.manufacturerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                    color: isOwned
                                        ? Colors.green.shade700
                                        : theme.hintColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        SizedBox(
                          width: 90,
                          child: TextField(
                            controller: l.qty,
                            enabled: !_saving,
                            textAlign: TextAlign.center,
                            decoration: const InputDecoration(
                                isDense: true, hintText: 'الكمية'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        SizedBox(
                          width: 130,
                          child: OutlinedButton.icon(
                            onPressed: _saving || l.quantity <= 0
                                ? null
                                : () => _pickExpiry(l),
                            icon: const Icon(Icons.event_outlined, size: 16),
                            label: Text(
                              l.expiry == null
                                  ? 'الانتهاء'
                                  : ExpiryMonth.format(l.expiry!),
                              textDirection: TextDirection.ltr,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'إزالة من القائمة',
                          onPressed: _saving || _lines.length == 1
                              ? null
                              : () => setState(() {
                                    _lines.removeAt(i).qty.dispose();
                                  }),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (_saving)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.md),
            child: Text(_progress, style: theme.textTheme.bodySmall),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.playlist_add_check),
          label: const Text('إضافة'),
        ),
      ],
    );
  }
}
