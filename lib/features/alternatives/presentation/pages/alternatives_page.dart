import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/alternatives/alternatives_providers.dart';
import 'package:saydaliati/features/alternatives/alternatives_split.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicine_stock_summary.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/buttons/app_segmented_pill.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:trina_grid/trina_grid.dart';

/// Alternatives of a medicine (same active ingredient). Clean, scannable list:
/// a header that states the active ingredient, then one card per alternative
/// showing brand name, manufacturer (الشركة) and price at a glance.
class AlternativesPage extends ConsumerStatefulWidget {
  const AlternativesPage({required this.medicine, super.key});

  final Medicine medicine;

  @override
  ConsumerState<AlternativesPage> createState() => _AlternativesPageState();
}

/// أيّ البدائل تُعرض.
enum _Show { all, mine, notMine }

class _AlternativesPageState extends ConsumerState<AlternativesPage> {
  _Show _show = _Show.all;

  Medicine get medicine => widget.medicine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // قبل الطلب لا بعد رفضه: الباقةُ معلومة، فلا يُسأل الخادمُ ليقول «لا».
    if (ref.watch(planAccessProvider).denies(PlanKeys.alternatives)) {
      return Scaffold(
        appBar: AppBar(title: const Text('البدائل')),
        body: const PlanNoticeView(featureKey: PlanKeys.alternatives),
      );
    }
    final async = ref.watch(medicineAlternativesProvider(medicine.id));
    final owned = ref.watch(medicineCatalogProvider).value ?? const <Medicine>[];
    final stocks = ref.watch(stockListProvider).value;
    final stock = stocks == null
        ? const <String, MedicineStockSummary>{}
        : MedicineStockSummary.fromStocks(stocks);

    return Scaffold(
      appBar: AppBar(title: const Text('البدائل')),
      body: Column(
        children: [
          _Header(medicine: medicine, theme: theme),
          Expanded(
            child: async.when(
              loading: () => const LoadingState(),
              error: (e, _) => ErrorState.fromError(
                e,
                onRetry: () =>
                    ref.invalidate(medicineAlternativesProvider(medicine.id)),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const EmptyState(
                    icon: Icons.swap_horiz_rounded,
                    message: 'لا توجد بدائل مسجّلة لهذا الدواء',
                  );
                }
                final entries =
                    splitAlternatives(items, owned, selfId: medicine.id);
                final mineCount = entries.where((e) => e.isOwned).length;
                final shown = switch (_show) {
                  _Show.all => entries,
                  _Show.mine => entries.where((e) => e.isOwned).toList(),
                  _Show.notMine => entries.where((e) => !e.isOwned).toList(),
                };
                return Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: AppSegmentedPill<_Show>(
                          options: [
                            AppSegmentedOption(
                                value: _Show.all,
                                label: 'الكل (${entries.length})'),
                            AppSegmentedOption(
                                value: _Show.mine,
                                icon: Icons.inventory_2_outlined,
                                label: 'موجود عندي ($mineCount)'),
                            AppSegmentedOption(
                                value: _Show.notMine,
                                icon: Icons.menu_book_outlined,
                                label:
                                    'غير موجود (${entries.length - mineCount})'),
                          ],
                          selected: _show,
                          onChanged: (v) => setState(() => _show = v),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Expanded(
                        child: shown.isEmpty
                            ? EmptyState(
                                icon: Icons.swap_horiz_rounded,
                                message: _show == _Show.mine
                                    ? 'لا يوجد عندك أيّ بديل لهذا الدواء'
                                    : 'كل البدائل موجودة عندك',
                              )
                            : _AlternativesGrid(
                                key: ValueKey(Object.hash(
                                    _show, shown.length, stocks?.length)),
                                entries: shown,
                                stock: stock,
                              ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Top banner: states the active ingredient these alternatives share.
class _Header extends StatelessWidget {
  const _Header({required this.medicine, required this.theme});

  final Medicine medicine;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final ingredient =
        medicine.genericName.isNotEmpty ? medicine.genericName : '—';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
          AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 0),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.10),
        borderRadius: AppRadius.brLg,
        border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.20)),
      ),
      child: Row(
        children: [
          Icon(Icons.science_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('بدائل: ${medicine.displayName}',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text('المادة الفعّالة: $ingredient',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.primary),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// شبكة البدائل — الأسلوب المعتمد: صف لكل بديل بأعمدة واضحة (الدواء، الشركة،
/// الشكل الدوائي، السعر) مع فرز وفلترة لكل عمود.
class _AlternativesGrid extends StatelessWidget {
  const _AlternativesGrid({
    required this.entries,
    required this.stock,
    super.key,
  });

  final List<AlternativeEntry> entries;
  final Map<String, MedicineStockSummary> stock;

  static const _fName = 'name';
  static const _fMine = 'mine';
  static const _fCompany = 'company';
  static const _fForm = 'form';
  static const _fForeign = 'foreign';
  static const _fPrice = 'price';

  static double _priceOf(Medicine m) {
    if (m.units.isEmpty) return 0;
    final u = m.units.firstWhere(
      (x) => x.isDefault,
      orElse: () => m.units.firstWhere(
        (x) => x.isBaseUnit,
        orElse: () => m.units.first,
      ),
    );
    return u.salePrice;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppGrid(
      columns: [
        appGridTextColumn(AppStrings.medicineName, _fName, width: 220),
        // عندي: الكمية المتوفّرة إن كان البديل في أدويتي — ما يُعطى للزبون الآن.
        appGridTextColumn('عندي', _fMine,
            width: 120, textAlign: TrinaColumnTextAlign.center,
            renderer: (ctx) {
          final v = ctx.cell.value?.toString() ?? '';
          if (v.isEmpty) {
            return Text('غير موجود',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.hintColor));
          }
          final out = v == 'نفد';
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(out ? Icons.remove_circle_outline : Icons.check_circle,
                  size: 14,
                  color: out ? theme.colorScheme.error : Colors.green.shade700),
              const SizedBox(width: 4),
              Text(v,
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: out ? theme.colorScheme.error : null)),
            ],
          );
        }),
        appGridTextColumn(AppStrings.manufacturer, _fCompany, width: 170),
        appGridTextColumn(AppStrings.dosageForm, _fForm, width: 120),
        appGridTextColumn('الاسم الأجنبي', _fForeign, width: 160, hide: true),
        appGridNumberColumn(AppStrings.price, _fPrice, width: 120,
            renderer: (ctx) {
          final v = ctx.cell.value;
          final n = v is num ? v.toDouble() : 0.0;
          if (n <= 0) {
            return Text('غير مسعّر',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.hintColor));
          }
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              Formatters.number(n),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }),
      ],
      rows: [
        for (final e in entries)
          TrinaRow(cells: {
            _fName: TrinaCell(value: e.alternative.displayName),
            _fMine: TrinaCell(value: () {
              final o = e.owned;
              if (o == null) return '';
              final q = stock[o.id]?.quantity ?? 0;
              return q <= 0 ? 'نفد' : Formatters.qty(q);
            }()),
            _fCompany: TrinaCell(
                value: e.alternative.manufacturerName?.trim() ?? ''),
            _fForm: TrinaCell(value: e.alternative.dosageForm.label),
            _fForeign: TrinaCell(
                value: e.alternative.foreignName != e.alternative.brandName
                    ? e.alternative.foreignName
                    : ''),
            _fPrice: TrinaCell(value: _priceOf(e.alternative)),
          }),
      ],
    );
  }
}
