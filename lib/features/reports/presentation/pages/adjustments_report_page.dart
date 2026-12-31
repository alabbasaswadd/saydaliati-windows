import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/permissions/permission_codes.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/reports/domain/report_period.dart';
import 'package:saydaliati/features/reports/presentation/widgets/edit_adjustment_dialog.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card_list.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_scaffold.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_view_mode.dart';
import 'package:saydaliati/features/reports/stock_adjustments_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/cards/stat_chips_bar.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:trina_grid/trina_grid.dart';

/// تقرير فواتير التسوية (إدخال/إخراج جرد) — كان في الموبايل (فلتر «تسوية»
/// في تقرير الفواتير) ولا نظير له في الديسكتوب، فحركات الجرد التي تُنشئها
/// شاشة الجرد كانت تُقرأ من الهاتف فقط.
///
/// بطاقاتٌ مقسَّمة بالأيام افتراضاً وجدولٌ لمن يريد الفرز، على سنّة بقيّة
/// التقارير: كلّ تسويةٍ سطرٌ يقول دواءَها واتجاهَها (إدخال أخضر / إخراج
/// برتقالي) وكميّتَها وقيمتَها بالعملة الأساس.
class AdjustmentsReportPage extends ConsumerStatefulWidget {
  const AdjustmentsReportPage({required this.initialPeriod, super.key});

  final ReportPeriod initialPeriod;

  @override
  ConsumerState<AdjustmentsReportPage> createState() =>
      _AdjustmentsReportPageState();
}

class _AdjustmentsReportPageState extends ConsumerState<AdjustmentsReportPage> {
  late ReportPeriod _period = widget.initialPeriod;

  TrinaGridStateManager? _gridManager;

  // Column field keys.
  static const _fDate = 'date';
  static const _fName = 'name';
  static const _fKind = 'kind';
  static const _fQty = 'qty';
  static const _fValue = 'value';
  static const _fExpiry = 'expiry';
  static const _fNote = 'note';
  static const _fActions = 'actions';

  static const _kindIn = 'إدخال';
  static const _kindOut = 'إخراج';

  ({String startIso, String endIso}) get _key =>
      (startIso: _period.startUtcIso, endIso: _period.endUtcIso);

  bool _editable(StockAdjustmentRow a) =>
      a.canEdit && ref.hasPermission(PermissionCodes.inventoryAdjust);

  Future<void> _edit(StockAdjustmentRow a) async {
    final saved = await showEditAdjustmentDialog(context, a);
    if (!saved || !mounted) return;
    refreshAfterStockAdjustment(ref);
    AppSnackbar.success(context, 'عُدّلت التسوية والمخزون والسند');
  }

  Future<void> _delete(StockAdjustmentRow a) async {
    final qty = Formatters.qty(a.quantity);
    final ok = await showConfirmationDialog(
      context,
      title: 'حذف فاتورة تسوية',
      message: '${a.medicineName}\n'
          '${a.isIncrease ? 'ستُخصم من المخزون الكمية المُدخَلة ($qty)' : 'ستعود إلى المخزون الكمية المُخرَجة ($qty)'}'
          '، ويُحذف السند المحاسبي معها.',
      confirmLabel: AppStrings.delete,
      icon: Icons.delete_outline,
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(stockAdjustmentActionsProvider).delete(a.id);
      if (!mounted) return;
      refreshAfterStockAdjustment(ref);
      AppSnackbar.success(context, 'حُذفت التسوية وسندها وعاد المخزون كما كان');
    } catch (e) {
      if (mounted) showFailureSnackbar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(stockAdjustmentsProvider(_key));

    return ReportScaffold(
      title: AppStrings.adjustmentsReport,
      period: _period,
      showViewSwitch: true,
      onPeriodChanged: (p) => setState(() => _period = p),
      actions: [
        if (effectiveReportView(context, ref.watch(reportViewProvider)) ==
            ReportViewMode.table)
          AppGridColumnsButton(managerGetter: () => _gridManager),
      ],
      onRefresh: () => ref.refresh(stockAdjustmentsProvider(_key).future),
      body: async.when(
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState.fromError(
          e,
          onRetry: () => ref.invalidate(stockAdjustmentsProvider(_key)),
        ),
        data: (rows) => _content(context, rows),
      ),
    );
  }

  Widget _content(BuildContext context, List<StockAdjustmentRow> rows) {
    if (rows.isEmpty) {
      return const EmptyState(
        icon: Icons.rule_outlined,
        message: AppStrings.noDataForPeriod,
      );
    }
    final semantic = context.semantic;
    final sym = ref.watch(baseCurrencyProvider)?.symbol ?? '';

    // مرورٌ واحد لكلّ الإجماليات: قيمةُ ما أُدخل، وقيمةُ ما أُخرج، والصافي.
    var inValue = 0.0, outValue = 0.0;
    var inCount = 0, outCount = 0;
    for (final a in rows) {
      if (a.isIncrease) {
        inValue += a.value;
        inCount++;
      } else {
        outValue += a.value;
        outCount++;
      }
    }
    final net = inValue - outValue;

    final stats = StatChipsBar(chips: [
      StatChip(
        label: 'التسويات',
        value: Formatters.integer(rows.length),
        icon: Icons.rule_outlined,
      ),
      StatChip(
        label: '$_kindIn ($inCount)',
        value: Formatters.money(inValue, sym),
        icon: Icons.south_west,
        color: semantic.success,
      ),
      StatChip(
        label: '$_kindOut ($outCount)',
        value: Formatters.money(outValue, sym),
        icon: Icons.north_east,
        color: semantic.warning,
      ),
      StatChip(
        label: 'الصافي',
        value: Formatters.money(net, sym),
        icon: Icons.swap_vert,
        color: net >= 0 ? semantic.success : semantic.warning,
      ),
    ]);

    if (effectiveReportView(context, ref.watch(reportViewProvider)) ==
        ReportViewMode.cards) {
      return _cards(context, rows, stats: stats, sym: sym);
    }
    return _grid(context, rows, stats: stats);
  }

  // ───────────────────────────── بطاقات ─────────────────────────────

  Widget _cards(
    BuildContext context,
    List<StockAdjustmentRow> rows, {
    required Widget stats,
    required String sym,
  }) {
    final groups = groupByDay<StockAdjustmentRow>(
      rows,
      dateOf: (a) => a.date,
      summaryOf: (day) {
        final net = day.fold<double>(
            0, (s, a) => s + (a.isIncrease ? a.value : -a.value));
        final count = arabicCount(day.length, 'تسوية واحدة', 'تسويتان', 'تسويات');
        return '${Formatters.money(net, sym)} · $count';
      },
    );

    return ReportCardList<StockAdjustmentRow>(
      groups: groups,
      header: stats,
      cardBuilder: (context, a) => _card(context, a, sym),
    );
  }

  Widget _card(BuildContext context, StockAdjustmentRow a, String sym) {
    final semantic = context.semantic;
    final theme = Theme.of(context);
    final tone = a.isIncrease ? semantic.success : semantic.warning;

    final subtitleParts = [
      _ymd(a.date),
      if (a.expiryDate != null)
        '${AppStrings.expiryColumn}: ${Formatters.expiry(a.expiryDate!)}',
      if ((a.note ?? '').isNotEmpty) a.note!,
    ];

    return ReportCard(
      icon: a.isIncrease ? Icons.south_west : Icons.north_east,
      title: a.medicineName,
      subtitle: subtitleParts.join(' · '),
      accent: tone,
      badge: ReportCardBadge(a.isIncrease ? _kindIn : _kindOut, color: tone),
      metrics: [
        ReportMetric(AppStrings.qtyLabel, Formatters.qty(a.quantity)),
        ReportMetric(
          'القيمة',
          Formatters.money(a.value, sym),
          color: theme.colorScheme.primary,
          strong: true,
        ),
      ],
      actions: [
        if (_editable(a)) ...[
          ReportCardAction(
            icon: Icons.edit_outlined,
            tooltip: AppStrings.edit,
            onPressed: () => _edit(a),
          ),
          ReportCardAction(
            icon: Icons.delete_outline,
            tooltip: AppStrings.delete,
            onPressed: () => _delete(a),
          ),
        ],
      ],
    );
  }

  // ───────────────────────────── جدول ─────────────────────────────

  Widget _grid(
    BuildContext context,
    List<StockAdjustmentRow> rows, {
    required Widget stats,
  }) {
    final semantic = context.semantic;
    final byId = {for (final a in rows) a.id: a};
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          stats,
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: AppGrid(
              // القائمةُ نفسُها في المفتاح: تعديلُ كميةٍ لا يغيّر عددَ الأسطر.
              key: ValueKey(Object.hash(
                  _period.startUtcIso, _period.endUtcIso, rows.hashCode)),
              columns: _columns(semantic, byId),
              rows: [for (final a in rows) _row(a)],
              onLoaded: (m) => _gridManager = m,
              // سطرُ الإخراج مُلوَّن خفيفاً كي يُمسَح الجدولُ بالعين:
              // ما خرج من المخزون أولى بالانتباه ممّا دخل.
              rowColorCallback: (ctx) {
                final out = ctx.row.cells[_fKind]?.value == _kindOut;
                return out
                    ? semantic.warning.withValues(alpha: 0.05)
                    : Colors.transparent;
              },
            ),
          ),
        ],
      ),
    );
  }

  List<TrinaColumn> _columns(
    AppSemanticColors semantic,
    Map<String, StockAdjustmentRow> byId,
  ) =>
      [
        appGridTextColumn(AppStrings.dateColumn, _fDate, width: 130),
        appGridTextColumn(AppStrings.medicineName, _fName, width: 240),
        appGridTextColumn('النوع', _fKind, width: 100,
            renderer: (ctx) {
          final isIn = ctx.cell.value == _kindIn;
          return Text(
            '${ctx.cell.value}',
            style: TextStyle(
              color: isIn ? semantic.success : semantic.warning,
              fontWeight: FontWeight.w600,
            ),
          );
        }),
        appGridNumberColumn(AppStrings.qtyLabel, _fQty, width: 100),
        appGridNumberColumn('القيمة', _fValue, width: 140),
        appGridTextColumn(AppStrings.expiryColumn, _fExpiry, width: 120),
        appGridTextColumn('ملاحظة', _fNote, width: 220),
        TrinaColumn(
          title: '',
          field: _fActions,
          type: TrinaColumnType.text(),
          width: 100,
          enableEditingMode: false,
          enableContextMenu: false,
          enableFilterMenuItem: false,
          enableSorting: false,
          renderer: (ctx) {
            final a = byId[ctx.cell.value];
            if (a == null || !_editable(a)) return const SizedBox.shrink();
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  visualDensity: VisualDensity.compact,
                  tooltip: AppStrings.edit,
                  onPressed: () => _edit(a),
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline,
                      size: 16, color: Theme.of(context).colorScheme.error),
                  visualDensity: VisualDensity.compact,
                  tooltip: AppStrings.delete,
                  onPressed: () => _delete(a),
                ),
              ],
            );
          },
        ),
      ];

  TrinaRow<dynamic> _row(StockAdjustmentRow a) => TrinaRow(
        cells: {
          _fDate: TrinaCell(value: _ymd(a.date)),
          _fName: TrinaCell(value: a.medicineName),
          _fKind: TrinaCell(value: a.isIncrease ? _kindIn : _kindOut),
          _fQty: TrinaCell(value: a.quantity),
          _fValue: TrinaCell(value: a.value),
          _fExpiry: TrinaCell(
              value:
                  a.expiryDate == null ? '' : Formatters.expiry(a.expiryDate!)),
          _fNote: TrinaCell(value: a.note ?? ''),
          _fActions: TrinaCell(value: a.id),
        },
      );

  static String _ymd(DateTime d) {
    final l = d.toLocal();
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
  }
}
