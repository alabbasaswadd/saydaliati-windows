import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/permissions/permission_codes.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/purchases/domain/expiry_month.dart';
import 'package:saydaliati/features/reports/domain/entities/expiry_report.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card_list.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_scaffold.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_view_mode.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/cards/stat_chips_bar.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/dialogs/entity_form_dialog.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/filters/filter_bar.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:trina_grid/trina_grid.dart';

enum _ExpiryView { all, soon, expired }

/// تقرير الصلاحية — **بطاقاتٌ مقسومةٌ بالحالة** افتراضاً، وجدولٌ لمن يريده.
///
/// «منتهية» أوّلاً ثمّ «قريبة الانتهاء»: ترتيبُ الإلحاح لا ترتيبُ الأبجدية.
/// وشرائحُ الحالة فوقها تُصفّي المعروض، ونافذةُ التنبيه تُختار من قائمة.
class ExpiryReportPage extends ConsumerStatefulWidget {
  const ExpiryReportPage({super.key});

  @override
  ConsumerState<ExpiryReportPage> createState() => _ExpiryReportPageState();
}

class _ExpiryReportPageState extends ConsumerState<ExpiryReportPage> {
  static const _windows = <int>[30, 60, 90, 180, 36500];
  int _window = 60;
  _ExpiryView _view = _ExpiryView.all;

  TrinaGridStateManager? _gridManager;

  static const _fId = 'id';
  static const _fName = 'name';
  static const _fWarehouse = 'warehouse';
  static const _fExpiry = 'expiry';
  static const _fDays = 'days';
  static const _fQty = 'qty';
  static const _fStatus = 'status';

  String _windowLabel(int w) =>
      w >= 36500 ? AppStrings.windowAll : '$w ${AppStrings.daysUnit}';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(expiryReportProvider(_window));

    return ReportScaffold(
      title: AppStrings.expiryReport,
      showViewSwitch: true,
      actions: [
        if (effectiveReportView(context, ref.watch(reportViewProvider)) == ReportViewMode.table)
          AppGridColumnsButton(managerGetter: () => _gridManager),
      ],
      onRefresh: () => ref.refresh(expiryReportProvider(_window).future),
      body: async.when(
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState.fromError(
          e,
          onRetry: () => ref.invalidate(expiryReportProvider(_window)),
        ),
        data: (r) => _content(context, r),
      ),
    );
  }

  Widget _content(BuildContext context, ExpiryReport r) {
    final soonColor = Colors.orange.shade800;
    final expiredColor = Colors.red.shade700;

    final rows = switch (_view) {
      _ExpiryView.all => [...r.expiringSoon, ...r.expired],
      _ExpiryView.soon => r.expiringSoon,
      _ExpiryView.expired => r.expired,
    };
    final expiredIds = r.expired.map(identityHashCode).toSet();

    final filters = FilterBar(
      children: [
        AppMenuChip<int>(
          icon: Icons.filter_list,
          tooltip: AppStrings.expiryWindow,
          label: '${AppStrings.expiryWindow}: ${_windowLabel(_window)}',
          items: [
            for (final w in _windows)
              PopupMenuItem(value: w, child: Text(_windowLabel(w))),
          ],
          onSelected: (w) => setState(() => _window = w),
        ),
      ],
    );

    final stats = StatChipsBar(chips: [
      StatChip(
        label: AppStrings.windowAll,
        value: Formatters.integer(r.expiringSoon.length + r.expired.length),
        icon: Icons.list_alt_rounded,
        selected: _view == _ExpiryView.all,
        onTap: () => setState(() => _view = _ExpiryView.all),
      ),
      StatChip(
        label: AppStrings.expiringSoonTab,
        value: Formatters.integer(r.expiringSoon.length),
        icon: Icons.schedule_outlined,
        color: soonColor,
        selected: _view == _ExpiryView.soon,
        onTap: () => setState(() => _view = _ExpiryView.soon),
      ),
      StatChip(
        label: AppStrings.expiredTab,
        value: Formatters.integer(r.expired.length),
        icon: Icons.event_busy_outlined,
        color: expiredColor,
        selected: _view == _ExpiryView.expired,
        onTap: () => setState(() => _view = _ExpiryView.expired),
      ),
    ]);

    if (effectiveReportView(context, ref.watch(reportViewProvider)) == ReportViewMode.cards) {
      return _cards(
        context,
        r,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [filters, const SizedBox(height: AppSpacing.sm), stats],
        ),
        soonColor: soonColor,
        expiredColor: expiredColor,
      );
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // شرائح الحالة القابلة للنقر (تفلتر العرض) + نافذة التنبيه.
          filters,
          const SizedBox(height: AppSpacing.sm),
          stats,
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: rows.isEmpty
                ? EmptyState(
                    icon: Icons.event_busy_outlined,
                    message: _view == _ExpiryView.expired
                        ? AppStrings.noExpired
                        : AppStrings.noExpiringSoon,
                  )
                : AppGrid(
                    // نفس إصلاح stocktake_report_page.dart: عدد الدفعات وحده
                    // لا يلتقط تغيّر كمية دفعةٍ قائمة فتبقى TrinaGrid على
                    // صفوفها المخبَّأة القديمة.
                    key: ValueKey(Object.hash(
                      _window,
                      _view,
                      rows.length,
                      Object.hashAllUnordered(
                          rows.map((b) => Object.hash(b.stockId, b.quantityAvailable))),
                    )),
                    columns: _columns(soonColor, expiredColor),
                    rows: [
                      for (final b in rows)
                        _row(b, expired: expiredIds.contains(identityHashCode(b))),
                    ],
                    onLoaded: (m) => _gridManager = m,
                    // نقرة مزدوجة = تصحيح تاريخ الصلاحية من مكانه: سيرُ
                    // «نظّف تقرير الصلاحية» كان مقطوعاً — التصحيح يستلزم
                    // الذهاب لشاشة المخزون والبحث عن الدفعة من جديد.
                    onRowDoubleTap: (e) {
                      final id = e.row.cells[_fId]?.value?.toString();
                      final batch =
                          rows.where((b) => b.stockId == id).firstOrNull;
                      if (batch != null) _editExpiry(batch);
                    },
                    // تلوين السطر بلون الحالة (برتقالي قريب / أحمر منتهٍ).
                    rowColorCallback: (ctx) {
                      final expired =
                          ctx.row.cells[_fStatus]?.value == AppStrings.expiredTab;
                      return (expired ? expiredColor : soonColor)
                          .withValues(alpha: 0.05);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────────── بطاقات ─────────────────────────────

  Widget _cards(
    BuildContext context,
    ExpiryReport r, {
    required Widget header,
    required Color soonColor,
    required Color expiredColor,
  }) {
    final showExpired = _view != _ExpiryView.soon && r.expired.isNotEmpty;
    final showSoon = _view != _ExpiryView.expired && r.expiringSoon.isNotEmpty;

    if (!showExpired && !showSoon) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: header,
          ),
          Expanded(
            child: EmptyState(
              icon: Icons.event_busy_outlined,
              message: _view == _ExpiryView.expired
                  ? AppStrings.noExpired
                  : AppStrings.noExpiringSoon,
            ),
          ),
        ],
      );
    }

    String qtyOf(List<ExpiryBatch> batches) {
      final qty = batches.fold<double>(0, (s, b) => s + b.quantityAvailable);
      final count = arabicCount(batches.length, 'دفعة واحدة', 'دفعتان', 'دفعات');
      return '$count · ${Formatters.qty(qty)} ${AppStrings.qtyLabel}';
    }

    return ReportCardList<ExpiryBatch>(
      header: header,
      groups: [
        // المنتهيةُ أوّلاً: بضاعةٌ لا تُباع وتُكلّف مالاً، والقريبةُ بعدها.
        if (showExpired)
          ReportGroup<ExpiryBatch>(
            label: AppStrings.expiredTab,
            summary: qtyOf(r.expired),
            color: expiredColor,
            items: r.expired,
          ),
        if (showSoon)
          ReportGroup<ExpiryBatch>(
            label: AppStrings.expiringSoonTab,
            summary: qtyOf(r.expiringSoon),
            color: soonColor,
            items: r.expiringSoon,
          ),
      ],
      cardBuilder: (context, b) => _batchCard(
        context,
        b,
        soonColor: soonColor,
        expiredColor: expiredColor,
      ),
    );
  }

  Widget _batchCard(
    BuildContext context,
    ExpiryBatch b, {
    required Color soonColor,
    required Color expiredColor,
  }) {
    final expired = b.daysLeft < 0;
    final color = expired ? expiredColor : soonColor;

    return ReportCard(
      key: ValueKey(b.stockId),
      // نقرة = تصحيح التاريخ من مكانه (نفس سير الموبايل).
      onTap: () => _editExpiry(b),
      icon: expired ? Icons.event_busy_outlined : Icons.schedule_outlined,
      title: b.brandName,
      subtitle: b.warehouseName.isEmpty ? null : b.warehouseName,
      trailing: _ymd(b.expiryDate),
      accent: color,
      badge: ReportCardBadge(
        expired ? AppStrings.expiredTab : AppStrings.expiringSoonTab,
        color: color,
      ),
      metrics: [
        ReportMetric(
          AppStrings.qtyLabel,
          Formatters.qty(b.quantityAvailable),
          strong: true,
        ),
        ReportMetric(
          AppStrings.daysLeftColumn,
          expired
              ? 'منذ ${-b.daysLeft} ${AppStrings.daysUnit}'
              : '${b.daysLeft} ${AppStrings.daysUnit}',
          color: color,
        ),
        ReportMetric(AppStrings.expiryColumn, _ymd(b.expiryDate)),
      ],
    );
  }

  static String _ymd(DateTime d) {
    final l = d.toLocal();
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-'
        '${l.day.toString().padLeft(2, '0')}';
  }

  List<TrinaColumn> _columns(Color soonColor, Color expiredColor) {
    return [
      // معرّف الدفعة — مخفيٌّ، تقرأه نقرةُ التصحيح المزدوجة فقط.
      appGridTextColumn('', _fId, width: 1, hide: true),
      appGridTextColumn(AppStrings.medicineName, _fName, width: 240),
      appGridTextColumn(AppStrings.warehouseColumn, _fWarehouse,
          width: 140, hide: true),
      appGridTextColumn(AppStrings.expiryColumn, _fExpiry,
          width: 110, textAlign: TrinaColumnTextAlign.center),
      // المتبقي بالأيام — سالب للمنتهي، ملوّن بالحالة، LTR لإشارة السالب.
      appGridNumberColumn(AppStrings.daysLeftColumn, _fDays, width: 100,
          format: '#', renderer: (ctx) {
        final v = ctx.cell.value;
        final n = v is num ? v.toInt() : int.tryParse(v?.toString() ?? '');
        if (n == null) return const SizedBox.shrink();
        final color = n < 0 ? expiredColor : soonColor;
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            '$n',
            textAlign: TextAlign.center,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        );
      }),
      appGridNumberColumn(AppStrings.qtyLabel, _fQty, width: 100),
      // الحالة: شريحة ملوّنة.
      TrinaColumn(
        title: AppStrings.stockStatus,
        field: _fStatus,
        type: TrinaColumnType.text(),
        width: 120,
        enableEditingMode: false,
        textAlign: TrinaColumnTextAlign.center,
        renderer: (ctx) {
          final label = ctx.cell.value?.toString() ?? '';
          final expired = label == AppStrings.expiredTab;
          final color = expired ? expiredColor : soonColor;
          return Center(
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: AppRadius.brSm,
              ),
              child: Text(label,
                  style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ),
          );
        },
      ),
    ];
  }

  /// تصحيح تاريخ صلاحية الدفعة من التقرير مباشرةً (شهر/سنة بصيغ
  /// [ExpiryMonth] المرنة — «5/27»، «05/2027»…؛ يُخزَّن آخرُ يوم بالشهر).
  Future<void> _editExpiry(ExpiryBatch b) async {
    // تصحيحُ الصلاحية تسويةُ مخزون — نفس صلاحية «تسوية» في تقرير المخزون.
    // والحارسُ داخل الدالة لا على كلّ زرّ: إليها ثلاثةُ أبواب (نقرةٌ على
    // البطاقة، ونقرةٌ مزدوجة على سطر الغريد، والزرّ) فحراستُها عند المنبع
    // أضمنُ من حراسة الأبواب واحداً واحداً.
    if (!ref.read(currentUserPermissionsProvider)
        .has(PermissionCodes.inventoryAdjust)) {
      return;
    }
    final current = b.expiryDate.toLocal();
    final result = await showEntityFormDialog(
      context,
      title: '${AppStrings.expiryColumn}: ${b.brandName}',
      icon: Icons.event_outlined,
      fields: [
        EntityField(
          key: 'expiry',
          label: 'الصلاحية (شهر/سنة)',
          initial:
              '${current.month.toString().padLeft(2, '0')}/${current.year}',
          isRequired: true,
        ),
      ],
    );
    if (result == null || !mounted) return;

    final parsed = ExpiryMonth.parse(result['expiry'] ?? '');
    if (parsed == null) {
      AppSnackbar.error(context, 'صيغة غير مقروءة — مثال: 05/2027');
      return;
    }

    // تأكيدٌ بعد قراءة التاريخ لا قبلها: يعرض ما سيصير إليه فعلاً، ويقول
    // أثرَه. وكان الحفظ يجري بضغطةٍ واحدة بلا كلمة، وتاريخُ الصلاحية مفتاحُ
    // ترتيب FEFO لكلّ بيعةٍ قادمة لهذا الدواء.
    final ok = await showConfirmationDialog(
      context,
      title: AppStrings.editExpiryTitle,
      message: '${b.brandName}\n'
          '${Formatters.expiry(b.expiryDate)}  ←  ${Formatters.expiry(parsed)}'
          '\n\n${AppStrings.editExpiryBody}',
      confirmLabel: AppStrings.continueLabel,
      icon: Icons.event_outlined,
    );
    if (!ok || !mounted) return;

    final saved =
        await ref.read(stockRepositoryProvider).setExpiry(b.stockId, parsed);
    if (!mounted) return;
    saved.fold(
      (_) {
        // التقرير والمخزون كلاهما يقرأ التاريخ — يُبطَلان معاً.
        ref
          ..invalidate(expiryReportProvider)
          ..invalidate(stockListProvider);
        AppSnackbar.success(context, 'تم تصحيح تاريخ الصلاحية');
      },
      (failure) => showFailureSnackbar(context, failure),
    );
  }

  TrinaRow<dynamic> _row(ExpiryBatch b, {required bool expired}) {
    return TrinaRow(
      cells: {
        _fId: TrinaCell(value: b.stockId),
        _fName: TrinaCell(value: b.brandName),
        _fWarehouse: TrinaCell(value: b.warehouseName),
        _fExpiry: TrinaCell(value: Formatters.expiry(b.expiryDate)),
        _fDays: TrinaCell(value: b.daysLeft),
        _fQty: TrinaCell(value: b.quantityAvailable),
        _fStatus: TrinaCell(
            value:
                expired ? AppStrings.expiredTab : AppStrings.expiringSoonTab),
      },
    );
  }
}
