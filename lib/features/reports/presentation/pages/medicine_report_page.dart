import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/reports/domain/entities/medicine_report.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card_list.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_line_table.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/async_value_widget.dart';
import 'package:saydaliati/shared/widgets/buttons/app_refresh_button.dart';
import 'package:saydaliati/shared/widgets/cards/stat_chips_bar.dart';

/// تقرير دواءٍ واحد — بروح بطاقات التقارير نفسها: شرائحُ أرقام، ثمّ بطاقةُ
/// تفاصيل، ثمّ بطاقةُ دفعاتٍ بتواريخ صلاحيتها ملوّنةً بحالتها.
///
/// ولا مبدّلَ عرضٍ هنا: هذه شاشةُ كيانٍ واحد لا قائمة، فالجدولُ فيها كان
/// جدولين صغيرين بارتفاعٍ ثابت داخل قائمةٍ تُمرَّر — شكلٌ لا يفيد أحداً.
class MedicineReportPage extends ConsumerWidget {
  const MedicineReportPage({required this.medicineId, super.key});

  final String medicineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(medicineReportProvider(medicineId));
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.medicineReport),
        actions: [
          AppRefreshButton(
            onRefresh: () =>
                ref.refresh(medicineReportProvider(medicineId).future),
          ),
        ],
      ),
      body: AsyncValueWidget(
        value: async,
        onRetry: () => ref.invalidate(medicineReportProvider(medicineId)),
        data: (report) => _ReportBody(
          report: report,
          code: ref.watch(baseCurrencyProvider)?.code ?? '',
        ),
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.report, required this.code});

  final MedicineReport report;
  final String code;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sem = context.semantic;

    final stats = StatChipsBar(chips: [
      StatChip(
        label: AppStrings.stockQuantity,
        value: Formatters.integer(report.stockQuantity),
        icon: Icons.inventory_2_outlined,
        color: report.isLowStock ? sem.warning : theme.colorScheme.primary,
      ),
      StatChip(
        label: AppStrings.soldQuantity,
        value: Formatters.integer(report.soldQuantity),
        icon: Icons.sell_outlined,
        color: sem.success,
      ),
      StatChip(
        label: AppStrings.unitPriceLabel,
        value: Formatters.money(report.unitPrice, code),
        icon: Icons.payments_outlined,
        color: theme.colorScheme.secondary,
      ),
      StatChip(
        label: AppStrings.costPriceLabel,
        value: Formatters.money(report.purchaseCost, code),
        icon: Icons.shopping_bag_outlined,
        color: Colors.orange.shade800,
      ),
      StatChip(
        label: AppStrings.totalSales,
        value: Formatters.money(report.totalSalesAmount, code),
        icon: Icons.trending_up,
      ),
      StatChip(
        label: AppStrings.transactionsCount,
        value: Formatters.integer(report.totalTransactions),
        icon: Icons.receipt_long_outlined,
        color: sem.info,
      ),
    ]);

    final infoRows = <(String, String)>[
      if (report.category.isNotEmpty) (AppStrings.category, report.category),
      if (report.manufacturerName.isNotEmpty)
        (AppStrings.manufacturer, report.manufacturerName),
      if (report.expiryDate != null)
        (AppStrings.expiry, Formatters.expiry(report.expiryDate!)),
      if (report.notes.isNotEmpty) (AppStrings.notes, report.notes),
    ];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(report.name, style: theme.textTheme.headlineSmall),
        if (report.code.isNotEmpty)
          Text(report.code,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            if (report.isLowStock)
              _Flag(
                  label: AppStrings.lowStockFlag,
                  color: sem.warning,
                  icon: Icons.warning_amber_rounded),
            if (report.isNearExpiry)
              _Flag(
                  label: AppStrings.nearExpiry,
                  color: theme.colorScheme.error,
                  icon: Icons.event_busy_outlined),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        stats,
        if (infoRows.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(AppStrings.details, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          ReportCard(
            icon: Icons.info_outline,
            title: AppStrings.details,
            metrics: [
              for (final (f, v) in infoRows) ReportMetric(f, v),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text(AppStrings.stockBatchesTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        report.batches.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(AppStrings.noBatchesInStock,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.hintColor)),
              )
            : ReportCard(
                icon: Icons.inventory_2_outlined,
                title: AppStrings.stockBatchesTitle,
                subtitle: arabicBatches(report.batches.length),
                metrics: [
                  ReportMetric(
                    AppStrings.qtyLabel,
                    Formatters.qty(report.batches
                        .fold<double>(0, (s, b) => s + b.quantityAvailable)),
                    strong: true,
                  ),
                ],
                expandLabel: 'عرض الدفعات',
                expandedBuilder: (context) => ReportLineTable(
                  headers: const [
                    AppStrings.qtyLabel,
                    AppStrings.daysLeftColumn,
                  ],
                  lines: [
                    for (final b in report.batches)
                      ReportLine(
                        title: b.expiryDate == null
                            ? 'بلا تاريخ صلاحية'
                            : Formatters.expiry(b.expiryDate!),
                        subtitle:
                            b.warehouseName.isEmpty ? null : b.warehouseName,
                        color: _daysColor(b.daysLeft),
                        values: [
                          Formatters.qty(b.quantityAvailable),
                          b.daysLeft == null ? '—' : '${b.daysLeft}',
                        ],
                      ),
                  ],
                ),
              ),
      ],
    );
  }

  static Color? _daysColor(int? days) {
    if (days == null) return null;
    if (days < 0) return Colors.red.shade700;
    if (days <= 90) return Colors.orange.shade800;
    return null;
  }
}

class _Flag extends StatelessWidget {
  const _Flag({required this.label, required this.color, required this.icon});

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.brSm,
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: AppSpacing.xs),
          Text(label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
        ],
      ),
    );
  }
}
