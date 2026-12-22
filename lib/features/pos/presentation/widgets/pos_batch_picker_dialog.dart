import 'package:flutter/material.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/sales/domain/entities/medicine_batch.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// الأيام المتبقّية حتى انتهاء الدفعة — `null` لدفعةٍ بلا تاريخ.
///
/// تُحسَب هنا لا تُقرأ من الخادم: نسخة [MedicineBatch] التي يُرجعها منتقي
/// الدفعات تحمل التاريخ وحده، والعدّ مشتقٌّ منه فلا داعي لحقلٍ ثانٍ يتباعد
/// عنه.
int? batchDaysLeft(MedicineBatch batch) {
  final expiry = batch.expiryDate;
  if (expiry == null) return null;
  final today = DateTime.now();
  return DateTime(
    expiry.year,
    expiry.month,
    expiry.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;
}

/// منتقي دفعةٍ لسطر الفاتورة — يعيد المختارة، أو `null` إن أُغلق.
///
/// الدفعات مرتّبةٌ بالأقرب انتهاءً (كما يُرجعها الخادم)، والأولى مُعلَّمةٌ
/// بأنها الافتراضية: البيعُ من الأقرب انتهاءً هو القاعدة، واختيارُ غيرها
/// استثناءٌ يقصده صاحبه — فيُرى أنه خرج عن القاعدة.
Future<MedicineBatch?> showBatchPickerDialog(
  BuildContext context, {
  required String medicineName,
  required List<MedicineBatch> batches,
  String? selectedStockId,
}) => showDialog<MedicineBatch>(
  context: context,
  builder: (_) => _BatchPickerDialog(
    medicineName: medicineName,
    batches: batches,
    selectedStockId: selectedStockId,
  ),
);

class _BatchPickerDialog extends StatelessWidget {
  const _BatchPickerDialog({
    required this.medicineName,
    required this.batches,
    required this.selectedStockId,
  });

  final String medicineName;
  final List<MedicineBatch> batches;
  final String? selectedStockId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;

    return Dialog(
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 460),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.event_outlined,
                    color: theme.colorScheme.primary,
                    size: AppSizes.iconMd,
                  ),
                  AppSpacing.hSm,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'اختيار الدفعة',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          medicineName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: semantic.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    iconSize: AppSizes.iconSm,
                    tooltip: AppStrings.close,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              AppSpacing.vMd,
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: batches.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: semantic.border),
                  itemBuilder: (_, i) => _BatchTile(
                    batch: batches[i],
                    isDefault: i == 0,
                    selected: batches[i].stockId == selectedStockId,
                    onTap: () => Navigator.of(context).pop(batches[i]),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BatchTile extends StatelessWidget {
  const _BatchTile({
    required this.batch,
    required this.isDefault,
    required this.selected,
    required this.onTap,
  });

  final MedicineBatch batch;

  /// أقربُ الدفعات انتهاءً — ما يختاره النظام ما لم يُقَل غيره.
  final bool isDefault;

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;
    final days = batchDaysLeft(batch);

    // اللون يحمل العجلة: ما انتهى، وما يوشك، وما يسع وقته.
    final Color expiryColor;
    if (batch.expiryDate == null) {
      expiryColor = semantic.textSecondary;
    } else if (days != null && days < 0) {
      expiryColor = theme.colorScheme.error;
    } else if (days != null && days <= 90) {
      expiryColor = semantic.warning;
    } else {
      expiryColor = theme.colorScheme.onSurface;
    }

    return ListTile(
      onTap: onTap,
      dense: true,
      selected: selected,
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        size: AppSizes.iconSm,
        color: selected ? theme.colorScheme.primary : semantic.textSecondary,
      ),
      title: Row(
        children: [
          Text(
            batch.expiryDate == null
                ? 'بلا تاريخ صلاحية'
                : Formatters.expiry(batch.expiryDate!),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: expiryColor,
            ),
          ),
          if (isDefault) ...[
            AppSpacing.hSm,
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 1,
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.10),
                borderRadius: AppRadius.brXs,
              ),
              child: Text(
                'الافتراضية',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ],
      ),
      trailing: Text(
        'المتاح ${Formatters.qty(batch.quantityAvailable)}',
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
