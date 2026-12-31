import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/refresh/ledger_refresh.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/accounts/account_providers.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/expenses/presentation/pages/expenses_list_page.dart';
import 'package:saydaliati/features/purchases/presentation/pages/purchase_detail_page.dart';
import 'package:saydaliati/features/purchases/presentation/pages/purchase_returns_list_page.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/features/reports/domain/report_period.dart';
import 'package:saydaliati/features/reports/presentation/pages/adjustments_report_page.dart';
import 'package:saydaliati/features/sales/presentation/pages/sale_detail_page.dart';
import 'package:saydaliati/features/sales/presentation/pages/sale_returns_list_page.dart';
import 'package:saydaliati/features/sales/sale_providers.dart';
import 'package:saydaliati/features/settings/report_pharmacy_name.dart';
import 'package:saydaliati/features/vouchers/domain/entities/voucher.dart';
import 'package:saydaliati/features/vouchers/presentation/pages/voucher_entry_page.dart';
import 'package:saydaliati/features/vouchers/presentation/pages/voucher_form_dialog.dart';
import 'package:saydaliati/features/vouchers/presentation/utils/voucher_pdf.dart';
import 'package:saydaliati/features/vouchers/presentation/widgets/voucher_view_dialog.dart';
import 'package:saydaliati/features/vouchers/voucher_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/buttons/app_refresh_button.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:trina_grid/trina_grid.dart';

/// السندات (قيود محاسبية): اليدوي يُعدَّل ويُحذف من هنا، والمولّد من فاتورة أو
/// مصروف أو مرتجع أو مخزون للعرض فقط — يتغيّر بتغيّر مصدره، وأيقونةٌ تفتحه.

/// الأحدث أولاً — **بترتيبٍ كليّ لا يترك المتساوين للصدفة.**
///
/// `List.sort` في Dart غير مستقرّ، والمقارنة بالتاريخ وحده تجعل سندات اليوم
/// الواحد (وكثيرٌ منها يُكتب بمُنتقي تاريخٍ بلا وقت فتتطابق إلى الثانية)
/// تتبادل أماكنها بين بناءٍ وآخر بلا سبب ظاهر. المعرّف يحسم ما تبقّى: لا
/// معنى له في ذاته، لكنه يُثبّت الترتيب.
int _newestFirst(Voucher a, Voucher b) {
  final byDate = b.date.compareTo(a.date);
  return byDate != 0 ? byDate : b.id.compareTo(a.id);
}

class VouchersListPage extends ConsumerWidget {
  const VouchersListPage({super.key});

  static const _fDate = 'date';
  static const _fTime = 'time';
  static const _fDesc = 'desc';
  static const _fDebit = 'debit';
  static const _fCredit = 'credit';
  static const _fAmount = 'amount';
  static const _fCurrency = 'currency';
  static const _fActions = 'actions';
  static const _fId = '_id';

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const VoucherEntryPage()),
    );
    if (!context.mounted) return;
    refreshLedgerViews(ref);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Voucher v, List<Account> accounts) async {
    if (v.hasOrigin) {
      await showErrorDialog(context, message: v.lockedReason);
      return;
    }
    if (!v.isTwoSided) {
      await showErrorDialog(context,
          message: 'هذا السند له أكثر من طرفين — احذفه وأنشئه من جديد');
      return;
    }
    if (accounts.isEmpty) {
      AppSnackbar.error(context, 'لم تُحمَّل الحسابات بعد — أعد المحاولة');
      ref.invalidate(accountsListProvider);
      return;
    }
    final saved = await showVoucherFormDialog(context, accounts: accounts, existing: v);
    if (saved != true || !context.mounted) return;
    refreshLedgerViews(ref);
    AppSnackbar.success(context, AppStrings.updatedSuccess);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Voucher v) async {
    if (v.hasOrigin) {
      await showErrorDialog(context, message: v.lockedReason);
      return;
    }
    final ok = await showDeleteConfirmationDialog(context, itemName: v.description);
    if (!ok || !context.mounted) return;
    final result = await ref.read(voucherRepositoryProvider).delete(v.id);
    if (!context.mounted) return;
    result.fold(
      (_) {
        refreshLedgerViews(ref);
        AppSnackbar.success(context, AppStrings.deletedSuccess);
      },
      (failure) => showFailureSnackbar(context, failure),
    );
  }

  Future<void> _openOrigin(BuildContext context, WidgetRef ref, Voucher v) async {
    final id = v.originId;
    if (id == null) return;

    switch (v.originType) {
      case 'Sale':
        final result = await ref.read(saleRepositoryProvider).getSale(id);
        if (!context.mounted) return;
        result.fold(
          (sale) => Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => SaleDetailPage(sale: sale))),
          (failure) => showFailureSnackbar(context, failure),
        );
      case 'Purchase':
        final result = await ref.read(purchaseRepositoryProvider).getPurchase(id);
        if (!context.mounted) return;
        result.fold(
          (purchase) => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => PurchaseDetailPage(purchase: purchase))),
          (failure) => showFailureSnackbar(context, failure),
        );
      case 'Expense':
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const ExpensesListPage()));
      case 'SaleReturn':
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const SaleReturnsListPage()));
      case 'PurchaseReturn':
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const PurchaseReturnsListPage()));
      case 'StockAdjustment':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => AdjustmentsReportPage(
                initialPeriod: ReportPeriod.month(v.date.toLocal()))));
    }
  }

  void _view(BuildContext context, WidgetRef ref, Voucher v) =>
      showVoucherViewDialog(
        context,
        voucher: v,
        baseSymbol: ref.read(baseCurrencyProvider)?.symbol ?? '',
        onOpenOrigin: () => _openOrigin(context, ref, v),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(vouchersListProvider);
    final accounts = ref.watch(accountsListProvider).value ?? const <Account>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('السندات'),
        actions: [
          AppRefreshButton(
            onRefresh: () => ref.refresh(vouchersListProvider.future),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: SizedBox(
              height: 36,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('سند جديد'),
                onPressed: () => _add(context, ref),
              ),
            ),
          ),
        ],
      ),
      body: async.when(
        loading: () => const LoadingState(),
        error: (e, _) =>
            ErrorState.fromError(e, onRetry: () => ref.invalidate(vouchersListProvider)),
        data: (vouchers) => vouchers.isEmpty
            ? const EmptyState(
                icon: Icons.description_outlined, message: 'لا توجد سندات بعد')
            : Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: _VouchersGrid(
                  // الأحدث تاريخاً ووقتاً أولاً.
                  vouchers: [...vouchers]..sort(_newestFirst),
                  onDelete: (v) => _delete(context, ref, v),
                  onEdit: (v) => _edit(context, ref, v, accounts),
                  onOpenOrigin: (v) => _openOrigin(context, ref, v),
                  onView: (v) => _view(context, ref, v),
                ),
              ),
      ),
    );
  }
}

class _VouchersGrid extends ConsumerWidget {
  const _VouchersGrid({
    required this.vouchers,
    required this.onDelete,
    required this.onEdit,
    required this.onOpenOrigin,
    required this.onView,
  });

  final List<Voucher> vouchers;
  final ValueChanged<Voucher> onDelete;
  final ValueChanged<Voucher> onEdit;
  final ValueChanged<Voucher> onOpenOrigin;
  final ValueChanged<Voucher> onView;

  /// سعر صرف عملة السند — للتحويل من الأساسية حين لا يرسل السيرفر المبلغ الأصلي.
  double _displayAmount(Voucher v, Map<String, double> rateByCode) {
    final known = v.knownOriginalTotal;
    if (known != null) return known;
    final code = v.currencyCode;
    if (code != null) {
      final rate = rateByCode[code] ?? 0.0;
      if (rate > 0) return v.totalDebit * rate;
    }
    return v.totalDebit;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencies = ref.watch(currenciesProvider).value ?? const [];
    final rateByCode = {for (final c in currencies) c.code: c.exchangeRate};
    final byId = {for (final v in vouchers) v.id: v};

    return AppGrid(
      key: ValueKey('${vouchers.length ^ vouchers.hashCode}-${rateByCode.length}'),
      columns: [
        appGridTextColumn('التاريخ', VouchersListPage._fDate,
            width: 110, textAlign: TrinaColumnTextAlign.center),
        appGridTextColumn('الوقت', VouchersListPage._fTime,
            width: 80, textAlign: TrinaColumnTextAlign.center),
        appGridTextColumn('البيان', VouchersListPage._fDesc, width: 200),
        appGridTextColumn('مدين', VouchersListPage._fDebit, width: 180),
        appGridTextColumn('دائن', VouchersListPage._fCredit, width: 180),
        appGridNumberColumn('المبلغ', VouchersListPage._fAmount, width: 120,
            renderer: (ctx) {
          final v = ctx.cell.value;
          final n = v is num ? v.toDouble() : 0.0;
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              Formatters.number(n),
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: context.semantic.success, fontWeight: FontWeight.w700),
            ),
          );
        }),
        appGridTextColumn('العملة', VouchersListPage._fCurrency,
            width: 90, textAlign: TrinaColumnTextAlign.center),
        TrinaColumn(
          title: '',
          field: VouchersListPage._fActions,
          type: TrinaColumnType.text(),
          width: 190,
          enableEditingMode: false,
          enableContextMenu: false,
          enableFilterMenuItem: false,
          enableSorting: false,
          renderer: (ctx) {
            final v = byId[ctx.row.cells[VouchersListPage._fId]?.value];
            if (v == null) return const SizedBox.shrink();
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'عرض السند',
                  onPressed: () => onView(v),
                ),
                // السند PDF بهوية الصيدلية — للطباعة أو الإرسال، كما في الموبايل.
                IconButton(
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'تصدير PDF',
                  onPressed: () async {
                    try {
                      await shareVoucherPdf(
                        v,
                        pharmacyName:
                            await ref.read(reportPharmacyNameProvider)(),
                      );
                    } catch (e) {
                      if (context.mounted) showFailureSnackbar(context, e);
                    }
                  },
                ),
                if (v.canOpenOrigin)
                  IconButton(
                    icon: const Icon(Icons.open_in_new, size: 16),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'الذهاب إلى المصدر',
                    onPressed: () => onOpenOrigin(v),
                  ),
                if (!v.hasOrigin)
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    visualDensity: VisualDensity.compact,
                    tooltip: AppStrings.edit,
                    onPressed: () => onEdit(v),
                  ),
                if (!v.hasOrigin)
                  IconButton(
                    icon: Icon(Icons.delete_outline,
                        size: 16, color: Theme.of(context).colorScheme.error),
                    visualDensity: VisualDensity.compact,
                    tooltip: AppStrings.delete,
                    onPressed: () => onDelete(v),
                  ),
              ],
            );
          },
        ),
        TrinaColumn(
            title: '', field: VouchersListPage._fId, type: TrinaColumnType.text(), hide: true),
      ],
      rows: [
        for (final v in vouchers)
          TrinaRow(cells: {
            VouchersListPage._fDate: TrinaCell(value: AppDate.ymd(v.date)),
            VouchersListPage._fTime: TrinaCell(value: AppDate.hm(v.date)),
            VouchersListPage._fDesc: TrinaCell(value: v.description),
            VouchersListPage._fDebit: TrinaCell(value: v.debitAccountName),
            VouchersListPage._fCredit: TrinaCell(value: v.creditAccountName),
            VouchersListPage._fAmount: TrinaCell(value: _displayAmount(v, rateByCode)),
            VouchersListPage._fCurrency: TrinaCell(value: v.currencyCode ?? ''),
            VouchersListPage._fId: TrinaCell(value: v.id),
          }),
      ],
    );
  }
}
