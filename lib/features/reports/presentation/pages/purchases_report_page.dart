import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/purchases/presentation/pages/purchase_return_page.dart';
import 'package:saydaliati/features/reports/domain/entities/purchases_grid.dart';
import 'package:saydaliati/features/reports/domain/report_period.dart';
import 'package:saydaliati/features/reports/presentation/utils/invoice_grid_pdf.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card_list.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_line_table.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_scaffold.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_view_mode.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/features/settings/report_pharmacy_name.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/cards/stat_chips_bar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/grids/grid_group_memory.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:trina_grid/trina_grid.dart';

/// تقرير المشتريات — **بطاقاتٌ مقسَّمةٌ بالأيام** افتراضاً، وجدولٌ شجريّ لمن
/// يريد الأعمدة والفرز (مبدّل العرض في شريط الشاشة).
///
/// كلّ فاتورةٍ بطاقة: المورّدُ وطريقةُ الدفع في ترويستها، والإجماليُّ والحسمُ
/// والبونصُ في شبكة أرقامها، وأسطرُها — بدفعاتها وتواريخ صلاحيتها — في
/// تفصيلٍ يُفتح بالطلب. وهي بنيةُ تقرير المبيعات نفسُها: شاشتان توأم بروحٍ
/// واحدة.
class PurchasesReportPage extends ConsumerStatefulWidget {
  const PurchasesReportPage({required this.initialPeriod, super.key});

  final ReportPeriod initialPeriod;

  @override
  ConsumerState<PurchasesReportPage> createState() =>
      _PurchasesReportPageState();
}

class _PurchasesReportPageState extends ConsumerState<PurchasesReportPage> {
  late ReportPeriod _period = widget.initialPeriod;

  /// مدير الشبكة — لفتح نافذة إظهار/إخفاء الأعمدة من زر «الأعمدة».
  TrinaGridStateManager? _gridManager;

  /// بصمة الصفوف المعروضة — بها يُعرَف وصولُ بياناتٍ جديدة فعلاً.
  Object? _rowsFingerprint;

  /// ذاكرة الشجرة — تُبقي الفواتير المفتوحة بعد التحديث.
  late final _groups = GridGroupMemory(
    keyField: _fInvoice,
    isMounted: () => mounted,
  );

  @override
  void dispose() {
    _groups.dispose();
    super.dispose();
  }

  // Column field keys.
  static const _fInvoice = 'invoice';
  static const _fDate = 'date';
  static const _fParty = 'party';
  static const _fPayment = 'payment';
  static const _fCurrency = 'currency';
  static const _fUnitPrice = 'unitPrice';
  static const _fQty = 'qty';
  static const _fBonus = 'bonus';
  static const _fDiscount = 'discount';
  static const _fBatch = 'batch';
  static const _fExpiry = 'expiry';
  static const _fTotal = 'total';
  static const _fActions = 'actions';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(
      purchasesGridProvider(_period.startUtcIso, _period.endUtcIso),
    );

    return ReportScaffold(
      title: AppStrings.purchasesReport,
      period: _period,
      showViewSwitch: true,
      onPeriodChanged: (p) => setState(() => _period = p),
      onRefresh: () => ref.refresh(
        purchasesGridProvider(_period.startUtcIso, _period.endUtcIso).future,
      ),
      body: async.when(
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState.fromError(
          e,
          onRetry: () => ref.invalidate(
            purchasesGridProvider(_period.startUtcIso, _period.endUtcIso),
          ),
        ),
        data: (rows) => _content(context, rows),
      ),
    );
  }

  /// يدفع الصفوف الجديدة إلى الشبكة القائمة بلا إعادة بنائها.
  void _syncRows(List<PurchasesGridInvoice> invoices) {
    final fingerprint = Object.hashAll([
      invoices.length,
      for (final inv in invoices) inv.purchaseId,
      for (final inv in invoices) inv.totalAmount,
    ]);
    if (fingerprint == _rowsFingerprint) return;

    final isFirst = _rowsFingerprint == null;
    _rowsFingerprint = fingerprint;
    if (isFirst) return; // البناء الأوّل تتولّاه `rows:` نفسها.

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // الإعلان من شأن `AppRefreshButton`؛ هنا تُحدَّث الصفوف وحدها.
      _groups.replaceRows([for (final inv in invoices) _invoiceRow(inv)]);
    });
  }

  Widget _content(BuildContext context, List<PurchasesGridInvoice> invoices) {
    // مزامنةُ صفوف الشبكة لا تُعنى بها البطاقات — ولا شبكةَ مركَّبة لتتلقّاها.
    final cards = effectiveReportView(context, ref.watch(reportViewProvider)) == ReportViewMode.cards;
    if (!cards) _syncRows(invoices);
    if (invoices.isEmpty) {
      return const EmptyState(
        icon: Icons.local_shipping_outlined,
        message: AppStrings.noDataForPeriod,
      );
    }
    final sym = invoices.first.currencySymbol.isNotEmpty
        ? invoices.first.currencySymbol
        : invoices.first.currencyCode;
    var totalAmount2 = 0.0, totalDiscount = 0.0;
    for (final inv in invoices) {
      totalAmount2 += inv.totalAmount;
      totalDiscount += inv.discountAmount;
    }

    final stats = StatChipsBar(
      chips: [
        StatChip(
          label: AppStrings.totalCost,
          value: Formatters.money(totalAmount2, sym),
          icon: Icons.shopping_cart_outlined,
        ),
        StatChip(
          label: AppStrings.invoicesCount,
          value: Formatters.integer(invoices.length),
          icon: Icons.receipt_long_outlined,
        ),
        if (totalDiscount > 0)
          StatChip(
            label: AppStrings.discountShort,
            value: Formatters.money(totalDiscount, sym),
            icon: Icons.percent_outlined,
            color: Theme.of(context).colorScheme.secondary,
          ),
      ],
    );

    if (cards) return _cards(context, invoices, stats: stats, sym: sym);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: stats),
              const SizedBox(width: AppSpacing.sm),
              AppGridColumnsButton(managerGetter: () => _gridManager),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: AppGrid(
              // بلا مفتاح مشتقّ من البيانات: تغييره يُعيد بناء الشبكة كلّها
              // فيومض الجدول ويضيع موضع التمرير وعرض الأعمدة وتُطوى الشجرة.
              // الصفوف تُستبدَل في مكانها (`_syncRows`) والشبكة باقية.
              tree: true,
              columns: _columns(context),
              rows: [for (final inv in invoices) _invoiceRow(inv)],
              onLoaded: (m) {
                _gridManager = m;
                _groups.attach(m);
              },
            ),
          ),
        ],
      ),
    );
  }

  List<TrinaColumn> _columns(BuildContext context) {
    return [
      appGridTextColumn(AppStrings.invoiceLabel, _fInvoice, width: 170),
      // **الإجراءات بعد الفاتورة لا قبلها.** مفتاحُ فتح الشجرة يسكن أوّلَ
      // عمودٍ ويقتطع من عرضه؛ وكان أوّلُ عمودٍ هو الإجراءات، فيتقاسم
      // الزرّان ما تبقّى ويفيضان عنه بشريطٍ أحمرَ في كلّ سطر. ومكانُ
      // المفتاح الطبيعيّ عمودُ الفاتورة: هي ما يُفتَح على أسطره.
      // ومرتجعُ فاتورة الأب فقط، لا أسطرِ الدواء.
      TrinaColumn(
        title: AppStrings.actionsColumn,
        field: _fActions,
        type: TrinaColumnType.text(),
        // **قياسٌ لا تخمين.** يتقاسم العمودُ عرضَه مع مفتاح فتح الشجرة
        // (ثلاثةٌ وثمانون بكسلاً من حساب trina)، فمئةٌ تترك للزرّين أربعةً
        // وعشرين وهما ستّون. مئةٌ وخمسون تُبقي فسحةً عشرة.
        width: 150,
        enableEditingMode: false,
        enableSorting: false,
        enableColumnDrag: false,
        enableContextMenu: false,
        textAlign: TrinaColumnTextAlign.center,
        renderer: (ctx) => _actionsCell(context, ctx),
      ),
      // فاتورة/الدواء، ثم الإفرادي وعدد القطع والإجمالي متتالية بعده مباشرة.
      appGridNumberColumn(AppStrings.unitPriceColumn, _fUnitPrice, width: 100),
      appGridNumberColumn(AppStrings.piecesCountColumn, _fQty, width: 95),
      // البونص عمود مستقلّ: كميةٌ دخلت المخزون بلا ثمن، وثمنها عند البيع
      // ربحٌ صافٍ. إخفاؤه يجعل القارئ يرى كميةً بلا مصدر ظاهر.
      appGridNumberColumn(
        'بونص',
        _fBonus,
        width: 85,
        renderer: (ctx) {
          final v = ctx.cell.value;
          final n = v is num ? v.toDouble() : 0.0;
          if (n == 0) return const SizedBox.shrink();
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              Formatters.number(n),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.semantic.success,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        },
      ),
      appGridNumberColumn(
        AppStrings.total,
        _fTotal,
        width: 120,
        renderer: (ctx) => _totalCell(context, ctx),
      ),
      appGridTextColumn(
        AppStrings.dateColumn,
        _fDate,
        width: 105,
        textAlign: TrinaColumnTextAlign.center,
      ),
      appGridTextColumn('المورّد / البيان', _fParty, width: 180),
      // مخفيان افتراضياً — يُظهَران من زر «الأعمدة» أو قائمة رأس العمود.
      appGridTextColumn(
        AppStrings.paymentMethod,
        _fPayment,
        width: 110,
        hide: true,
      ),
      // العملة ظاهرة: مبالغ الفاتورة بعملتها هي، وفاتورتان بعملتين في
      // الجدول نفسه تُقرآن خطأً بلا وسم — والعمود كان مخفيّاً افتراضياً.
      appGridTextColumn(
        AppStrings.filterByCurrency,
        _fCurrency,
        width: 90,
        textAlign: TrinaColumnTextAlign.center,
      ),
      appGridNumberColumn(AppStrings.discountShort, _fDiscount, width: 90),
      appGridTextColumn(AppStrings.batchLabel, _fBatch, width: 100, hide: true),
      appGridTextColumn(
        AppStrings.expiryColumn,
        _fExpiry,
        width: 105,
        textAlign: TrinaColumnTextAlign.center,
      ),
    ];
  }

  Widget _totalCell(BuildContext context, TrinaColumnRendererContext ctx) {
    final v = ctx.cell.value;
    final n = v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');
    if (n == null || n == 0) return const SizedBox.shrink();
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(
        Formatters.number(n),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  TrinaRow<dynamic> _invoiceRow(PurchasesGridInvoice inv) {
    return TrinaRow(
      cells: {
        // قيمة الخلية هي الفاتورة الكاملة — نفس نمط سجلّ المبيعات الشجري.
        _fActions: TrinaCell(value: inv),
        _fInvoice: TrinaCell(
          value: '${AppStrings.invoiceLabel} #${inv.invoiceNumber}',
        ),
        _fDate: TrinaCell(value: AppDate.ymdHm(inv.purchaseDate)),
        _fParty: TrinaCell(
          value: inv.supplierName.isNotEmpty
              ? inv.supplierName
              : AppStrings.supplier,
        ),
        _fPayment: TrinaCell(value: _payLabel(inv.paymentMethod)),
        _fCurrency: TrinaCell(
          value: inv.currencySymbol.isNotEmpty
              ? inv.currencySymbol
              : inv.currencyCode,
        ),
        _fUnitPrice: TrinaCell(value: ''),
        _fQty: TrinaCell(value: inv.itemsCount),
        _fBonus: TrinaCell(value: inv.bonusQuantity),
        _fDiscount: TrinaCell(value: inv.discountAmount),
        _fBatch: TrinaCell(value: ''),
        _fExpiry: TrinaCell(value: ''),
        _fTotal: TrinaCell(value: inv.totalAmount),
      },
      type: TrinaRowType.group(
        children: FilteredList(
          initialList: [
            for (final it in inv.items)
              _itemRow(
                it,
                // السطر الابن يحمل عملة فاتورته: الأب يغيب عن الشاشة عند
                // التمرير، فيبقى السعر الإفرادي بلا وحدة.
                currency: inv.currencySymbol.isNotEmpty
                    ? inv.currencySymbol
                    : inv.currencyCode,
              ),
          ],
        ),
      ),
    );
  }

  TrinaRow<dynamic> _itemRow(PurchasesGridItem it, {String currency = ''}) {
    return TrinaRow(
      cells: {
        _fActions: TrinaCell(value: null),
        _fInvoice: TrinaCell(value: it.brandName),
        _fDate: TrinaCell(value: ''),
        // البيان: اسم الوحدة (الإفرادي والعدد عمودان مستقلّان).
        _fParty: TrinaCell(value: it.unitName),
        _fPayment: TrinaCell(value: ''),
        _fCurrency: TrinaCell(value: currency),
        _fUnitPrice: TrinaCell(value: it.unitPrice),
        _fQty: TrinaCell(value: it.quantity),
        _fBonus: TrinaCell(value: it.bonusQuantity),
        _fDiscount: TrinaCell(value: it.discount),
        _fBatch: TrinaCell(value: it.batchNumber),
        _fExpiry: TrinaCell(
          value: it.expiryDate != null ? Formatters.expiry(it.expiryDate!) : '',
        ),
        _fTotal: TrinaCell(value: it.subTotal),
      },
    );
  }

  /// أيقونة «مرتجع مشتريات» — تظهر فقط على صف الفاتورة (الأب). التأكيد الفعلي
  /// بشاشة المرتجع المستقلة (كميات لكل سطر ثم «تأكيد المرتجع»)، لا ببوب أب عابر.
  Widget _actionsCell(BuildContext context, TrinaColumnRendererContext ctx) {
    final inv = ctx.cell.value;
    if (inv is! PurchasesGridInvoice || inv.purchaseId.isEmpty) {
      return const SizedBox.shrink();
    }
    // **تنكمش ولا تفيض.** عرضُ العمود ليس ثابتاً: trina يوزّع الأعمدة على
    // عرض النافذة، فما يَسَع زرّين في نافذةٍ عريضة يضيق عنهما في أضيق. فبدل
    // ملاحقة الأرقام، تُعطى الخليّةُ ما عندها وتصغر محتواها عند الحاجة.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // الفاتورة PDF بهوية الصيدلية — كما في تقرير الموبايل.
          _cellAction(
            icon: Icons.picture_as_pdf_outlined,
            tooltip: 'تصدير PDF',
            onPressed: () => _exportPdf(context, inv),
          ),
          _cellAction(
            icon: Icons.assignment_return_outlined,
            tooltip: AppStrings.purchaseReturnAction,
            onPressed: () => _openReturn(context, inv),
          ),
        ],
      ),
    );
  }

  /// **زرٌّ ضيّقٌ بقدر أيقونته.** `IconButton` القياسيّ يحجز ثمانيةً وأربعين
  /// بكسلاً مربّعة، وزرّان منه في عمودٍ يتقاسم عرضَه مع مفتاح شجرة الفاتورة
  /// يفيضان عنه — وهو الشريطُ الأحمر المشطَّب على حافّة العمود في كلّ سطر.
  static Widget _cellAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) => IconButton(
    icon: Icon(icon, size: 18),
    tooltip: tooltip,
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    constraints: const BoxConstraints.tightFor(width: 28, height: 28),
  );

  // ───────────────────────────── بطاقات ─────────────────────────────

  Widget _cards(
    BuildContext context,
    List<PurchasesGridInvoice> invoices, {
    required Widget stats,
    required String sym,
  }) {
    return ReportCardList<PurchasesGridInvoice>(
      header: stats,
      groups: groupByDay<PurchasesGridInvoice>(
        invoices,
        dateOf: (inv) => inv.purchaseDate,
        summaryOf: (day) {
          final total = day.fold<double>(0, (s, i) => s + i.totalAmount);
          final count = arabicCount(
            day.length,
            'فاتورة واحدة',
            'فاتورتان',
            'فواتير',
          );
          return '${Formatters.money(total, sym)} · $count';
        },
      ),
      cardBuilder: (context, inv) => _invoiceCard(context, inv),
    );
  }

  Widget _invoiceCard(BuildContext context, PurchasesGridInvoice inv) {
    final theme = Theme.of(context);
    final semantic = context.semantic;
    final sym = inv.currencySymbol.isNotEmpty
        ? inv.currencySymbol
        : inv.currencyCode;
    final supplier = inv.supplierName.isNotEmpty
        ? inv.supplierName
        : 'مورّد غير محدّد';
    final items = arabicCount(
      inv.items.isNotEmpty ? inv.items.length : inv.itemsCount,
      'صنف واحد',
      'صنفان',
      'أصناف',
    );

    return ReportCard(
      key: ValueKey(
        inv.purchaseId.isEmpty ? '${inv.invoiceNumber}' : inv.purchaseId,
      ),
      icon: Icons.local_shipping_outlined,
      title: '${AppStrings.invoiceLabel} #${inv.invoiceNumber}',
      subtitle: '$supplier · ${_payLabel(inv.paymentMethod)} · $items',
      trailing: AppDate.ymdHm(inv.purchaseDate),
      // البونص كميةٌ دخلت بلا ثمن — تُعلَن على الترويسة لا تُدفن في الأسطر.
      badge: inv.bonusQuantity > 0
          ? ReportCardBadge(
              'بونص ${Formatters.number(inv.bonusQuantity)}',
              color: semantic.success,
            )
          : null,
      metrics: [
        ReportMetric(
          AppStrings.total,
          Formatters.money(inv.totalAmount, sym),
          color: theme.colorScheme.primary,
          strong: true,
        ),
        if (inv.discountAmount != 0)
          ReportMetric(
            AppStrings.discountShort,
            Formatters.money(inv.discountAmount, sym),
          ),
        if (inv.warehouseName.isNotEmpty)
          ReportMetric('المستودع', inv.warehouseName),
        ReportMetric(AppStrings.filterByCurrency, sym),
      ],
      expandLabel: 'عرض الأصناف',
      expandedBuilder: (context) => ReportLineTable(
        headers: const [
          AppStrings.unitPriceColumn,
          AppStrings.piecesCountColumn,
          AppStrings.total,
        ],
        lines: [
          for (final it in inv.items)
            ReportLine(
              title: it.brandName,
              subtitle: _lineSubtitle(it),
              values: [
                Formatters.number(it.unitPrice),
                Formatters.number(it.quantity),
                Formatters.number(it.subTotal),
              ],
            ),
        ],
      ),
      actions: inv.purchaseId.isEmpty
          ? const []
          : [
              ReportCardAction(
                icon: Icons.picture_as_pdf_outlined,
                tooltip: 'تصدير PDF',
                onPressed: () => _exportPdf(context, inv),
              ),
              ReportCardAction(
                icon: Icons.assignment_return_outlined,
                tooltip: AppStrings.purchaseReturnAction,
                onPressed: () => _openReturn(context, inv),
              ),
            ],
    );
  }

  /// الوحدةُ والدفعةُ والصلاحية في سطرٍ واحد تحت اسم الدواء — ثلاثةُ أعمدةٍ
  /// في الجدول، وهي هنا سطرُ تعريفٍ واحد لا يزاحم الأرقام.
  static String? _lineSubtitle(PurchasesGridItem it) {
    final parts = [
      if (it.unitName.isNotEmpty) it.unitName,
      if (it.bonusQuantity > 0) 'بونص ${Formatters.number(it.bonusQuantity)}',
      if (it.batchNumber.isNotEmpty) 'دفعة ${it.batchNumber}',
      if (it.expiryDate != null) 'صلاحية ${_ymd(it.expiryDate!)}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Future<void> _exportPdf(
    BuildContext context,
    PurchasesGridInvoice inv,
  ) async {
    try {
      await sharePurchaseInvoicePdf(
        inv,
        pharmacyName: await ref.read(reportPharmacyNameProvider)(),
      );
    } catch (e) {
      if (context.mounted) showFailureSnackbar(context, e);
    }
  }

  Future<void> _openReturn(
    BuildContext context,
    PurchasesGridInvoice inv,
  ) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PurchaseReturnPage(
          purchaseId: inv.purchaseId,
          invoiceNumber: inv.invoiceNumber,
        ),
      ),
    );
    if (changed == true && mounted) {
      ref.invalidate(
        purchasesGridProvider(_period.startUtcIso, _period.endUtcIso),
      );
    }
  }

  static String _ymd(DateTime d) {
    final l = d.toLocal();
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
  }

  static String _payLabel(int method) =>
      method >= 1 && method <= 6 ? PaymentMethod.fromWire(method).label : '—';
}
