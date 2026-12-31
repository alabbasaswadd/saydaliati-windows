import 'package:flutter/material.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/reports/domain/entities/inventory_report.dart';
import 'package:saydaliati/features/reports/domain/entities/stocktake.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/utils/xlsx_export.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';

/// زرّ «Excel» في شريط التقرير: يصدّر ويفتح الملف، ويُعلِم بمكانه.
class ExcelExportButton extends StatefulWidget {
  const ExcelExportButton({required this.onExport, super.key});

  /// يبني الملف ويعيد مساره، أو `null` حين لا بيانات بعد.
  final Future<String?> Function() onExport;

  @override
  State<ExcelExportButton> createState() => _ExcelExportButtonState();
}

class _ExcelExportButtonState extends State<ExcelExportButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (!planAllows(context, PlanKeys.export)) return;
    setState(() => _busy = true);
    try {
      final path = await widget.onExport();
      if (!mounted) return;
      if (path == null) {
        AppSnackbar.warning(context, 'لا بيانات لتصديرها بعد');
      } else {
        AppSnackbar.success(context, 'حُفظ الملف: $path');
      }
    } catch (e) {
      if (mounted) AppSnackbar.error(context, failureWithContext('تعذّر التصدير', e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'تصدير Excel',
        onPressed: _busy ? null : _run,
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.table_view_outlined),
      );
}

/// المخزون: صفٌّ لكل دواء × دفعة صلاحية (كما في الموبايل)، مع الكلفة والقيمة.
Future<String?> exportInventoryExcel(InventoryReport? r,
    {required String pharmacyName}) async {
  if (r == null || r.items.isEmpty) return null;
  final rows = <List<Object?>>[];
  for (final it in r.items) {
    if (it.batches.isEmpty) {
      rows.add([
        it.brandName,
        '—',
        '',
        it.quantity,
        it.baseUnitCost,
        it.stockValue,
        it.baseUnitSalePrice,
        it.isLowStock ? 'نعم' : '',
      ]);
      continue;
    }
    for (final b in it.batches) {
      rows.add([
        it.brandName,
        b.expiryDate == null ? 'بلا صلاحية' : Formatters.expiry(b.expiryDate!),
        b.daysLeft ?? '',
        b.quantity,
        b.purchasePrice,
        b.batchValue,
        it.baseUnitSalePrice,
        it.isLowStock ? 'نعم' : '',
      ]);
    }
  }
  return saveAndOpenXlsx(
    baseName: 'inventory',
    sheetName: 'المخزون',
    heading: [pharmacyName, 'تقرير المخزون — ${AppDate.ymd(DateTime.now())}'],
    headers: const [
      'الدواء',
      'تاريخ الصلاحية',
      'الأيام المتبقية',
      'الكمية',
      'كلفة الوحدة',
      'القيمة (كلفة)',
      'سعر المبيع',
      'نقص',
    ],
    rows: rows,
  );
}

/// الجرد: صفٌّ لكل دواء بكمّيته وكلفته وقيمته بسعر الكلفة وبسعر المبيع.
Future<String?> exportStocktakeExcel(Stocktake? s,
    {required String pharmacyName}) async {
  if (s == null || s.items.isEmpty) return null;
  return saveAndOpenXlsx(
    baseName: 'stocktake',
    sheetName: 'الجرد',
    heading: [pharmacyName, 'الجرد — ${AppDate.ymd(DateTime.now())}'],
    headers: const [
      'الدواء',
      'الكمية الموجودة',
      'كلفة الوحدة',
      'القيمة (كلفة)',
      'سعر المبيع',
      'القيمة (مبيع)',
    ],
    rows: [
      for (final it in s.items)
        () {
          final base = it.units.isEmpty
              ? null
              : it.units.firstWhere((u) => u.isBaseUnit,
                  orElse: () => it.units.first);
          final sale = base?.salePrice ?? 0;
          return <Object?>[
            it.brandName,
            it.onHandQuantity,
            it.purchaseCost,
            it.costValue,
            sale,
            it.onHandQuantity * sale,
          ];
        }(),
    ],
  );
}
