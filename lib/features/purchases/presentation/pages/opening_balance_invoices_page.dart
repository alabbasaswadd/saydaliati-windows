import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:saydaliati/app/router/app_routes.dart';
import 'package:saydaliati/app/shell/tabs/tabs_controller.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/permissions/permission_codes.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/refresh/ledger_refresh.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/purchases/domain/entities/purchase.dart';
import 'package:saydaliati/features/purchases/presentation/pages/purchase_create_page.dart';
import 'package:saydaliati/features/purchases/presentation/pages/purchase_detail_page.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/shared/widgets/buttons/app_refresh_button.dart';
import 'package:saydaliati/shared/widgets/cards/invoice_card.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

/// فواتير أول المدة — مخزون افتتاحي بلا مورّد، مقيَّد مقابل رأس المال
/// (راجع `PurchaseCreatePage.isOpeningBalance`). نفس بناء [PurchasesListPage]
/// المبسَّط: لا فلاتر هنا — عدد هذه الفواتير قليل عادةً (إعداد أوّلي مرّة أو
/// مرّات قليلة)، لا يستحق لوحة فلترة كاملة.
class OpeningBalanceInvoicesPage extends ConsumerWidget {
  const OpeningBalanceInvoicesPage({super.key});

  /// إلى شاشة «الجرد» الوحيدة (من الشريط الجانبي نفسه) — لا نسخةٌ ثانية
  /// تُفتح فوق هذه الصفحة.
  void _openStocktake(BuildContext context, WidgetRef ref) {
    ref.read(openTabsProvider.notifier).openWith(AppRoutes.stocktake);
    context.go(AppRoutes.stocktake);
  }

  Future<void> _open(BuildContext context, WidgetRef ref, Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (!context.mounted) return;
    ref.invalidate(openingBalancesListProvider);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Purchase purchase,
  ) async {
    if (!ref.read(effectiveOnlineProvider)) {
      AppSnackbar.error(context, AppStrings.deleteNeedsOnline);
      return;
    }
    // تأكيدٌ يقول ما سيحدث: فاتورةُ أوّل المدة مقيَّدةٌ مقابل رأس المال،
    // فحذفُها يُحرّك قيمةَ المخزون ورأسَ المال معاً.
    final ok = await showConfirmationDialog(
      context,
      title:
          '${AppStrings.delete} ${AppStrings.invoiceLabel} #${purchase.invoiceNumber}',
      message: AppStrings.deleteOpeningBalanceBody,
      confirmLabel: AppStrings.delete,
      icon: Icons.delete_outline,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final result = await ref
        .read(purchaseRepositoryProvider)
        .delete(purchase.id);
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(openingBalancesListProvider);
      // الداشبورد تقرأ قيمةَ المخزون ورأسَ المال — كانت تبقى على رقمٍ حُذف
      // مصدرُه حتى أوّل تحديثٍ يدويّ (قائمةُ المشتريات تُبطلها أصلاً).
      ref.invalidate(dashboardProvider);
      ref.invalidate(stockListProvider);
      refreshLedgerViews(ref);
      AppSnackbar.success(context, AppStrings.deletedSuccess);
    }, (failure) => showFailureSnackbar(context, failure));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(openingBalancesListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('فواتير أول المدة'),
        actions: [
          AppRefreshButton(
            onRefresh: () => ref.refresh(openingBalancesListProvider.future),
          ),
          // الجرد السريع: صنف ← انتهاء (شهر/سنة) ← كمية — الطريق الأسرع
          // لإدخال مخزون الرفّ. الفاتورة الكاملة أدناه للتسعير التفصيلي.
          SizedBox(
            height: 36,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.fact_check_outlined, size: 18),
              label: const Text('الجرد'),
              onPressed: () => _openStocktake(context, ref),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: SizedBox(
              height: 36,
              child: FilledButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('فاتورة أول المدة'),
                onPressed: () => _open(
                  context,
                  ref,
                  const PurchaseCreatePage(isOpeningBalance: true),
                ),
              ),
            ),
          ),
        ],
      ),
      body: async.when(
        loading: () => const LoadingState(message: AppStrings.loading),
        error: (e, _) => ErrorState.fromError(
          e,
          onRetry: () => ref.invalidate(openingBalancesListProvider),
        ),
        data: (purchases) {
          // ترتيبٌ ثابت: الأحدث تاريخاً، والرقم فاصلٌ ثانٍ عند تساوي
          // التواريخ. الصفحةُ عديمةُ الحالة (ConsumerWidget) فلا مفتاحَ فرزٍ
          // هنا — عددُ فواتير أول المدة قليلٌ أصلاً، والترتيب المحاسبي يكفي.
          final items = [...purchases]..sort((a, b) {
              final byDate = b.purchaseDate.compareTo(a.purchaseDate);
              return byDate != 0
                  ? byDate
                  : b.invoiceNumber.compareTo(a.invoiceNumber);
            });
          if (items.isEmpty) {
            return const EmptyState(
              message: 'لا توجد فواتير أول مدة بعد',
              icon: Icons.account_balance_outlined,
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(openingBalancesListProvider.future),
            child: InvoiceCardsGrid(
              children: [for (final p in items) _card(context, ref, p)],
            ),
          );
        },
      ),
    );
  }

  Widget _card(BuildContext context, WidgetRef ref, Purchase purchase) {
    return InvoiceCard(
      icon: Icons.account_balance_outlined,
      invoiceNumber: purchase.invoiceNumber,
      dateLabel: AppDate.ymdHm(purchase.purchaseDate),
      itemsCount: purchase.items.length,
      itemsPreview: _preview(purchase.items.map((e) => e.medicineName)),
      amount: purchase.totalAmount,
      currencyCode: '',
      onTap: () => _open(context, ref, PurchaseDetailPage(purchase: purchase)),
      // زرٌّ لا يملك المستخدم صلاحيتَه لا يُعرَض أصلاً — انظر التعليق في
      // `SalesListPage._card`.
      onEdit: ref.hasPermission(PermissionCodes.purchasesUpdate)
          ? () {
              if (!ref.read(effectiveOnlineProvider)) {
                AppSnackbar.error(context, AppStrings.editNeedsOnline);
                return;
              }
              _open(
                context,
                ref,
                PurchaseCreatePage(
                    purchaseToEdit: purchase, isOpeningBalance: true),
              );
            }
          : null,
      onDelete: ref.hasPermission(PermissionCodes.purchasesDelete)
          ? () => _delete(context, ref, purchase)
          : null,
    );
  }

  static String _preview(Iterable<String> names) {
    final list = names.where((n) => n.isNotEmpty).toList();
    if (list.isEmpty) return '';
    final shown = list.take(2).join('، ');
    final extra = list.length - 2;
    return extra > 0 ? '$shown +$extra' : shown;
  }
}
