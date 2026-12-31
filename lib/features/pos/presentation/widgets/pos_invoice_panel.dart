import 'package:flutter/material.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/money/money_precision.dart';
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
/// **الشاشة ثلاث طبقات لا طبقة**: رأسُ الجدول والملخّص على أرضيةٍ رمادية
/// خافتة، والأسطرُ بينهما على الأبيض. فيُقرأ ما هو «بيانات» وما هو «إطار»
/// بلمحة، بلا خطوطٍ ثقيلة تقطع اللوحة.
///
/// **زرّ الحفظ مثبَّتٌ في الأسفل** خارج قائمة الأسطر: فاتورةٌ بعشرين سطراً
/// كانت تدفعه خارج الشاشة لو كان في القائمة، فيُمرَّر إليه في كل بيعة.
///
/// العرض ثابتٌ يُمرّره الأب (نتيجةَ سحب المقبض)، فالأعمدة تعرف عرضها ولا
/// تتفاوض عليه مع الجدول. ودون [AppPosSizes.invoiceCompactWidth] تنزوي
/// اللوحة إلى وضعٍ مضغوط — انظر [_compactAt].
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
    required this.paymentMethod,
    required this.onPaymentMethodChanged,
    required this.onSave,
    this.onSaveAndPrint,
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

  /// «حفظ وطباعة» — يحفظ ثم يطبع مباشرةً بطريقة الدفع المختارة.
  final VoidCallback? onSaveAndPrint;

  final PaymentMethod paymentMethod;
  final ValueChanged<PaymentMethod> onPaymentMethodChanged;

  /// مجموع الأسطر **بعد** خصومات الأسطر، قبل خصم الفاتورة.
  double get _total => lines.fold(0.0, (sum, l) => sum + l.total);

  double get _itemCount => lines.fold(0.0, (sum, l) => sum + l.quantity);

  /// هل تضيق اللوحة عن عرضها الكامل؟
  ///
  /// فوق الحدّ: زرُّ حذفٍ مستقلّ وعدّادٌ مريح. وتحته: يُطوى الحذف في قائمة
  /// «⋮» (حيث هو موجودٌ أصلاً) ويضيق العدّاد — فلا تختفي وظيفةٌ ولا يُقصّ
  /// اسمُ دواء. والقرارُ من عرض اللوحة لا من عرض النافذة: المقبض يُضيّقها
  /// في نافذةٍ عريضة أيضاً.
  static bool _compactAt(double width) =>
      width < AppPosSizes.invoiceCompactWidth;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return ColoredBox(
      color: pos.invoiceSurface,
      child: LayoutBuilder(
        builder: (context, box) {
          final compact = _compactAt(box.maxWidth);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(compact: compact),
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
                          compact: compact,
                          onQuantityChanged: onQuantityChanged,
                          onPriceChanged: onPriceChanged,
                          onStep: onStep,
                          onRemove: onRemove,
                          onLineDiscount: onLineDiscount,
                          onPickBatch: onPickBatch,
                        ),
                      ),
              ),
              // الملخّص والحفظ كتلةٌ واحدة مثبَّتة: هما ما يُختَم به البيع،
              // فيبقيان في مكانٍ واحد لا يتحرّك مهما طالت الفاتورة.
              _Footer(
                itemCount: _itemCount,
                total: _total,
                invoiceDiscount: invoiceDiscount,
                discountController: discountController,
                onDiscountChanged: onInvoiceDiscountChanged,
                currencyCode: currencyCode,
                paymentMethod: paymentMethod,
                onPaymentMethodChanged: onPaymentMethodChanged,
                submitting: submitting,
                onSave: onSave,
                onSaveAndPrint: onSaveAndPrint,
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── قياسات الأعمدة ───────────────────────────────────────────────────────

/// عرضُ خليّة الكمية = زرّان + الحقل + فاصلاهما.
///
/// دالّةٌ واحدة يقرؤها الرأسُ والسطر معاً: لو حسب كلٌّ منهما عرضَه بنفسه،
/// انزاح رأسُ عمودٍ عن عموده بأربعة بكسلات في الوضع المضغوط وحده — وهو
/// أسوأ من انزياحٍ ظاهرٍ في الحالتين، لأنه لا يُلاحَظ حتى تُصغَّر النافذة.
double _stepperCellWidth(bool compact) {
  final button = compact
      ? AppPosSizes.stepperButtonCompact
      : AppPosSizes.stepperButton;
  return button * 2 + AppPosSizes.qtyFieldWidth + AppSpacing.xs * 2;
}

/// عرضُ ذيل السطر — قائمةُ «⋮»، ومعها زرُّ الحذف في الوضع الكامل.
double _trailingWidth(bool compact) => compact
    ? AppPosSizes.lineMenuButton
    : AppPosSizes.lineDeleteButton + AppSpacing.xs + AppPosSizes.lineMenuButton;

// ── رأس الجدول ───────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.compact});

  final bool compact;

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
          _HeaderCell(AppStrings.qtyLabel, width: _stepperCellWidth(compact)),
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
          SizedBox(width: _trailingWidth(compact)),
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
    required this.compact,
    required this.onQuantityChanged,
    required this.onPriceChanged,
    required this.onStep,
    required this.onRemove,
    required this.onLineDiscount,
    required this.onPickBatch,
  });

  final PosLine line;
  final String currencyCode;
  final bool compact;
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
    final stepper = widget.compact
        ? AppPosSizes.stepperButtonCompact
        : AppPosSizes.stepperButton;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      // **النقرةُ اليمنى بدل أيقونة «⋮» في كلّ سطر.** الأيقونةُ كانت ثالثَ
      // زرٍّ في ذيل السطر وتتكرّر بتكرار الأسطر، وما تحتها ثلاثةُ أفعالٍ
      // لاثنين منها منفذٌ ظاهر أصلاً: الحذفُ زرُّه، والدفعةُ شارةُ صلاحيتها.
      // فبقي الخصمُ وحده، وله الآن منفذان: رقمُه يُنقَر حين يكون، والقائمةُ
      // بالنقرة اليمنى حين لا يكون.
      child: GestureDetector(
        onSecondaryTapDown: (d) => _openMenu(context, d.globalPosition),
        onLongPressStart: (d) => _openMenu(context, d.globalPosition),
        child: Container(
          height: AppPosSizes.lineRowHeight,
          padding: const EdgeInsets.symmetric(
            horizontal: AppPosSizes.invoicePadding,
          ),
          color: _hovered ? pos.rowHoverColor : null,
          child: Row(
            children: [
              // المادة — الاسم فوق تفاصيله.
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
                    AppSpacing.gapXs,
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
                          // الرقمُ نفسُه هو زرُّ تعديله.
                          InkWell(
                            onTap: () => widget.onLineDiscount(line),
                            child: Text(
                              '− ${Formatters.money(line.discount, widget.currencyCode)}',
                              style: pos.lineDiscount,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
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
                    size: stepper,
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
                    size: stepper,
                    onPressed: () => widget.onStep(line, 1),
                  ),
                ],
              ),
              const SizedBox(width: AppPosSizes.columnGap),

              // الإفرادي — قابل للتعديل يدوياً، بدقّة عملة الفاتورة: لا
              // فاصلةَ عشرية أصلاً في عملةٍ لا تُكسَر.
              PosInlineField(
                controller: line.priceController,
                width: AppPosSizes.inlineFieldWidth,
                extraFormatters: MoneyPrecision.inputFormatters(
                  widget.currencyCode,
                ),
                onChanged: (v) => widget.onPriceChanged(line, v),
              ),
              const SizedBox(width: AppPosSizes.columnGap),

              // الإجمالي — محسوب، لا يُحرَّر.
              SizedBox(
                width: AppPosSizes.totalColumnWidth,
                // يتصاغر ولا يُقصّ: إجماليُّ سطرٍ مقطوعُ الخانات («…414.88»)
                // يُراجَع مرّتين ولا يُقرأ مرّة.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    // بلا رمز عملة: عملةُ الفاتورة واحدة ومكتوبةٌ في الملخّص،
                    // وتكرارُها في كل سطر كان يقتطع عرضاً ويقصّ الرقم نفسه.
                    Formatters.number(line.total),
                    style: pos.lineValue,
                    maxLines: 1,
                  ),
                ),
              ),
              const SizedBox(width: AppPosSizes.columnGap),

              // الذيل — زرُّ الحذف وحده. وهو ظاهرٌ في الوضع المضغوط أيضاً:
              // كان يُترك فيه للقائمة، وقد ذهبت.
              _DeleteButton(onPressed: () => widget.onRemove(line)),
            ],
          ),
        ),
      ),
    );
  }

  /// أفعالُ السطر حيث نُقر: الدفعةُ والخصمُ والحذف.
  Future<void> _openMenu(BuildContext context, Offset at) async {
    final line = widget.line;
    final pos = context.pos;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final action = await showMenu<_LineAction>(
      context: context,
      position: RelativeRect.fromRect(
        at & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        const PopupMenuItem(
          value: _LineAction.batch,
          child: _MenuRow(icon: Icons.event_outlined, label: 'اختيار الدفعة'),
        ),
        PopupMenuItem(
          value: _LineAction.discount,
          child: _MenuRow(
            icon: Icons.local_offer_outlined,
            label: line.discount > 0 ? 'تعديل خصم السطر' : 'خصم على السطر',
          ),
        ),
        PopupMenuItem(
          value: _LineAction.remove,
          child: _MenuRow(
            icon: Icons.delete_outline,
            label: AppStrings.delete,
            color: pos.dangerColor,
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _LineAction.batch:
        widget.onPickBatch(line);
      case _LineAction.discount:
        widget.onLineDiscount(line);
      case _LineAction.remove:
        widget.onRemove(line);
    }
  }
}

/// زرّ حذف السطر — **ظاهرٌ بذاته**.
///
/// كان الحذف بنداً ثالثاً في قائمة «⋮»: نقرةٌ لفتح القائمة وأخرى للبند، في
/// أكثر ما يُفعَل بسطرٍ بعد تعديل كميّته. وهو هنا بلونه الأحمر المخفَّف —
/// يُرى ولا يصرخ — ويبقى في القائمة أيضاً فلا يفقده مَن تعوّده هناك.
class _DeleteButton extends StatefulWidget {
  const _DeleteButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_DeleteButton> createState() => _DeleteButtonState();
}

class _DeleteButtonState extends State<_DeleteButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return Tooltip(
      message: AppStrings.delete,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: PosMotion.control,
            curve: PosMotion.curve,
            width: AppPosSizes.lineDeleteButton,
            height: AppPosSizes.lineDeleteButton,
            decoration: pos.deleteButtonDecoration(hovered: _hovered),
            child: Icon(
              Icons.delete_outline,
              size: AppSizes.iconXs,
              color: pos.dangerColor,
            ),
          ),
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
      // **حشوةٌ لا تفيض.** اللوحةُ بترويستها وختمها تأكلان ارتفاعَ نافذةٍ
      // صغيرة، فلا يبقى للفراغ إلا عشراتُ البكسلات — والدائرةُ وحدها سبعون.
      // فتُنزَع حين لا تَسَعها المساحة ويبقى النصّ: هو الرسالةُ، وهي زينتُها.
      child: LayoutBuilder(
        builder: (context, box) {
          final roomForIcon = box.maxHeight >= AppSizes.iconLg * 2.2 + 40;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (roomForIcon) ...[
                Container(
                  width: AppSizes.iconLg * 2.2,
                  height: AppSizes.iconLg * 2.2,
                  decoration: BoxDecoration(
                    color: pos.invoiceMuted,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.receipt_long_outlined,
                    size: AppSizes.iconLg,
                    color: pos.textMuted,
                  ),
                ),
                AppSpacing.vMd,
              ],
              Text('انقر دواءً لإضافته', style: pos.summaryLabel),
            ],
          );
        },
      ),
    );
  }
}

// ── الملخّص وزرّ الحفظ ───────────────────────────────────────────────────

/// كتلةُ الختم المثبَّتة أسفل اللوحة: الملخّص ثمّ زرّ الحفظ.
///
/// الاثنان معاً على أرضيةٍ واحدة خافتة لأنهما شيءٌ واحد في ذهن مَن يُغلق
/// البيع: يقرأ الصافي ثمّ يضغط. وفصلُهما بلونين كان يُقرأ خطوتين.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.itemCount,
    required this.total,
    required this.invoiceDiscount,
    required this.discountController,
    required this.onDiscountChanged,
    required this.currencyCode,
    required this.paymentMethod,
    required this.onPaymentMethodChanged,
    required this.submitting,
    required this.onSave,
    required this.onSaveAndPrint,
  });

  final PaymentMethod paymentMethod;
  final ValueChanged<PaymentMethod> onPaymentMethodChanged;

  final double itemCount;

  /// مجموع الأسطر بعد خصوماتها، قبل خصم الفاتورة.
  final double total;

  final double invoiceDiscount;
  final TextEditingController discountController;
  final ValueChanged<String> onDiscountChanged;
  final String currencyCode;
  final bool submitting;
  final VoidCallback? onSave;
  final VoidCallback? onSaveAndPrint;

  /// الصافي لا يهبط دون الصفر: خصمٌ يفوق الإجمالي يُقرأ كمبلغٍ مستحقٍّ
  /// للزبون، وهو ما لا تعنيه فاتورة بيع.
  double get _net {
    final net = total - invoiceDiscount;
    return net < 0 ? 0 : net;
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return Container(
      decoration: pos.summaryDecoration,
      padding: const EdgeInsets.fromLTRB(
        AppPosSizes.invoicePadding,
        AppSpacing.sm,
        AppPosSizes.invoicePadding,
        AppSpacing.md,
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
          SizedBox(
            height: AppPosSizes.summaryRowHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    AppStrings.paymentMethod,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: pos.summaryLabel,
                  ),
                ),
                Flexible(
                  child: _PaymentMethodMenu(
                    value: paymentMethod,
                    onChanged: submitting ? null : onPaymentMethodChanged,
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.vSm,
          // الصافي في صندوقه الأخضر — الرقم الوحيد الذي يُقرأ من بعيد،
          // ويُقارَن بما في يد الزبون. وسطرٌ عادي بخطٍّ أثقل كان يذوب في
          // السطرين فوقه.
          Container(
            decoration: pos.netTotalDecoration,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'المبلغ الصافي',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: pos.netTotalLabel,
                  ),
                ),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: AppSpacing.sm,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        Formatters.money(_net, currencyCode),
                        style: pos.netTotalValue,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.vMd,
          // الزرّ بعرض نصّه لا بعرض اللوحة، وعلى آخر السطر (يسارِه في
          // العربية): عرضُه الكامل كان جداراً أخضر يملأ أسفل اللوحة فيزاحم
          // الصافيَ على النظر — وهو الرقم الذي جاء الكاشير يقرؤه. وموضعُه
          // في الآخر يضعه تحت المبالغ مباشرةً، فتنتهي العينُ عند الصافي
          // وتجد الزرَّ حيث وقفت.
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onSaveAndPrint != null) ...[
                    OutlinedButton.icon(
                      onPressed: submitting ? null : onSaveAndPrint,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, AppSizes.buttonHeight),
                        foregroundColor: pos.primary,
                        side: BorderSide(color: pos.primary),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                      ),
                      icon: const Icon(Icons.print_outlined),
                      label: const Text(
                        'حفظ وطباعة',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    AppSpacing.hSm,
                  ],
                  FilledButton.icon(
                    onPressed: submitting ? null : onSave,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, AppSizes.buttonHeight),
                      backgroundColor: pos.primary,
                      foregroundColor: pos.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                    ),
                    icon: submitting
                        ? SizedBox(
                            width: AppSizes.iconSm,
                            height: AppSizes.iconSm,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: pos.onPrimary,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline),
                    label: Text(
                      submitting ? 'جارٍ الحفظ…' : 'حفظ الفاتورة',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final pos = context.pos;
    // التسمية في أوّل السطر والمبلغ في آخره. كانا `Flexible` و`Expanded`
    // بوزنٍ واحد، فيقتطع الثاني نصفَ السطر لنفسه ثمّ يُحاذي المبلغ إلى نهاية
    // **نصفه** — فيقف الرقم في وسط السطر لا على حافّته، ولا يتحاذى مع حقل
    // الخصم تحته ولا مع الصافي. و`spaceBetween` يدفع الفائض بين الطرفين
    // فيلتصق كلٌّ بحافّته مهما اتّسعت اللوحة.
    return SizedBox(
      height: AppPosSizes.summaryRowHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: pos.summaryLabel,
            ),
          ),
          // التسمية تُختصَر والمبلغ يتصاغر: لوحةٌ ضيّقة أو مبلغٌ بعشرة أرقام
          // لا يدفعان السطر خارج حدوده، والمبلغ لا يُقطَع أبداً.
          Flexible(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: pos.summaryValue),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// طريقة الدفع في سطرها من الملخّص — نقرةٌ تفتح القائمة.
class _PaymentMethodMenu extends StatelessWidget {
  const _PaymentMethodMenu({required this.value, required this.onChanged});

  final PaymentMethod value;

  /// `null` أثناء الحفظ — فلا تتبدّل الطريقة وفاتورتُها في الطريق.
  final ValueChanged<PaymentMethod>? onChanged;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    // غيرُ النقدي مُلوَّن: الآجل يُسجَّل ديناً، فيُرى قبل الضغط على «حفظ».
    final color = value == PaymentMethod.cash ? null : pos.primary;
    return PopupMenuButton<PaymentMethod>(
      tooltip: AppStrings.paymentMethod,
      enabled: onChanged != null,
      initialValue: value,
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final m in PaymentMethod.values)
          PopupMenuItem(value: m, child: Text(m.label)),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              value.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: pos.summaryValue?.copyWith(color: color),
            ),
          ),
          Icon(
            Icons.arrow_drop_down,
            size: AppSizes.iconSm,
            color: color ?? pos.textMuted,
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
    final pos = context.pos;
    final days = batchDaysLeft(batch);

    final Color color;
    if (batch.expiryDate == null) {
      color = pos.textMuted;
    } else if (days != null && days < 0) {
      color = pos.dangerColor;
    } else if (days != null && days <= 90) {
      color = pos.warningColor;
    } else {
      color = pos.textMuted;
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
