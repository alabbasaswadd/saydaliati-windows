import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/permissions/permission_codes.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/currencies/domain/currency_conversion.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/features/reports/domain/entities/inventory_report.dart';
import 'package:saydaliati/features/reports/presentation/utils/report_excel.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card_list.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_line_table.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_scaffold.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_view_mode.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/features/sales/presentation/providers/sales_provider.dart';
import 'package:saydaliati/features/stocks/presentation/widgets/adjust_stock_dialog.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/cards/stat_chips_bar.dart';
import 'package:saydaliati/shared/widgets/filters/filter_bar.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/permission_gate.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:trina_grid/trina_grid.dart';

/// تقرير المخزون — **بطاقاتٌ مقسومةٌ بالحالة** افتراضاً، وجدولٌ شجريّ لمن
/// يريد الأعمدة (مبدّل العرض في شريط الشاشة).
///
/// والتقسيمُ هنا ليس بالأيام (لا تاريخَ لصنفٍ في المخزون) بل بما يُطلب منه
/// فعلاً: **«مخزون منخفض» أوّلاً** ثمّ «متوفّر» — فالشاشةُ تفتح على ما يحتاج
/// قراراً لا على أوّل اسمٍ أبجدياً. وتفصيلُ البطاقة دفعاتُ الصنف بتواريخ
/// صلاحيتها.
class InventoryReportPage extends ConsumerStatefulWidget {
  const InventoryReportPage({super.key});

  @override
  ConsumerState<InventoryReportPage> createState() =>
      _InventoryReportPageState();
}

class _InventoryReportPageState extends ConsumerState<InventoryReportPage> {
  // نفس نافذة «قريب الانتهاء» الافتراضية المعتمدة بتقرير الصلاحية المخصّص
  // (60 يوماً) — اتساق الألوان بين التقريرين.
  static const _soonWindowDays = 60;

  String? _currencyId; // null => base currency

  TrinaGridStateManager? _gridManager;

  static const _fName = 'name';
  static const _fQty = 'qty';
  static const _fSale = 'sale';
  static const _fCost = 'cost';
  static const _fValue = 'value';
  static const _fLow = 'low';
  static const _fWarehouse = 'warehouse';
  static const _fExpiry = 'expiry';
  static const _fDaysLeft = 'daysLeft';
  static const _fAdjust = 'adjust';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(inventoryReportProvider);
    final base = ref.watch(baseCurrencyProvider);
    final currencies =
        ref.watch(currenciesProvider).value ?? const <Currency>[];
    final target =
        currencies.where((c) => c.id == (_currencyId ?? base?.id)).firstOrNull ??
            base;
    final code = target?.code ?? '';

    return ReportScaffold(
      title: AppStrings.inventoryReport,
      showViewSwitch: true,
      actions: [
        ExcelExportButton(
          onExport: () =>
              exportInventoryExcel(ref.read(inventoryReportProvider).value),
        ),
        AppGridColumnsButton(managerGetter: () => _gridManager),
      ],
      onRefresh: () => ref.refresh(inventoryReportProvider.future),
      body: async.when(
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState.fromError(
          e,
          onRetry: () => ref.invalidate(inventoryReportProvider),
        ),
        data: (r) {
          double conv(double v) => convertFromBase(v, base, target);
          final lowColor = Colors.orange.shade800;
          final soonColor = Colors.orange.shade800;
          final expiredColor = Colors.red.shade700;

          if (r.items.isEmpty) {
            return const EmptyState(
              icon: Icons.inventory_2_outlined,
              message: AppStrings.noData,
            );
          }

          final filters = FilterBar(
            children: [
              if (currencies.isNotEmpty)
                AppMenuChip<String>(
                  icon: Icons.payments_outlined,
                  tooltip: AppStrings.selectCurrency,
                  label: code,
                  items: [
                    for (final c in currencies)
                      PopupMenuItem(value: c.id, child: Text(c.code)),
                  ],
                  onSelected: (v) => setState(() => _currencyId = v),
                ),
            ],
          );

          final stats = StatChipsBar(chips: [
            StatChip(
              label: AppStrings.stockValue,
              value: Formatters.money(conv(r.totalStockValue), code),
              icon: Icons.inventory_2_outlined,
            ),
            StatChip(
              label: AppStrings.medicinesInStock,
              value: Formatters.integer(r.medicinesInStock),
              icon: Icons.medication_outlined,
            ),
            StatChip(
              label: AppStrings.lowStockCount,
              value: Formatters.integer(r.lowStockCount),
              icon: Icons.warning_amber_outlined,
              color: r.lowStockCount > 0 ? lowColor : null,
            ),
          ]);

          if (effectiveReportView(context, ref.watch(reportViewProvider)) == ReportViewMode.cards) {
            return _cards(
              context,
              r,
              conv: conv,
              code: code,
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  filters,
                  const SizedBox(height: AppSpacing.sm),
                  stats,
                ],
              ),
              lowColor: lowColor,
              soonColor: soonColor,
              expiredColor: expiredColor,
            );
          }

          return Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                filters,
                const SizedBox(height: AppSpacing.sm),
                stats,
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: AppGrid(
                    // عدد الأصناف وحده لا يلتقط تغيّر كمية صنفٍ قائم (تسوية
                    // جرد أو فاتورة أول المدة) — TrinaGrid تُبقي صفوفها
                    // المخبَّأة داخلياً بلا إعادة بناء الكمية الجديدة. راجع
                    // نفس الإصلاح في stocktake_report_page.dart.
                    key: ValueKey(Object.hash(
                      code,
                      r.items.length,
                      Object.hashAllUnordered(r.items.map(
                          (i) => Object.hash(i.medicineId, i.quantity, i.stockValue))),
                    )),
                    tree: true,
                    columns: [
                      appGridTextColumn(AppStrings.medicineName, _fName,
                          width: 240),
                      appGridNumberColumn(AppStrings.qtyLabel, _fQty,
                          width: 100),
                      appGridNumberColumn(AppStrings.priceColumn, _fSale,
                          width: 120, renderer: (ctx) {
                        final v = ctx.cell.value;
                        final n = v is num ? v.toDouble() : 0.0;
                        if (n == 0) return const SizedBox.shrink();
                        return Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(Formatters.number(n),
                              textAlign: TextAlign.center),
                        );
                      }),
                      appGridNumberColumn(AppStrings.costPriceLabel, _fCost,
                          width: 120, hide: true, renderer: (ctx) {
                        final v = ctx.cell.value;
                        final n = v is num ? v.toDouble() : 0.0;
                        if (n == 0) return const SizedBox.shrink();
                        return Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(Formatters.number(n),
                              textAlign: TextAlign.center),
                        );
                      }),
                      appGridTextColumn('المستودع', _fWarehouse,
                          width: 130, hide: true),
                      appGridTextColumn(AppStrings.expiryColumn, _fExpiry,
                          width: 110, textAlign: TrinaColumnTextAlign.center),
                      appGridNumberColumn('الأيام المتبقية', _fDaysLeft,
                          width: 90, renderer: (ctx) {
                        final v = ctx.cell.value;
                        if (v == null || v == '') return const SizedBox.shrink();
                        final n = v is num ? v.toInt() : int.tryParse('$v');
                        if (n == null) return const SizedBox.shrink();
                        final color = n < 0
                            ? expiredColor
                            : (n <= _soonWindowDays ? soonColor : null);
                        return Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '$n',
                            textAlign: TextAlign.center,
                            style: color == null
                                ? null
                                : TextStyle(color: color, fontWeight: FontWeight.w600),
                          ),
                        );
                      }),
                      appGridNumberColumn(AppStrings.stockValue, _fValue,
                          width: 130, renderer: (ctx) {
                        final v = ctx.cell.value;
                        final n = v is num ? v.toDouble() : 0.0;
                        if (ctx.cell.value == '' || n == 0) {
                          return const SizedBox.shrink();
                        }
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
                      }),
                      // الحالة: شريحة «منخفض» برتقالية (صف الدواء فقط).
                      TrinaColumn(
                        title: AppStrings.stockStatus,
                        field: _fLow,
                        type: TrinaColumnType.text(),
                        width: 110,
                        hide: true,
                        enableEditingMode: false,
                        textAlign: TrinaColumnTextAlign.center,
                        renderer: (ctx) {
                          if (ctx.cell.value != 'true') {
                            return const SizedBox.shrink();
                          }
                          return Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm, vertical: 2),
                              decoration: BoxDecoration(
                                color: lowColor.withValues(alpha: 0.12),
                                borderRadius: AppRadius.brSm,
                              ),
                              child: Text(AppStrings.lowStockBadge,
                                  style: TextStyle(
                                      color: lowColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ),
                          );
                        },
                      ),
                      // تسوية جرد — تظهر فقط على صفوف دفعة مُعرَّفة (دواء
                      // بدفعة واحدة، أو سطر دفعة فرعي)؛ صفّ دواء متعدّد
                      // الدفعات صفٌّ مجمَّع لا تسوية له مباشرةً — يُوسَّع إلى
                      // دفعاته أولاً.
                      TrinaColumn(
                        title: 'تسوية',
                        field: _fAdjust,
                        type: TrinaColumnType.text(),
                        width: 60,
                        enableEditingMode: false,
                        enableContextMenu: false,
                        enableFilterMenuItem: false,
                        enableSorting: false,
                        renderer: (ctx) {
                          // بيانات الدفعة بمعطيات الصفّ (`metadata`) لا بعمود
                          // خفيّ: عمودٌ خفيّ كان لا يزال يظهر في نافذة
                          // «إظهار/إخفاء الأعمدة» (تسرد كل الأعمدة بلا استثناء
                          // حتى المخفاة) — عمودٌ بلا عنوان يحمل معرّفات
                          // وتواريخ خامًا لا معنى له للمستخدم.
                          final batch = ctx.row.metadata?['batch'] as _BatchRef?;
                          if (batch == null) return const SizedBox.shrink();
                          // `PermissionGate` بنفسه لا فحص مباشر هنا: هو
                          // `ConsumerWidget` يستدعي `ref.watch` ضمن `build`ه
                          // الخاص، فيبقى صحيحاً أياً كان عمق الاستدعاء —
                          // بخلاف استدعاء `ref.watch` مباشرة داخل مُصيِّر
                          // خليّة لا تملك هذا الضمان.
                          return PermissionGate(
                            permission: PermissionCodes.inventoryAdjust,
                            child: IconButton(
                              icon: const Icon(Icons.fact_check_outlined, size: 16),
                              tooltip: 'تسوية جرد',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _adjust(batch),
                            ),
                          );
                        },
                      ),
                    ],
                    rows: [for (final it in r.items) _itemRow(it, conv)],
                    onLoaded: (m) => _gridManager = m,
                    // صنف منخفض المخزون أو دفعة منتهية/قريبة الانتهاء → تظليل خفيف.
                    rowColorCallback: (ctx) {
                      if (ctx.row.cells[_fLow]?.value == 'true') {
                        return lowColor.withValues(alpha: 0.06);
                      }
                      final days = ctx.row.cells[_fDaysLeft]?.value;
                      final n = days is num ? days.toInt() : int.tryParse('$days');
                      if (n != null) {
                        if (n < 0) return expiredColor.withValues(alpha: 0.06);
                        if (n <= _soonWindowDays) {
                          return soonColor.withValues(alpha: 0.05);
                        }
                      }
                      return Colors.transparent;
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// صف الدواء (الأب): الكمية والقيمة الإجمالية + سعر البيع/التكلفة بالوحدة
  /// الأساسية مباشرة. الأسطر الفرعية (دفعات الصلاحية) تظهر فقط حين يملك
  /// الدواء أكثر من دفعة/تاريخ صلاحية — دواء بدفعة واحدة لا فائدة من توسيعه،
  /// فيبقى صفاً مسطّحاً، لكن **صلاحيته وأيامه المتبقية تُعرَض على نفس الصف**
  /// (لا تُفقَد فقط لأنه بلا أبناء).
  TrinaRow<dynamic> _itemRow(InventoryItem it, double Function(double) conv) {
    // دواء بدفعة واحدة بالضبط: فلا شجرة، لكن تفاصيل تلك الدفعة الوحيدة تُعرَض
    // مباشرة على صف الدواء نفسه بدل أن تختفي.
    final onlyBatch = it.batches.length == 1 ? it.batches.first : null;
    final onlyBatchRef = onlyBatch == null
        ? null
        : _batchRef(it.medicineId, it.brandName, onlyBatch);

    final parentCells = {
      _fName: TrinaCell(value: it.brandName),
      _fQty: TrinaCell(value: it.quantity),
      _fSale: TrinaCell(value: conv(it.baseUnitSalePrice)),
      _fCost: TrinaCell(value: conv(it.baseUnitCost)),
      _fWarehouse: TrinaCell(value: onlyBatch?.warehouseName ?? ''),
      _fExpiry: TrinaCell(
          value: onlyBatch == null
              ? ''
              : (onlyBatch.expiryDate != null
                  ? Formatters.expiry(onlyBatch.expiryDate!)
                  : AppStrings.notSet)),
      _fDaysLeft: TrinaCell(value: onlyBatch?.daysLeft ?? ''),
      _fValue: TrinaCell(value: conv(it.stockValue)),
      _fLow: TrinaCell(value: it.isLowStock.toString()),
    };

    if (it.batches.length <= 1) {
      return TrinaRow(
          cells: parentCells,
          metadata: onlyBatchRef == null ? null : {'batch': onlyBatchRef});
    }

    return TrinaRow(
      cells: parentCells,
      type: TrinaRowType.group(
        children: FilteredList(initialList: [
          for (final b in it.batches) _batchRow(it.medicineId, it.brandName, b, conv),
        ]),
      ),
    );
  }

  /// بيانات دفعة واحدة لازمة لحوار التسوية — مفتاحها الفعليّ عند الخادم
  /// (دواء + مستودع + صلاحية، راجع `AdjustStockCommand`) يبقى داخل الكائن
  /// نفسه، لا عموداً أو خريطة بحث منفصلة.
  _BatchRef _batchRef(String medicineId, String medicineName, InventoryBatch b) =>
      _BatchRef(
        medicineId: medicineId,
        medicineName: medicineName,
        warehouseId: b.warehouseId,
        warehouseName: b.warehouseName,
        expiryDate: b.expiryDate,
        quantity: b.quantity,
      );

  TrinaRow<dynamic> _batchRow(
      String medicineId, String medicineName, InventoryBatch b, double Function(double) conv) {
    return TrinaRow(
      metadata: {'batch': _batchRef(medicineId, medicineName, b)},
      cells: {
        _fName: TrinaCell(value: ''),
        _fQty: TrinaCell(value: b.quantity),
        _fSale: TrinaCell(value: ''),
        _fCost: TrinaCell(value: conv(b.purchasePrice)),
        _fWarehouse: TrinaCell(value: b.warehouseName),
        _fExpiry: TrinaCell(
            value: b.expiryDate != null ? Formatters.expiry(b.expiryDate!) : AppStrings.notSet),
        _fDaysLeft: TrinaCell(value: b.daysLeft ?? ''),
        _fValue: TrinaCell(value: conv(b.batchValue)),
        _fLow: TrinaCell(value: ''),
      },
    );
  }

  /// يفتح حوار التسوية لدفعة بعينها، ويُحدِّث التقرير بعد نجاحه — الكمية
  /// المعروضة قبل التحديث قديمة فوراً فلا تصحّ تسويةٌ ثانية عليها.
  Future<void> _adjust(_BatchRef batch) async {
    final done = await showAdjustStockDialog(
      context,
      medicineId: batch.medicineId,
      medicineName: batch.medicineName,
      warehouseId: batch.warehouseId,
      warehouseName: batch.warehouseName,
      expiryDate: batch.expiryDate,
      currentQuantity: batch.quantity,
    );
    if (!done) return;
    ref.invalidate(inventoryReportProvider);
    // التسوية تُصدِر فاتورة شراء (زيادة) أو بيع (نقص) فعلية — راجع
    // AdjustStockHandler. بلا هذا الإبطال تبقى قائمتا الفواتير بحالتهما
    // المخزَّنة القديمة فلا تظهر فيهما الفاتورة الجديدة إلا بتحديث يدوي.
    ref.invalidate(salesListProvider);
    ref.invalidate(purchasesListProvider);
    ref.invalidate(dashboardProvider);
  }

  // ───────────────────────────── بطاقات ─────────────────────────────

  Widget _cards(
    BuildContext context,
    InventoryReport r, {
    required double Function(double) conv,
    required String code,
    required Widget header,
    required Color lowColor,
    required Color soonColor,
    required Color expiredColor,
  }) {
    final low = <InventoryItem>[];
    final rest = <InventoryItem>[];
    for (final item in r.items) {
      (item.isLowStock ? low : rest).add(item);
    }

    String valueOf(List<InventoryItem> items) {
      final total = items.fold<double>(0, (s, i) => s + i.stockValue);
      final count = arabicCount(items.length, 'صنف واحد', 'صنفان', 'أصناف');
      return '${Formatters.money(conv(total), code)} · $count';
    }

    return ReportCardList<InventoryItem>(
      header: header,
      groups: [
        if (low.isNotEmpty)
          ReportGroup<InventoryItem>(
            label: AppStrings.lowStockCount,
            summary: valueOf(low),
            color: lowColor,
            items: low,
          ),
        if (rest.isNotEmpty)
          ReportGroup<InventoryItem>(
            label: AppStrings.medicinesInStock,
            summary: valueOf(rest),
            items: rest,
          ),
      ],
      cardBuilder: (context, item) => _itemCard(
        context,
        item,
        conv: conv,
        code: code,
        lowColor: lowColor,
        soonColor: soonColor,
        expiredColor: expiredColor,
      ),
    );
  }

  Widget _itemCard(
    BuildContext context,
    InventoryItem item, {
    required double Function(double) conv,
    required String code,
    required Color lowColor,
    required Color soonColor,
    required Color expiredColor,
  }) {
    final theme = Theme.of(context);
    final batches = item.batches;

    return ReportCard(
      key: ValueKey(item.medicineId),
      icon: Icons.medication_outlined,
      title: item.brandName,
      subtitle: batches.isEmpty
          ? null
          : arabicCount(batches.length, 'دفعة واحدة', 'دفعتان', 'دفعات'),
      accent: item.isLowStock ? lowColor : null,
      badge: item.isLowStock
          ? ReportCardBadge(AppStrings.lowStockCount, color: lowColor)
          : null,
      metrics: [
        ReportMetric(
          AppStrings.qtyLabel,
          Formatters.qty(item.quantity),
          color: item.isLowStock ? lowColor : null,
          strong: true,
        ),
        ReportMetric(
          AppStrings.stockValue,
          Formatters.money(conv(item.stockValue), code),
          color: theme.colorScheme.primary,
        ),
        if (item.baseUnitSalePrice != 0)
          ReportMetric(
            AppStrings.priceColumn,
            Formatters.money(conv(item.baseUnitSalePrice), code),
          ),
        if (item.baseUnitCost != 0)
          ReportMetric(
            AppStrings.costShort,
            Formatters.money(conv(item.baseUnitCost), code),
          ),
      ],
      expandLabel: 'عرض الدفعات',
      expandedBuilder: batches.isEmpty
          ? null
          : (context) => ReportLineTable(
                headers: const [AppStrings.qtyLabel, AppStrings.stockValue],
                lines: [
                  for (final b in batches)
                    ReportLine(
                      title: b.expiryDate == null
                          ? 'بلا تاريخ صلاحية'
                          : _ymd(b.expiryDate!),
                      subtitle: _batchSubtitle(b),
                      // المنتهيةُ حمراء والقريبةُ برتقالية — اللونُ على السطر
                      // كلِّه لا على التاريخ وحده، فيُلتقط بلمحة.
                      color: b.daysLeft == null
                          ? null
                          : b.daysLeft! < 0
                              ? expiredColor
                              : b.daysLeft! <= 90
                                  ? soonColor
                                  : null,
                      values: [
                        Formatters.qty(b.quantity),
                        Formatters.money(conv(b.batchValue), code),
                      ],
                    ),
                ],
              ),
    );
  }

  static String? _batchSubtitle(InventoryBatch b) {
    final parts = [
      if (b.warehouseName.isNotEmpty) b.warehouseName,
      if (b.daysLeft != null)
        b.daysLeft! < 0
            ? 'منتهية منذ ${-b.daysLeft!} يوماً'
            : 'يتبقّى ${b.daysLeft} يوماً',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static String _ymd(DateTime d) {
    final l = d.toLocal();
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-'
        '${l.day.toString().padLeft(2, '0')}';
  }
}

/// بيانات دفعة واحدة لازمة لفتح حوار التسوية — مُجمَّعة من صف الشجرة (أب
/// بدفعة واحدة، أو ابن) بلا إعادة البحث عن الدواء/الدفعة بعد الضغط.
class _BatchRef {
  const _BatchRef({
    required this.medicineId,
    required this.medicineName,
    required this.warehouseId,
    required this.warehouseName,
    required this.expiryDate,
    required this.quantity,
  });

  final String medicineId;
  final String medicineName;
  final String warehouseId;
  final String warehouseName;
  final DateTime? expiryDate;
  final double quantity;
}
