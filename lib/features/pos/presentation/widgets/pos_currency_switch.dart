import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/widgets/currency_picker_field.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// مبدّل عملة الفاتورة — **خانةٌ لكل عملة، والتبديل نقرةٌ واحدة**.
///
/// كان حقلاً منسدلاً يُظهر «SYP — لير…» مقصوصاً ويكلّف ثلاث نقرات (افتح
/// النافذة، ابحث، اختر) لتبديلٍ بين عملتين أو ثلاث. والصيدلية تُسعّر بعملتين
/// في اليوم مرّاتٍ كثيرة — زبونٌ يدفع بالدولار وآخر بالليرة — فكلّ نقرةٍ
/// زائدة هنا تُضرَب في عدد فواتير اليوم.
///
/// **ينقلب إلى زرٍّ عند الضيق**: إن لم يسع العرضُ خانةً لكل عملة
/// ([AppPosSizes.currencySegmentMinWidth])، صار زرّاً واحداً يحمل العملة
/// المفتوحة ويفتح قائمة البحث نفسها ([showCurrencyPicker]) — فالعملات
/// العشرون لا تُعرَض خاناتٍ مقصوصة، ولا تختفي الوظيفة في أي عرض.
///
/// التصفية يملكها الأب: ما يصل إلى هنا عملاتٌ يصحّ التحويل إليها.
class PosCurrencySwitch extends StatelessWidget {
  const PosCurrencySwitch({
    required this.currencies,
    required this.selectedId,
    required this.onSelected,
    super.key,
  });

  final List<Currency> currencies;

  /// `null` تعني العملة الأساسية — الأب يُمرّر معرّفها صراحةً.
  final String? selectedId;

  final ValueChanged<Currency> onSelected;

  Currency? get _selected =>
      currencies.where((c) => c.id == selectedId).firstOrNull;

  @override
  Widget build(BuildContext context) {
    if (currencies.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: AppPosSizes.currencySwitchHeight,
      child: LayoutBuilder(
        builder: (context, box) {
          final fits =
              box.maxWidth >=
              currencies.length * AppPosSizes.currencySegmentMinWidth;
          return fits
              ? _Segmented(
                  currencies: currencies,
                  selectedId: selectedId,
                  onSelected: onSelected,
                )
              : _PickerButton(
                  currencies: currencies,
                  selected: _selected,
                  onSelected: onSelected,
                );
        },
      ),
    );
  }
}

/// خانةٌ لكل عملة في مسارٍ واحد.
class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.currencies,
    required this.selectedId,
    required this.onSelected,
  });

  final List<Currency> currencies;
  final String? selectedId;
  final ValueChanged<Currency> onSelected;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: pos.segmentedTrack,
      child: Row(
        children: [
          for (final c in currencies)
            Expanded(
              child: _Segment(
                currency: c,
                selected: c.id == selectedId,
                // نقرةٌ على المفتوحة أصلاً لا تفعل شيئاً: إعادةُ الاختيار
                // تُعيد تسعير الأسطر كلّها وتمحو أي سعرٍ عُدِّل يدوياً.
                onTap: c.id == selectedId ? null : () => onSelected(c),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatefulWidget {
  const _Segment({
    required this.currency,
    required this.selected,
    required this.onTap,
  });

  final Currency currency;
  final bool selected;
  final VoidCallback? onTap;

  @override
  State<_Segment> createState() => _SegmentState();
}

class _SegmentState extends State<_Segment> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final c = widget.currency;
    final hovered = _hovered && !widget.selected;

    return Tooltip(
      message: _rateLabel(c),
      child: MouseRegion(
        cursor: widget.onTap == null
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: PosMotion.control,
            curve: PosMotion.curve,
            alignment: Alignment.center,
            decoration: pos.segmentedItem(
              selected: widget.selected,
              hovered: hovered,
            ),
            child: AnimatedDefaultTextStyle(
              duration: PosMotion.control,
              curve: PosMotion.curve,
              style:
                  pos.segmentLabel(
                    selected: widget.selected,
                    hovered: hovered,
                  ) ??
                  const TextStyle(),
              // الرمز وحده لا الاسم: «SYP» يُعرَف بلمحة و«ليرة سورية» تُقصّ
              // في خانةٍ عرضها ٤٦.
              child: Text(c.code, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
      ),
    );
  }

  /// سعر الصرف في التلميح — هو ما يُراجَع قبل التبديل لا اسمُ العملة.
  String _rateLabel(Currency c) {
    if (c.isBaseCurrency) return '${c.name} — العملة الأساسية';
    if (c.exchangeRate <= 0) return c.name;
    return '${c.name} — ${Formatters.number(c.exchangeRate)}';
  }
}

/// زرُّ العملة المفتوحة — يفتح قائمة البحث حين تضيق الخانات.
class _PickerButton extends StatefulWidget {
  const _PickerButton({
    required this.currencies,
    required this.selected,
    required this.onSelected,
  });

  final List<Currency> currencies;
  final Currency? selected;
  final ValueChanged<Currency> onSelected;

  @override
  State<_PickerButton> createState() => _PickerButtonState();
}

class _PickerButtonState extends State<_PickerButton> {
  bool _hovered = false;

  Future<void> _pick() async {
    final picked = await showCurrencyPicker(context, widget.currencies);
    if (picked != null) widget.onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final selected = widget.selected;

    return Tooltip(
      message: 'عملة الفاتورة — انقر للتغيير',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: _pick,
          child: AnimatedContainer(
            duration: PosMotion.control,
            curve: PosMotion.curve,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: pos.currencyButton(hovered: _hovered),
            // يملأ عرضه المتاح لا يحتضن نصّه: هو جارُ حقل العميل على خطٍّ
            // واحد، وزرٌّ صغيرٌ عائمٌ بجانب حقلٍ ممتدّ يُقرأ شاردةً في
            // الشريط لا عنصراً فيه.
            child: Row(
              children: [
                Icon(
                  Icons.payments_outlined,
                  size: AppSizes.iconSm,
                  color: pos.primary,
                ),
                AppSpacing.gapSm,
                Expanded(
                  child: Text(
                    selected?.code ?? 'العملة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: pos.segmentLabel(selected: false),
                  ),
                ),
                Icon(
                  Icons.expand_more,
                  size: AppSizes.iconSm,
                  color: pos.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
