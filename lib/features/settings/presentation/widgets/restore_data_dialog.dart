import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/sync/restore_controller.dart';
import 'package:saydaliati/core/sync/restore_service.dart';
import 'package:saydaliati/core/sync/sync_entity_types.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/dialogs/adaptive_modal.dart';

/// وصفُ نوعٍ في القائمة — اسمُه كما يعرفه المستخدم لا كما يعرفه الخادم.
class _Restorable {
  const _Restorable(this.type, this.label, this.icon, {this.note});

  final String type;
  final String label;
  final IconData icon;

  /// تنبيهٌ تحت الاسم (الكاتلوغ العامّ وحده: ٢٢٫٥ ألف صنف).
  final String? note;
}

const List<_Restorable> _rows = [
  _Restorable(
    SyncEntityTypes.currencies,
    AppStrings.syncCurrencies,
    Icons.payments_outlined,
  ),
  _Restorable(
    SyncEntityTypes.units,
    AppStrings.syncUnits,
    Icons.straighten_outlined,
  ),
  _Restorable(
    SyncEntityTypes.categories,
    AppStrings.syncCategories,
    Icons.category_outlined,
  ),
  _Restorable(
    SyncEntityTypes.medicines,
    AppStrings.restoreMyMedicines,
    Icons.medication_outlined,
  ),
  _Restorable(
    SyncEntityTypes.stocks,
    AppStrings.syncStock,
    Icons.inventory_2_outlined,
  ),
  _Restorable(
    SyncEntityTypes.customers,
    AppStrings.syncCustomers,
    Icons.people_alt_outlined,
  ),
  _Restorable(
    SyncEntityTypes.accounts,
    AppStrings.restoreAccounts,
    Icons.account_balance_outlined,
  ),
  _Restorable(
    SyncEntityTypes.catalog,
    AppStrings.restoreCatalog,
    Icons.menu_book_outlined,
    note: AppStrings.restoreCatalogNote,
  ),
];

/// يفتح «إعادة تخزين البيانات» — حواراً على ويندوز، ورقةً سفلية على الموبايل.
Future<void> showRestoreDataDialog(BuildContext context) =>
    showAdaptiveModal<void>(context, builder: (_) => const RestoreDataSheet());

/// قائمةُ ما يمكن إعادةُ تخزينه، بآخر وقتٍ أُعيد فيه وحالتِه الآن.
///
/// والسحبُ يعيش في [RestoreController] لا هنا: إغلاقُ النافذة في منتصف
/// استبدالٍ هو ما يُنتج نسخةً نصفَ ممتلئة، فلا يُربط بعمر هذه الشاشة.
class RestoreDataSheet extends ConsumerWidget {
  const RestoreDataSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final progress = ref.watch(restoreControllerProvider);
    final controller = ref.read(restoreControllerProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              const Icon(Icons.restart_alt),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  AppStrings.restoreData,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: AppStrings.close,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Text(
            AppStrings.restoreDataIntro,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const Divider(height: 1),
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: _rows.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) => _RestoreRow(
              row: _rows[i],
              progress: progress,
              onRestore: () => controller.restore(_rows[i].type),
            ),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text(AppStrings.close),
              ),
              const SizedBox(width: AppSpacing.sm),
              FilledButton.icon(
                onPressed: progress.busy ? null : controller.restoreAll,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text(AppStrings.restoreAll),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RestoreRow extends StatelessWidget {
  const _RestoreRow({
    required this.row,
    required this.progress,
    required this.onRestore,
  });

  final _Restorable row;
  final RestoreProgress progress;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final running = progress.running == row.type;
    final queued = progress.isPending(row.type);
    final result = progress.results[row.type];
    final at = progress.lastRestoredAt[row.type];

    return ListTile(
      leading: Icon(row.icon, color: theme.colorScheme.primary),
      title: Text(row.label),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _subtitle(running: running, queued: queued, result: result, at: at),
            style: theme.textTheme.bodySmall?.copyWith(
              color: _subtitleColor(theme, result),
            ),
          ),
          if (row.note != null)
            Text(
              row.note!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
      trailing: running
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: AppStrings.restoreOne,
              // أثناء سحبةٍ جارية يُضاف النوعُ إلى الطابور لا تُفتح عليه سحبةٌ
              // ثانية، فيبقى الزرُّ عاملاً إلا لما هو في الطابور أصلاً.
              onPressed: queued ? null : onRestore,
            ),
    );
  }

  static String _subtitle({
    required bool running,
    required bool queued,
    required RestoreResult? result,
    required DateTime? at,
  }) {
    if (running) return AppStrings.restoring;
    if (queued) return AppStrings.restoreQueued;
    final failure = switch (result) {
      RestoreResult.failed => AppStrings.restoreFailed,
      RestoreResult.serverEmpty => AppStrings.restoreServerEmpty,
      RestoreResult.offline => AppStrings.restoreOffline,
      _ => null,
    };
    if (failure != null) return failure;
    if (at == null) return AppStrings.neverRestored;
    return '${AppStrings.lastRestored}: ${_fmt(at)}';
  }

  static Color? _subtitleColor(ThemeData theme, RestoreResult? result) =>
      result == null || result == RestoreResult.done
      ? theme.colorScheme.onSurfaceVariant
      : theme.colorScheme.error;

  /// «اليوم ١٤:٣٢» لِما جرى اليوم، والتاريخُ كاملاً لِما قبله — الساعةُ وحدها
  /// على ختمٍ عمرُه أسبوعٌ تُقرأ كأنها اليوم.
  static String _fmt(DateTime at) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    final time =
        '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
    if (day == today) return 'اليوم $time';
    if (day == today.subtract(const Duration(days: 1))) return 'أمس $time';
    return '${Formatters.date(at)} $time';
  }
}
