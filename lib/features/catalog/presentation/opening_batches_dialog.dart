import 'package:flutter/material.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/inputs/app_date_picker.dart';

/// دفعةُ أوّل مدّة واحدة: كمّيةٌ وتاريخ صلاحيةٍ اختياري.
///
/// المخزون الموجود على الرفّ نادراً ما يكون دفعةً واحدة — عشرُ علبٍ تنتهي في
/// أيار وخمسٌ في تشرين شيءٌ عاديّ. وجمعُها في رقمٍ واحد يُفقد التنبيهَ
/// قدرتَه: الدفعة القريبة تختفي خلف البعيدة فلا يُحذَّر منها أحد.
class OpeningBatchInput {
  const OpeningBatchInput({required this.quantity, this.expiry});

  final double quantity;

  /// `null` = لا تاريخ. مسموحٌ به: الكاتلوغ لا يحمل تواريخ، وبعضُ ما على
  /// الرفّ بلا علبةٍ تُقرأ.
  final DateTime? expiry;
}

/// «كم لديك منه الآن؟» — ودفعاتُه بتواريخها، في نافذةٍ واحدة.
///
/// يعيد [Medicine] المُنشأ عند النجاح، أو `null` إن تراجع صاحبه.
///
/// [onSave] يُنفّذ الحفظ ويعيد الدواء، أو `null` عند الفشل — فتبقى النافذة
/// مفتوحة ولا يُعاد إدخال الدفعات.
Future<Medicine?> showOpeningBatchesDialog(
  BuildContext context, {
  required String medicineName,
  required Future<Medicine?> Function(List<OpeningBatchInput> batches) onSave,
}) =>
    showDialog<Medicine>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _OpeningBatchesDialog(
        medicineName: medicineName,
        onSave: onSave,
      ),
    );

/// سطرٌ قيد التحرير — كمّيةٌ وتاريخ، ومتحكّمُ نصٍّ يحفظ ما كُتب جزئياً.
class _BatchDraft {
  _BatchDraft({double quantity = 1})
      : controller = TextEditingController(text: Formatters.editable(quantity));

  final TextEditingController controller;
  DateTime? expiry;

  double? get quantity {
    final v = Formatters.parse(controller.text);
    return (v != null && v > 0) ? v : null;
  }

  void dispose() => controller.dispose();
}

/// الكمية تُكتَب لا تُدار بالأزرار فقط: عدّ الرفّ «٣٧»، وستٌّ وثلاثون نقرة
/// ليست طريقةً لإدخاله. ويبقى الزرّان للتصحيحات الصغيرة التي يُحسنانها.
///
/// وتاريخ الصلاحية **اختياري لكل دفعة**: ما قُرئ من العلبة يُكتَب، وما لا
/// علبةَ له يُترك — وإجبارُ تاريخٍ مخترَع كان يُنتج تنبيهاتٍ لا تعني شيئاً.
class _OpeningBatchesDialog extends StatefulWidget {
  const _OpeningBatchesDialog({
    required this.medicineName,
    required this.onSave,
  });

  final String medicineName;
  final Future<Medicine?> Function(List<OpeningBatchInput> batches) onSave;

  @override
  State<_OpeningBatchesDialog> createState() => _OpeningBatchesDialogState();
}

class _OpeningBatchesDialogState extends State<_OpeningBatchesDialog> {
  final _drafts = <_BatchDraft>[_BatchDraft()];
  bool _saving = false;

  @override
  void dispose() {
    for (final d in _drafts) {
      d.dispose();
    }
    super.dispose();
  }

  double get _total => _drafts.fold(0, (sum, d) => sum + (d.quantity ?? 0));

  /// الدفعات الصالحة — ما كمّيتُه موجبة.
  List<OpeningBatchInput> get _batches => [
        for (final d in _drafts)
          if (d.quantity != null)
            OpeningBatchInput(quantity: d.quantity!, expiry: d.expiry),
      ];

  /// تاريخان متطابقان يندمجان دفعةً واحدة في الخادم، فيختفي سطرٌ كتبه صاحبه
  /// ولا يُقال له لماذا. يُمنَع هنا حيث يُرى السببُ ويُصحَّح.
  bool get _hasDuplicateExpiry {
    final seen = <String>{};
    for (final b in _batches) {
      final key = b.expiry == null ? '' : Formatters.date(b.expiry!);
      if (!seen.add(key)) return true;
    }
    return false;
  }

  bool get _canSave => !_saving && _batches.isNotEmpty && !_hasDuplicateExpiry;

  void _addDraft() => setState(() => _drafts.add(_BatchDraft()));

  void _removeDraft(int index) {
    final removed = _drafts.removeAt(index);
    setState(() {});
    // بعد الإطار: متحكّمه ما يزال مربوطاً بحقلٍ في شجرة هذا الإطار.
    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    final created = await widget.onSave(_batches);
    if (!mounted) return;
    // النجاح وحده يُغلق النافذة. والفشل يترك الأرقام مكانها، وخلفه على
    // الشاشة ما قاله الحفظ عن سببه.
    if (created != null) {
      Navigator.pop(context, created);
      return;
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;

    return PopScope(
      // دفعاتُ أوّل مدّةٍ نصفَ مكتوبة أسوأ من بطيئة.
      canPop: !_saving,
      child: Dialog(
        backgroundColor: theme.colorScheme.surface,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580, maxHeight: 640),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'كم لديك منه الآن؟',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  widget.medicineName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: semantic.textSecondary),
                ),
                AppSpacing.vLg,
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (var i = 0; i < _drafts.length; i++)
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: _BatchRow(
                              draft: _drafts[i],
                              enabled: !_saving,
                              // آخرُ سطرٍ لا يُحذَف: فاتورةٌ بلا دفعة لا
                              // معنى لها، وزرٌّ يُفرّغ الشاشة ثم يمنع الحفظ
                              // أسوأ من زرٍّ معطَّل.
                              onRemove: _drafts.length > 1 && !_saving
                                  ? () => _removeDraft(i)
                                  : null,
                              onChanged: () => setState(() {}),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _saving ? null : _addDraft,
                    icon: const Icon(Icons.add, size: AppSizes.iconSm),
                    label: const Text('إضافة دفعة بتاريخ آخر'),
                  ),
                ),
                if (_hasDuplicateExpiry) ...[
                  AppSpacing.vSm,
                  Text(
                    'ثمّة دفعتان بالتاريخ نفسه — ادمجهما أو غيّر أحدهما.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.error),
                  ),
                ],
                AppSpacing.vMd,
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: semantic.info.withValues(alpha: 0.08),
                    borderRadius: AppRadius.brMd,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: AppSizes.iconSm,
                        color: semantic.info,
                      ),
                      AppSpacing.hSm,
                      Expanded(
                        child: Text(
                          'تُسجَّل هذه الكميات فاتورةَ أول مدّة — مخزونٌ تملكه '
                          'سلفاً، يُقيَّد مقابل رأس المال لا مقابل مورّد. '
                          'وتاريخ الصلاحية اختياري.',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: semantic.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.vMd,
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('الإجمالي', style: theme.textTheme.bodyMedium),
                    Text(
                      Formatters.qty(_total),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                AppSpacing.vLg,
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: AppSizes.buttonHeightSm,
                        child: OutlinedButton(
                          onPressed:
                              _saving ? null : () => Navigator.pop(context),
                          child: const Text(AppStrings.cancel),
                        ),
                      ),
                    ),
                    AppSpacing.hMd,
                    Expanded(
                      child: SizedBox(
                        height: AppSizes.buttonHeightSm,
                        child: FilledButton(
                          onPressed: _canSave ? _save : null,
                          child: _saving
                              ? const SizedBox(
                                  width: AppSizes.iconSm,
                                  height: AppSizes.iconSm,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('حفظ كأول مدّة'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// سطرُ دفعة: كمّيةٌ بعدّاد، وتاريخُ صلاحيةٍ اختياري، وزرّ حذف.
class _BatchRow extends StatelessWidget {
  const _BatchRow({
    required this.draft,
    required this.enabled,
    required this.onRemove,
    required this.onChanged,
  });

  final _BatchDraft draft;
  final bool enabled;

  /// `null` للسطر الأخير — لا يُحذَف.
  final VoidCallback? onRemove;

  final VoidCallback onChanged;

  void _step(double by) {
    final next = (draft.quantity ?? 0) + by;
    if (next < 1) return;
    draft.controller.text = Formatters.editable(next);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        IconButton.filledTonal(
          icon: const Icon(Icons.remove),
          iconSize: AppSizes.iconSm,
          onPressed: enabled ? () => _step(-1) : null,
        ),
        SizedBox(
          width: 86,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: TextField(
              controller: draft.controller,
              enabled: enabled,
              textAlign: TextAlign.center,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => onChanged(),
            ),
          ),
        ),
        IconButton.filledTonal(
          icon: const Icon(Icons.add),
          iconSize: AppSizes.iconSm,
          onPressed: enabled ? () => _step(1) : null,
        ),
        AppSpacing.hSm,
        Expanded(
          child: AppDatePicker(
            value: draft.expiry,
            label: 'تاريخ الصلاحية (اختياري)',
            hint: 'بلا تاريخ',
            enabled: enabled,
            // لا تاريخَ ماضٍ: دفعةٌ منتهية يرفضها الخادم، ومنعُها هنا يُجنّب
            // رحلةً كاملة إلى رسالة خطأ.
            firstDate: DateTime.now(),
            lastDate: DateTime(DateTime.now().year + 20),
            onChanged: (value) {
              draft.expiry = value;
              onChanged();
            },
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close),
          iconSize: AppSizes.iconSm,
          tooltip: 'حذف الدفعة',
          color: theme.colorScheme.error,
          onPressed: onRemove,
        ),
      ],
    );
  }
}
