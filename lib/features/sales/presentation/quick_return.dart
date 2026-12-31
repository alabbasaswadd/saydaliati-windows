/// المرتجع السريع — من الفاتورة نفسها، لا من شاشةٍ تبدأ بالسؤال «أيّ فاتورة؟».
///
/// شاشتا المرتجع الكاملتان تبقيان لِما يحتاج اختياراً دقيقاً (بعضُ كمية
/// صنف). أما الحالتان الغالبتان — «الزبون أعاد كل ما اشتراه» و«هذا الصنف
/// تالف/مرفوض» — فقرارٌ واحد: نافذةٌ من تفاصيل الفاتورة، تأكيدٌ يقول الكميةَ
/// والقيمة، وانتهى. منقولة من تطبيق الموبايل.
///
/// **القيمة المعروضة هي القيمة التي تُقيَّد**: الخادم يُسعّر المرتجع بصافي
/// الوحدة (`netUnitPrice`، بعد حسم السطر ونصيبه من حسم الفاتورة).
///
/// **والمتبقّي من الخادم لا يُحسب هنا**: كم أُرجع سابقاً، وكم بقي في المخزون
/// ليُعاد إلى المورّد — يُقرأ لحظةَ فتح النافذة لا يُخمَّن من الفاتورة
/// المعروضة.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/refresh/ledger_refresh.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/purchases/domain/entities/purchase_return.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/features/sales/domain/entities/sale_return.dart';
import 'package:saydaliati/features/sales/presentation/providers/sales_provider.dart';
import 'package:saydaliati/features/sales/sale_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

/// سطرٌ قابل للإرجاع بصيغةٍ واحدة للبيع والشراء.
class _Line {
  const _Line({
    required this.id,
    required this.name,
    required this.unitName,
    required this.original,
    required this.returned,
    required this.returnable,
    required this.netUnitPrice,
    this.limitedByStock = false,
  });

  final String id;
  final String name;
  final String unitName;
  final double original;
  final double returned;

  /// ما يمكن إرجاعه الآن (للمشتريات: الأصغر بين المتبقّي والموجود بالمخزون).
  final double returnable;
  final double netUnitPrice;

  /// جزءٌ من الدفعة بِيع، فالقابل للإرجاع أقلّ من المتبقّي على الفاتورة.
  final bool limitedByStock;

  double refundFor(double q) => q * netUnitPrice;
}

/// يفتح نافذة المرتجع السريع لفاتورة بيع. يعيد `true` إن سُجّل مرتجع.
Future<bool> showQuickSaleReturnDialog(
  BuildContext context, {
  required String saleId,
  required int invoiceNumber,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _QuickReturnDialog(
        isSale: true,
        documentId: saleId,
        invoiceNumber: invoiceNumber,
      ),
    ) ??
    false;

/// يفتح نافذة المرتجع السريع لفاتورة شراء (إرجاع إلى المورّد).
Future<bool> showQuickPurchaseReturnDialog(
  BuildContext context, {
  required String purchaseId,
  required int invoiceNumber,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _QuickReturnDialog(
        isSale: false,
        documentId: purchaseId,
        invoiceNumber: invoiceNumber,
      ),
    ) ??
    false;

class _QuickReturnDialog extends ConsumerStatefulWidget {
  const _QuickReturnDialog({
    required this.isSale,
    required this.documentId,
    required this.invoiceNumber,
  });

  final bool isSale;
  final String documentId;
  final int invoiceNumber;

  @override
  ConsumerState<_QuickReturnDialog> createState() => _QuickReturnDialogState();
}

class _QuickReturnDialogState extends ConsumerState<_QuickReturnDialog> {
  late Future<List<_Line>> _lines = _load();
  bool _sending = false;

  Future<List<_Line>> _load() async {
    if (widget.isSale) {
      final lines = await ref
          .refresh(saleReturnableLinesProvider(widget.documentId).future);
      return [
        for (final l in lines)
          _Line(
            id: l.saleItemId,
            name: l.medicineName,
            unitName: l.unitName,
            original: l.originalQuantity,
            returned: l.returnedQuantity,
            returnable: l.remainingQuantity,
            netUnitPrice: l.netUnitPrice,
          ),
      ];
    }
    final lines = await ref
        .refresh(purchaseReturnableLinesProvider(widget.documentId).future);
    return [
      for (final l in lines)
        _Line(
          id: l.purchaseItemId,
          name: l.medicineName,
          unitName: l.unitName,
          original: l.originalQuantity,
          returned: l.returnedQuantity,
          returnable: l.maxReturnable,
          netUnitPrice: l.netUnitPrice,
          limitedByStock: l.maxReturnable < l.remainingQuantity,
        ),
    ];
  }

  String _money(double v) =>
      Formatters.money(v, ref.read(baseCurrencyProvider)?.symbol);

  Future<void> _returnAll(List<_Line> lines) async {
    final open = lines.where((l) => l.returnable > 0).toList();
    if (open.isEmpty) return;
    final pieces = open.fold<double>(0, (s, l) => s + l.returnable);
    final amount = open.fold<double>(0, (s, l) => s + l.refundFor(l.returnable));
    final partial = open.length != lines.length ||
        open.any((l) => l.returned > 0 || l.limitedByStock);
    final ok = await showConfirmationDialog(
      context,
      title: 'إرجاع الفاتورة #${widget.invoiceNumber}',
      message: 'سيُرجَع ${Formatters.integer(open.length)} صنف '
          '(${Formatters.qty(pieces)} قطعة) بقيمة ${_money(amount)}.'
          '${partial ? '\n\nيُرجَع ما تبقّى فقط: بعض الأسطر أُرجعت سابقاً'
              '${widget.isSale ? '' : ' أو بِيع جزءٌ منها'}.' : ''}',
      confirmLabel: 'إرجاع',
      icon: Icons.assignment_return_outlined,
    );
    if (!ok || !mounted) return;
    await _submit({for (final l in open) l.id: l.returnable});
  }

  Future<void> _returnOne(_Line l) async {
    final ok = await showConfirmationDialog(
      context,
      title: 'إرجاع هذا الصنف',
      message: 'سيُرجَع ${l.name}: ${Formatters.qty(l.returnable)} '
          '${l.unitName} بقيمة ${_money(l.refundFor(l.returnable))}.'
          '${l.limitedByStock ? '\n\nالكمية محدودة بما بقي في المخزون من هذه الدفعة.' : ''}',
      confirmLabel: 'إرجاع',
      icon: Icons.assignment_return_outlined,
    );
    if (!ok || !mounted) return;
    await _submit({l.id: l.returnable});
  }

  Future<void> _submit(Map<String, double> quantities) async {
    setState(() => _sending = true);
    final now = DateTime.now();
    final result = widget.isSale
        ? await ref.read(saleReturnRepositoryProvider).createReturn(
              CreateSaleReturnInput(
                saleId: widget.documentId,
                returnDate: now,
                reason: 'مرتجع سريع',
                lines: [
                  for (final e in quantities.entries)
                    SaleReturnLineInput(saleItemId: e.key, quantity: e.value),
                ],
              ),
            )
        : await ref.read(purchaseReturnRepositoryProvider).createReturn(
              CreatePurchaseReturnInput(
                purchaseId: widget.documentId,
                returnDate: now,
                reason: 'مرتجع سريع',
                lines: [
                  for (final e in quantities.entries)
                    PurchaseReturnLineInput(
                        purchaseItemId: e.key, quantity: e.value),
                ],
              ),
            );
    if (!mounted) return;
    setState(() => _sending = false);
    result.fold(
      (_) {
        _invalidate();
        AppSnackbar.success(context, 'سُجّل المرتجع');
        Navigator.of(context).pop(true);
      },
      (failure) => showFailureSnackbar(context, failure),
    );
  }

  void _invalidate() {
    refreshLedgerViews(ref);
    ref.invalidate(stockListProvider);
    ref.invalidate(inventoryReportProvider);
    ref.invalidate(dashboardProvider);
    if (widget.isSale) {
      ref.invalidate(saleReturnableLinesProvider(widget.documentId));
      ref.invalidate(saleReturnsListProvider);
      ref.invalidate(salesListProvider);
    } else {
      ref.invalidate(purchaseReturnableLinesProvider(widget.documentId));
      ref.invalidate(purchaseReturnsListProvider);
      ref.invalidate(purchasesListProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.assignment_return_outlined),
          const SizedBox(width: 8),
          Text('مرتجع سريع — فاتورة #${widget.invoiceNumber}'),
        ],
      ),
      content: SizedBox(
        width: 640,
        height: 420,
        child: FutureBuilder<List<_Line>>(
          future: _lines,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const LoadingState(message: 'جارٍ قراءة الفاتورة…');
            }
            if (snap.hasError) {
              return ErrorState.fromError(snap.error!,
                  onRetry: () => setState(() => _lines = _load()));
            }
            final lines = snap.data ?? const <_Line>[];
            if (lines.every((l) => l.returnable <= 0)) {
              return EmptyState(
                icon: Icons.assignment_turned_in_outlined,
                message: widget.isSale
                    ? 'لا شيء متبقٍّ للإرجاع — أُرجعت الفاتورة كلها سابقاً'
                    : 'لا شيء قابل للإرجاع — أُرجع أو بِيع كل ما في الفاتورة',
              );
            }
            return ListView.separated(
              itemCount: lines.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final l = lines[i];
                final can = l.returnable > 0;
                return ListTile(
                  title: Text(l.name,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    'المباع ${Formatters.qty(l.original)} ${l.unitName}'
                    '${l.returned > 0 ? ' · أُرجع ${Formatters.qty(l.returned)}' : ''}'
                    ' · القابل للإرجاع ${Formatters.qty(l.returnable)}'
                    '${l.limitedByStock ? ' (محدود بالمخزون)' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (can)
                        Text(_money(l.refundFor(l.returnable)),
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: can && !_sending ? () => _returnOne(l) : null,
                        child: const Text('إرجاع'),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(false),
          child: const Text('إغلاق'),
        ),
        FutureBuilder<List<_Line>>(
          future: _lines,
          builder: (context, snap) {
            final lines = snap.data ?? const <_Line>[];
            final any = lines.any((l) => l.returnable > 0);
            return FilledButton.icon(
              onPressed: any && !_sending ? () => _returnAll(lines) : null,
              icon: _sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.assignment_return),
              label: const Text('إرجاع الفاتورة كاملة'),
            );
          },
        ),
      ],
    );
  }
}
