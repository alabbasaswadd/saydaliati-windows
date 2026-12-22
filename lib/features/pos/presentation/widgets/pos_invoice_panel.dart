import 'package:flutter/material.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/pos/presentation/models/pos_line.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_batch_picker_dialog.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_inline_input.dart';
import 'package:saydaliati/features/sales/domain/entities/medicine_batch.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// لوحة الفاتورة — جدول الأسطر، كتلة الملخّص، وزرّ الحفظ.
///
/// الأعمدة الأربعة (المادة · الكمية · الإفرادي · الإجمالي) تُحرَّر في مكانها:
/// لا نافذة تُفتَح لتعديل سعرٍ ولا حوار للكمية. فاتورةُ صيدليةٍ تُعدَّل خمس
/// مرّات قبل أن تُحفَظ، وكلّ نافذةٍ كانت تكلّف نقرتين وفقدانَ سياق السطر.
///
/// العرض ثابتٌ يُمرّره الأب (نتيجةَ سحب المقبض)، فالأعمدة تعرف عرضها ولا
/// تتفاوض عليه مع الجدول.
class PosInvoicePanel extends StatelessWidget {
  const PosInvoicePanel({
    required this.lines,
    required this.currencyCode,
    required this.submitting,
    required this.onQuantityChanged,
    required this.onPriceChanged,
    required this.onStep,
    required this.onRemove,
    required this.onLineDiscount,
    required this.onPickBatch,
    required this.invoiceDiscount,
    required this.discountController,
    required this.onInvoiceDiscountChanged,
    required this.onSave,
    super.key,
  });

  final List<PosLine> lines;
  final String currencyCode;
  final bool submitting;

  /// تحريرٌ بلوحة المفاتيح — النصّ كما كُتب، والأب يُحلّله.
  final void Function(PosLine line, String raw) onQuantityChanged;
  final void Function(PosLine line, String raw) onPriceChanged;

  /// زرّا −/+ — الأب يضبط القيمة ويُزامن نصّ الحقل.
  final void Function(PosLine line, double delta) onStep;

  final ValueChanged<PosLine> onRemove;

  /// «خصم على السطر» من قائمة الثلاث نقاط — الأب يفتح الحوار ويحفظ النتيجة.
  final ValueChanged<PosLine> onLineDiscount;

  /// «اختيار الدفعة» — يفتح منتقي تواريخ الصلاحية المتاحة.
  final ValueChanged<PosLine> onPickBatch;

  /// خصم على مستوى الفاتورة كلّها (أسفل الملخّص).
  final double invoiceDiscount;
  final TextEditingController discountController;
  final ValueChanged<String> onInvoiceDiscountChanged;

  final VoidCallback? onSave;

  /// مجموع الأسطر **بعد** خصومات الأسطر، قبل خصم الفاتورة.
  double get _total => lines.fold(0.0, (sum, l) => sum + l.total);

  double get _itemCount => lines.fold(0.0, (sum, l) => sum + l.quantity);

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return ColoredBox(
      color: pos.invoiceSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Header(),
          Expanded(
            child: lines.isEmpty
                ? const _EmptyInvoice()
                : ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: lines.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: pos.hairline),
                    itemBuilder: (_, i) => _LineRow(
                      line: lines[i],
                      currencyCode: currencyCode,
                      onQuantityChanged: onQuantityChanged,
                      onPriceChanged: onPriceChanged,
                      onStep: onStep,
                      onRemove: onRemove,
                      onLineDiscount: onLineDiscount,
                      onPickBatch: onPickBatch,
                    ),
                  ),
          ),
          Divider(height: 1, color: pos.hairline),
          _Summary(
            itemCount: _itemCount,
            total: _total,
            invoiceDiscount: invoiceDiscount,
            discountController: discountController,
            onDiscountChanged: onInvoiceDiscountChanged,
            currencyCode: currencyCode,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppPosSizes.invoicePadding,
              0,
              AppPosSizes.invoicePadding,
              AppPosSizes.invoicePadding,
            ),
            child: SizedBox(
              height: AppSizes.buttonHeight,
              child: FilledButton.icon(
                onPressed: submitting ? null : onSave,
                icon: submitting
                    ? const SizedBox(
                        width: AppSizes.iconSm,
                        height: AppSizes.iconSm,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(
                  submitting ? 'جارٍ الحفظ…' : 'حفظ الفاتورة',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── رأس الجدول ───────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return Container(
      height: AppPosSizes.tableHeaderHeight,
      padding: const EdgeInsets.symmetric(
        horizontal: AppPosSizes.invoicePadding,
      ),
      decoration: BoxDecoration(
        color: pos.tableHeaderBackground,
        border: Border(bottom: pos.hairlineSide),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(AppStrings.medicineName, style: pos.columnHeader),
          ),
          const SizedBox(width: AppPosSizes.columnGap),
          const _HeaderCell(
            AppStrings.qtyLabel,
            // عرض خليّة الكمية = زرّان + الحقل + فاصلاهما.
            width:
                AppPosSizes.stepperButton * 2 +
                AppPosSizes.qtyFieldWidth +
                AppSpacing.xs * 2,
          ),
          const SizedBox(width: AppPosSizes.columnGap),
          const _HeaderCell(
            AppStrings.unitPriceColumn,
            width: AppPosSizes.inlineFieldWidth,
          ),
          const SizedBox(width: AppPosSizes.columnGap),
          const _HeaderCell(
            AppStrings.subtotalColumn,
            width: AppPosSizes.totalColumnWidth,
          ),
          const SizedBox(width: AppPosSizes.columnGap),
          const SizedBox(width: AppPosSizes.lineMenuButton),
        ],
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.label, {required this.width});

  final String label;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Text(
      label,
      style: context.pos.columnHeader,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

// ── سطر ──────────────────────────────────────────────────────────────────

/// إجراءات قائمة السطر (⋮).
enum _LineAction { batch, discount, remove }

class _LineRow extends StatefulWidget {
  const _LineRow({
    required this.line,
    required this.currencyCode,
    required this.onQuantityChanged,
    required this.onPriceChanged,
    required this.onStep,
    required this.onRemove,
    required this.onLineDiscount,
    required this.onPickBatch,
  });

  final PosLine line;
  final String currencyCode;
  final void Function(PosLine, String) onQuantityChanged;
  final void Function(PosLine, String) onPriceChanged;
  final void Function(PosLine, double) onStep;
  final ValueChanged<PosLine> onRemove;
  final ValueChanged<PosLine> onLineDiscount;
  final ValueChanged<PosLine> onPickBatch;

  @override
  State<_LineRow> createState() => _LineRowState();
}

class _LineRowState extends State<_LineRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final line = widget.line;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        height: AppPosSizes.lineRowHeight,
        padding: const EdgeInsets.symmetric(
          horizontal: AppPosSizes.invoicePadding,
        ),
        color: _hovered ? pos.rowHoverColor : null,
        child: Row(
          children: [
            // المادة — الاسم فوق الوحدة.
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.medicine.displayName,
                    style: pos.lineTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          line.unit.unitName,
                          style: pos.lineSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // الخصم يُعلَن تحت الاسم لا يُخبَّأ في القائمة: سطرٌ
                      // إجماليُّه أقلّ من سعره×كميته بلا سببٍ ظاهر يُقرأ
                      // كخطأ حساب، فيُراجَع مرّةً بعد مرّة.
                      // تاريخ الصلاحية بجانب الوحدة ويُنقَر لتغييره: الدفعة
                      // تُختار افتراضياً (الأقرب انتهاءً)، وإظهارُها هنا يجعل
                      // الاختيار مرئياً بلا فتح نافذة — ومَن أراد غيرها نقرها.
                      if (line.selectedBatch != null) ...[
                        AppSpacing.gapXs,
                        _ExpiryChip(
                          batch: line.selectedBatch!,
                          onTap: () => widget.onPickBatch(line),
                        ),
                      ],
                      if (line.discount > 0) ...[
                        AppSpacing.gapXs,
                        Text(
                          '− ${Formatters.money(line.discount, widget.currencyCode)}',
                          style: pos.lineDiscount,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppPosSizes.columnGap),

            // الكمية — زرّان حول حقلٍ قابل للكتابة.
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PosStepperButton(
                  icon: Icons.remove,
                  tooltip: 'إنقاص',
                  onPressed: () => widget.onStep(line, -1),
                ),
                AppSpacing.gapXs,
                PosInlineField(
                  controller: line.qtyController,
                  width: AppPosSizes.qtyFieldWidth,
                  onChanged: (v) => widget.onQuantityChanged(line, v),
                ),
                AppSpacing.gapXs,
                PosStepperButton(
                  icon: Icons.add,
                  tooltip: 'زيادة',
                  onPressed: () => widget.onStep(line, 1),
                ),
              ],
            ),
            const SizedBox(width: AppPosSizes.columnGap),

            // الإفرادي — قابل للتعديل يدوياً.
            PosInlineField(
              controller: line.priceController,
              width: AppPosSizes.inlineFieldWidth,
              onChanged: (v) => widget.onPriceChanged(line, v),
            ),
            const SizedBox(width: AppPosSizes.columnGap),

            // الإجمالي — محسوب، لا يُحرَّر.
            SizedBox(
              width: AppPosSizes.totalColumnWidth,
              child: Text(
                // بلا رمز عملة: عملةُ الفاتورة واحدة ومكتوبةٌ في الملخّص،
                // وتكرارُها في كل سطر كان يقتطع عرضاً ويقصّ الرقم نفسه.
                Formatters.number(line.total),
                style: pos.lineValue,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppPosSizes.columnGap),

            // قائمة السطر — خصمه وحذفه. زرٌّ واحد بدل أيقونتين: الصفّ
            // مزدحم بأربعة أعمدة، وكل أيقونةٍ إضافية فيه تُزاحم الاسم.
            SizedBox(
              width: AppPosSizes.lineMenuButton,
              child: PopupMenuButton<_LineAction>(
                tooltip: 'خيارات السطر',
                icon: const Icon(Icons.more_vert),
                iconSize: AppSizes.iconSm,
                padding: EdgeInsets.zero,
                position: PopupMenuPosition.under,
                onSelected: (action) {
                  switch (action) {
                    case _LineAction.batch:
                      widget.onPickBatch(line);
                    case _LineAction.discount:
                      widget.onLineDiscount(line);
                    case _LineAction.remove:
                      widget.onRemove(line);
                  }
                },
                // صفوفٌ بسيطة لا `ListTile`: الأخير يتجاوز ارتفاع
                // `PopupMenuItem` (٤٨) بحشوته الخاصة، فيُرسَم نصّه **خارج**
                // منطقة النقر — يُرى البند ولا يستجيب لضغطةٍ عليه.
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: _LineAction.batch,
                    child: _MenuRow(
                      icon: Icons.event_outlined,
                      label: 'اختيار الدفعة',
                    ),
                  ),
                  PopupMenuItem(
                    value: _LineAction.discount,
                    child: _MenuRow(
                      icon: Icons.local_offer_outlined,
                      label: line.discount > 0
                          ? 'تعديل خصم السطر'
                          : 'خصم على السطر',
                    ),
                  ),
                  PopupMenuItem(
                    value: _LineAction.remove,
                    child: _MenuRow(
                      icon: Icons.delete_outline,
                      label: AppStrings.delete,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── الفاتورة الفارغة ─────────────────────────────────────────────────────

class _EmptyInvoice extends StatelessWidget {
  const _EmptyInvoice();

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.receipt_long_outlined, size: 48, color: pos.hairline),
          AppSpacing.vSm,
          Text('انقر دواءً لإضافته', style: pos.lineSubtitle),
        ],
      ),
    );
  }
}

// ── الملخّص ──────────────────────────────────────────────────────────────

class _Summary extends StatelessWidget {
  const _Summary({
    required this.itemCount,
    required this.total,
    required this.invoiceDiscount,
    required this.discountController,
    required this.onDiscountChanged,
    required this.currencyCode,
  });

  final double itemCount;

  /// مجموع الأسطر بعد خصوماتها، قبل خصم الفاتورة.
  final double total;

  final double invoiceDiscount;
  final TextEditingController discountController;
  final ValueChanged<String> onDiscountChanged;
  final String currencyCode;

  /// الصافي لا يهبط دون الصفر: خصمٌ يفوق الإجمالي يُقرأ كمبلغٍ مستحقٍّ
  /// للزبون، وهو ما لا تعنيه فاتورة بيع.
  double get _net {
    final net = total - invoiceDiscount;
    return net < 0 ? 0 : net;
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppPosSizes.invoicePadding,
        AppSpacing.sm,
        AppPosSizes.invoicePadding,
        AppSpacing.sm,
      ),
      child: Column(
        children: [
          _row(context, label: 'عدد الأقلام', value: Formatters.qty(itemCount)),
          _row(
            context,
            label: 'المبلغ الإجمالي',
            value: Formatters.money(total, currencyCode),
          ),
          // خصم الفاتورة — حقلٌ في مكانه لا نافذة: هو آخر ما يُكتب قبل
          // الحفظ، وفتحُ نافذةٍ له كان يقطع تسلسل الإغلاق.
          SizedBox(
            height: AppPosSizes.summaryRowHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'خصم الفاتورة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: invoiceDiscount > 0
                        ? pos.summaryLabel?.copyWith(color: pos.discountColor)
                        : pos.summaryLabel,
                  ),
                ),
                PosInlineField(
                  controller: discountController,
                  width: AppPosSizes.inlineFieldWidth + AppSpacing.lg,
                  textAlign: TextAlign.end,
                  onChanged: onDiscountChanged,
                ),
              ],
            ),
          ),
          Divider(height: AppSpacing.md, color: pos.hairline),
          _row(
            context,
            label: 'المبلغ الصافي',
            value: Formatters.money(_net, currencyCode),
            emphasized: true,
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required String label,
    required String value,
    bool emphasized = false,
  }) {
    final pos = context.pos;
    return SizedBox(
      height: AppPosSizes.summaryRowHeight,
      // التسمية تُختصَر والمبلغ يتصاغر: لوحةٌ ضيّقة أو مبلغٌ بعشرة أرقام لا
      // يدفعان السطر خارج حدوده، والمبلغ لا يُقطَع أبداً.
      child: Row(
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: emphasized ? pos.netTotalLabel : pos.summaryLabel,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: emphasized ? pos.netTotalValue : pos.summaryValue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// تاريخ صلاحية الدفعة المختارة — شارةٌ صغيرة تُنقَر فتفتح المنتقي.
///
/// اللون يحمل العجلة: ما انقضى أحمر، وما يوشك (٩٠ يوماً فأقلّ) تحذيريّ،
/// وما يسع وقته ثانويّ هادئ. ودفعةٌ بلا تاريخ تُقال صراحةً لا تُترك فارغة
/// — الفراغ يُقرأ «لم يُحمَّل بعد» لا «لا تاريخ لها».
class _ExpiryChip extends StatelessWidget {
  const _ExpiryChip({required this.batch, required this.onTap});

  final MedicineBatch batch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;
    final days = batchDaysLeft(batch);

    final Color color;
    if (batch.expiryDate == null) {
      color = semantic.textSecondary;
    } else if (days != null && days < 0) {
      color = theme.colorScheme.error;
    } else if (days != null && days <= 90) {
      color = semantic.warning;
    } else {
      color = semantic.textSecondary;
    }

    return Tooltip(
      message: 'الدفعة — انقر للتغيير',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: AppRadius.brXs,
            ),
            child: Text(
              batch.expiryDate == null
                  ? 'بلا صلاحية'
                  : Formatters.expiry(batch.expiryDate!),
              style: theme.textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
            ),
          ),
        ),
      ),
    );
  }
}

/// بندُ قائمةٍ بسيط — أيقونةٌ ونصّ في صفٍّ واحد.
///
/// يحلّ محلّ `ListTile`: ارتفاع `PopupMenuItem` ٤٨ بكسلاً، و`ListTile` يطلب
/// أكثر بحشوته الخاصّة فيفيض عنه — فيُرسَم النصّ خارج منطقة النقر ويبدو
/// البندُ معطَّلاً وهو ليس كذلك.
class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppSizes.iconSm, color: color),
        AppSpacing.hSm,
        Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: color)),
      ],
    );
  }
}
