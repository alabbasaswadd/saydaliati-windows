import 'package:flutter/material.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_inline_input.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// حوار خصم السطر — يعيد المبلغ الجديد، أو `null` إن أُلغي.
///
/// الخصم **مبلغ** بعملة الفاتورة لا نسبة، اتّساقاً مع شاشة المبيعات
/// (`total = سعر × كمية − خصم`): الصيدلي يحسم «٥٠٠ ليرة» لا «٣٪».
///
/// يُقيَّد بسقف السطر: خصمٌ يفوق إجماليَّه يقلب الإجمالي سالباً فيُفسد مجموع
/// الفاتورة بلا أن يُنبّه أحد.
Future<double?> showLineDiscountDialog(
  BuildContext context, {
  required String medicineName,
  required double currentDiscount,
  required double lineGrossTotal,
  required String currencyCode,
}) => showDialog<double>(
  context: context,
  builder: (_) => _LineDiscountDialog(
    medicineName: medicineName,
    currentDiscount: currentDiscount,
    lineGrossTotal: lineGrossTotal,
    currencyCode: currencyCode,
  ),
);

class _LineDiscountDialog extends StatefulWidget {
  const _LineDiscountDialog({
    required this.medicineName,
    required this.currentDiscount,
    required this.lineGrossTotal,
    required this.currencyCode,
  });

  final String medicineName;
  final double currentDiscount;
  final double lineGrossTotal;
  final String currencyCode;

  @override
  State<_LineDiscountDialog> createState() => _LineDiscountDialogState();
}

class _LineDiscountDialogState extends State<_LineDiscountDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.currentDiscount > 0
        ? Formatters.editable(widget.currentDiscount)
        : '',
  );

  double get _entered => Formatters.parse(_controller.text) ?? 0;

  bool get _exceedsLine => _entered > widget.lineGrossTotal;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_exceedsLine) return;
    Navigator.of(context).pop(_entered < 0 ? 0.0 : _entered);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final net = widget.lineGrossTotal - _entered;

    return Dialog(
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.percent_outlined,
                    color: theme.colorScheme.primary,
                    size: AppSizes.iconLg,
                  ),
                  AppSpacing.hMd,
                  Expanded(
                    child: Text(
                      'خصم السطر',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    iconSize: AppSizes.iconXs,
                    tooltip: AppStrings.close,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                widget.medicineName,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.hintColor,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              AppSpacing.vMd,
              TextField(
                controller: _controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [numericInputFormatter],
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'مبلغ الخصم (${widget.currencyCode})',
                  prefixIcon: const Icon(Icons.local_offer_outlined),
                  errorText: _exceedsLine
                      ? 'الخصم أكبر من إجمالي السطر '
                            '(${Formatters.money(widget.lineGrossTotal, widget.currencyCode)})'
                      : null,
                ),
              ),
              AppSpacing.vMd,
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('صافي السطر', style: theme.textTheme.bodyMedium),
                  Text(
                    Formatters.money(
                      _exceedsLine ? widget.lineGrossTotal : net,
                      widget.currencyCode,
                    ),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              AppSpacing.vLg,
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(
                    height: AppSizes.buttonHeightSm,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(AppStrings.cancel),
                    ),
                  ),
                  AppSpacing.hSm,
                  SizedBox(
                    height: AppSizes.buttonHeightSm,
                    child: FilledButton(
                      onPressed: _exceedsLine ? null : _submit,
                      child: const Text(AppStrings.save),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
