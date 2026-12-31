import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/reports/stock_adjustments_providers.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/inputs/app_text_field.dart';

/// تعديلُ كمية فاتورة تسويةٍ وملاحظتها؛ الخادم يعدّل المخزون والسند معها.
/// يُرجع `true` بعد نجاح الحفظ.
Future<bool> showEditAdjustmentDialog(
  BuildContext context,
  StockAdjustmentRow row,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _EditAdjustmentDialog(row),
    ) ??
    false;

class _EditAdjustmentDialog extends ConsumerStatefulWidget {
  const _EditAdjustmentDialog(this.row);

  final StockAdjustmentRow row;

  @override
  ConsumerState<_EditAdjustmentDialog> createState() =>
      _EditAdjustmentDialogState();
}

class _EditAdjustmentDialogState extends ConsumerState<_EditAdjustmentDialog> {
  late final _quantity = TextEditingController(
      text: widget.row.quantity.toString().replaceFirst(RegExp(r'\.0+$'), ''));
  late final _note = TextEditingController(text: widget.row.note ?? '');
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final quantity = double.tryParse(_quantity.text.trim()) ?? 0;
    if (quantity <= 0) {
      setState(() => _error = 'أدخل كمية أكبر من صفر');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      await ref
          .read(stockAdjustmentActionsProvider)
          .update(widget.row.id, quantity, _note.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showFailureSnackbar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('تعديل فاتورة تسوية'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.row.medicineName,
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _quantity,
                label: widget.row.isIncrease
                    ? 'الكمية المُدخَلة إلى المخزون'
                    : 'الكمية المُخرَجة من المخزون',
                isRequired: true,
                enabled: !_saving,
                errorText: _error,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                onFieldSubmitted: (_) => _saving ? null : _save(),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _note,
                label: 'ملاحظة',
                enabled: !_saving,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'يتعدّل المخزون والسند المحاسبي مع الفاتورة.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'جارٍ الحفظ…' : AppStrings.save),
          ),
        ],
      );
}
