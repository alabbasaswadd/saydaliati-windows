import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// كرت دواء في كتالوج نقطة البيع.
///
/// **لا صورة ولا حاجة إليها.** صورةُ علبةٍ لا تُفرّق دواءً عن دواء في
/// صيدلية — العلب كلّها مستطيلاتٌ بيضاء — وما يُفرّق فعلاً هو الشكل
/// الصيدلاني: قرصٌ أم شرابٌ أم حقنة. فمربّعُ الأيقونة يحمله بلونه وأيقونته،
/// ويُقرأ من طرف الشاشة قبل أن تقع العين على حرف.
///
/// أربع معلومات مرتّبة بترتيب القراءة: التصنيف (أيقونة ملوّنة) ← الاسم
/// (عريض، سطران) ← السعر (أخضر) ← المتاح (رقمٌ لونُه حالته). وكلّ خامسةٍ
/// كانت تُبطئ المسح لا تُثريه.
///
/// والنافدُ يُقال بظلٍّ أحمر حول الكرت كلّه — لا بكلمةٍ تُقرأ. الكلمةُ
/// تحتاج أن تقع عليها العين، والظلُّ يُرى في مسح الشبكة بطرفها.
///
/// الكرت كلّه هدفُ نقر: مساحةٌ تُصيبها الفأرة بلا تصويب، وهو ما يُفرّق بين
/// واجهة بيعٍ وواجهة عرض.
///
/// **الأرضية بيضاء موحَّدة في كل الكروت**، والحالةُ في الحدّ لا في الخلفية:
/// ساكنٌ (حدٌّ شعري) · تحت الفأرة (حدٌّ أخضر وظلٌّ يرفعه) · مُختار (حدٌّ
/// أخضر صريح وأرضيةٌ نعناعية وشارةٌ بالكمية). وصبغُ الكروت بألوان شركاتها
/// كان يجعل الشبكة لوحةَ ألوانٍ يصعب مسحُها بحثاً عن اسم.
class PosProductCard extends StatefulWidget {
  const PosProductCard({
    required this.medicine,
    required this.available,
    required this.currencyCode,
    required this.price,
    required this.onInvoiceQuantity,
    required this.onTap,
    this.onAdjust,
    this.onShortage,
    this.lowThreshold = PosStockLevel.lowThreshold,
    super.key,
  });

  final Medicine medicine;

  /// المتاح في المستودع الافتراضي — مجموع دفعات الدواء.
  final double available;

  /// حدُّ «المنخفض» — من إعداد الصيدلية (LowStockThreshold)، لا الرقم
  /// المثبَّت القديم؛ يبقى الافتراضيُّ احتياطَ ما قبل وصول الإعداد.
  final double lowThreshold;

  /// السعر بعملة الفاتورة المختارة (محوَّلاً، لا سعر الوحدة الخام).
  final double price;

  final String currencyCode;

  /// كميّة هذا الدواء على **الفاتورة المفتوحة الآن**، و`null` إن لم يكن
  /// عليها أصلاً.
  ///
  /// هي ما يجعل حالة «مُختار» معلومةً لا زينة: الكاشير يرى بلمحةٍ ما أضافه
  /// وكم، فلا يعود إلى لوحة الفاتورة ليتأكّد، ولا يُضيف الدواء مرّتين.
  ///
  /// والتفريق بين `null` و`0` مقصود: مَن مسح حقلَ الكمية ليكتب غيرها تصير
  /// كميّتُه صفراً للحظة — ولو قيس «مُختار» بالكمية وحدها لومض الكرتُ خارجاً
  /// من حالته وعائداً إليها عند كل تعديل.
  final double? onInvoiceQuantity;

  final VoidCallback? onTap;

  /// تسويةُ مخزون هذا الدواء — زرٌّ في زاوية الكرت العليا.
  ///
  /// الرفُّ أمام الكاشير وهو يبيع، فحين يجد العدّ مخالفاً لما على الشاشة
  /// يُصحّحه من مكانه: لا رحلةَ إلى شاشة المخزون ثمّ عودةٌ إلى الفاتورة.
  final VoidCallback? onAdjust;

  /// «أضف إلى النواقص» — تدوينُ ما طلبه الزبون ولم يوجد، من مكانه.
  final VoidCallback? onShortage;

  @override
  State<PosProductCard> createState() => _PosProductCardState();
}

class _PosProductCardState extends State<PosProductCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final enabled = widget.onTap != null;
    final selected = widget.onInvoiceQuantity != null;
    final level =
        PosStockLevel.of(widget.available, lowThreshold: widget.lowThreshold);
    final form = widget.medicine.dosageForm;
    final accent = PosCategory.colorOf(form);
    final unit =
        widget.medicine.units.where((u) => u.isDefault).firstOrNull ??
        widget.medicine.units.firstOrNull;

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: PosMotion.control,
        curve: PosMotion.curve,
        decoration: pos.cardDecoration(
          hovered: _hovered && enabled,
          selected: selected,
          enabled: enabled,
          outOfStock: level == PosStockLevel.out,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: AppRadius.brMd,
            child: Opacity(
              opacity: enabled ? 1 : 0.55,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // الصفّ العلويّ: التصنيف يمين، وشارةُ «على الفاتورة»
                    // يسار. كان فارغاً والأيقونةُ تحته بعرض ٨٨ — فراغٌ في
                    // الأعلى وازدحامٌ في الأسفل.
                    _TopRow(
                      icon: PosCategory.iconOf(form),
                      accent: accent,
                      label: form.label,
                      selected: selected,
                      onInvoiceQuantity: widget.onInvoiceQuantity,
                      onAdjust: widget.onAdjust,
                      onShortage: widget.onShortage,
                    ),
                    AppSpacing.vSm,
                    Text(
                      widget.medicine.displayName,
                      style: pos.cardTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Spacer(),
                    Divider(height: AppSpacing.md, color: pos.hairline),
                    _BottomRow(
                      price: widget.price,
                      currencyCode: widget.currencyCode,
                      hasPrice: unit != null,
                      level: level,
                      stockLabel: _stockLabel(unit),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// المتاح رقماً دائماً — ولو كان صفراً أو سالباً.
  ///
  /// كان الصفرُ وما دونه يُستبدَل بـ«نفد المخزون»، فيُخفي فرقاً يَعني
  /// الصيدليّ: «٠» جردٌ صحيح، و«‎-٣» بيعٌ بلا رصيد يحتاج تصحيحَ مخزون. وكلمةٌ
  /// واحدة كانت تُسوّي بين الحالتين. والنفادُ نفسُه يقوله ظلُّ الكرت
  /// الأحمر — انظر `PosTheme.cardDecoration`.
  String _stockLabel(MedicineUnit? unit) {
    final unitName = unit?.unitName ?? '';
    final qty = Formatters.qty(widget.available);
    return unitName.isEmpty ? qty : '$qty $unitName';
  }
}

/// أيقونةُ التصنيف واسمُه، وشارةُ الكمية على الفاتورة.
class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.icon,
    required this.accent,
    required this.label,
    required this.selected,
    required this.onInvoiceQuantity,
    this.onAdjust,
    this.onShortage,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final bool selected;
  final double? onInvoiceQuantity;
  final VoidCallback? onAdjust;
  final VoidCallback? onShortage;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Container(
            width: AppPosSizes.productIconBox,
            height: AppPosSizes.productIconBox,
            decoration: pos.cardIconBox(accent, selected: selected),
            child: Icon(icon, size: AppSizes.iconMd, color: accent),
          ),
          AppSpacing.hSm,
          // اسم الشكل الصيدلاني — يشرح لونَ الأيقونة في أول مرّة، ثم يصير
          // اللونُ وحدَه كافياً. يُختصَر بالنقاط ولا يتصاغر: هو أقلُّ ما في
          // الكرت أهميةً (الأيقونة تقوله)، وتصغيرُه إلى حجمٍ لا يُقرأ يُبقي
          // أثراً بصرياً بلا معنى.
          Expanded(
            child: Text(
              label,
              style: pos.cardCategory(accent),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (selected) ...[
            AppSpacing.hSm,
            _OnInvoiceBadge(
              quantity: onInvoiceQuantity,
              // **حصّةُ الشارة ممّا يفضل، لا من عرض الصفّ.** الصفُّ فيه
              // ثوابتُ لا تنضغط (صندوقُ الأيقونة، زرُّ الضبط، الفواصل)،
              // فستّون بالمئة من العرض الكامل تفيض عن كرتٍ ضيّق مهما انكمشت
              // التسمية.
              maxWidth: _badgeCap(
                box.maxWidth -
                    AppPosSizes.productIconBox -
                    AppSpacing.sm * 2 -
                    (onAdjust != null ? AppSizes.iconLg : 0) -
                    (onShortage != null ? AppSizes.iconLg : 0),
                AppPosSizes.cardBadgeMaxWidth,
              ),
            ),
          ],
          if (onShortage != null)
            // تدوينُ النقص من مكان ملاحظته: الزبون سأل ولم يوجد — نقرةٌ
            // تسجّله في دفتر «ما يلزم طلبُه» بلا مغادرة الصندوق.
            SizedBox(
              width: AppSizes.iconLg,
              height: AppSizes.iconLg,
              child: IconButton(
                icon: const Icon(Icons.playlist_add),
                iconSize: AppSizes.iconSm,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                tooltip: 'أضف إلى النواقص',
                color: pos.textMuted,
                onPressed: onShortage,
              ),
            ),
          if (onAdjust != null)
            // زرٌّ صغيرٌ هادئ في الزاوية: لا يُزاحم اسمَ الدواء ولا يُلتقط
            // بالنقر العابر على الكرت (له مساحتُه الخاصة).
            SizedBox(
              width: AppSizes.iconLg,
              height: AppSizes.iconLg,
              child: IconButton(
                icon: const Icon(Icons.tune),
                iconSize: AppSizes.iconSm,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                tooltip: 'تسوية المخزون',
                color: pos.textMuted,
                onPressed: onAdjust,
              ),
            ),
        ],
      ),
    );
  }
}

/// سقفُ عرض شارةٍ داخل صفٍّ — **نسبيٌّ قبل أن يكون ثابتاً**.
///
/// السقف الثابت وحده كان يفيض عن كرتٍ أضيق منه: شبكةُ الكروت تُضيّق الكرت
/// ليقسم عرضَ الصفّ، فيهبط محتواه إلى ١٠٦ بكسلاً في نافذةٍ مصغَّرة — وشارةٌ
/// بسقف ١١٢ تلتهمه كلّه وتترك لجارها عرضاً سالباً.
///
/// فالسقفُ أقلُّ الاثنين: الثابت (في كرتٍ طبيعي) أو ٦٠٪ من الصفّ (في كرتٍ
/// ضيّق) — فيبقى لجارها أربعون بالمئة على الأقلّ مهما ضاق الكرت.
double _badgeCap(double rowWidth, double absolute) {
  final relative = rowWidth * 0.6;
  final cap = relative < absolute ? relative : absolute;
  // **وأرضيةٌ تحت السقف.** الشارةُ نفسُها لها أقلُّ عرضٍ تَسَعه (علمُ الصحّ
  // وحشوتُه)، وسقفٌ ينزل دونه يُفيضها من داخلها — وهو ما حدث حين صار السقفُ
  // يُحسب ممّا يفضل بعد ثوابت الصفّ.
  return cap < _badgeMinWidth ? _badgeMinWidth : cap;
}

/// علمُ الصحّ وحشوتُه — أقلُّ ما تَسَعه الشارة.
const double _badgeMinWidth = 34;

/// «على الفاتورة × كذا» — شارةٌ خضراء في زاوية الكرت.
///
/// الكميةُ تُحذَف من الشارة حين تكون صفراً (حقلٌ مُسِح للتوّ) ويبقى علمُ
/// الصحّ: «هذا على الفاتورة» صحيحٌ حينها، و«صفر» ليس كميةً يُخبَر عنها.
class _OnInvoiceBadge extends StatelessWidget {
  const _OnInvoiceBadge({required this.quantity, required this.maxWidth});

  final double? quantity;

  /// سقفُ عرضها — يحسبه الأب من عرض الصفّ، انظر [_badgeCap].
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final qty = quantity ?? 0;
    return Tooltip(
      message: 'على الفاتورة المفتوحة',
      // سقفٌ لعرض الشارة: الصفّ العلويّ يقتسمه اسمُ التصنيف معها، وكميةٌ
      // بستّ خانات (يكتبها مَن أخطأ في الحقل) كانت ستدفع الاسمَ إلى عرضٍ
      // سالب فتفيض الشارةُ عن الكرت.
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        // بلا `alignment`: هو يجعل الـContainer يملأ قيدَه الأقصى (٦٤) بدل
        // أن يحتضن نصّه، فتصير الشارةُ عريضةً دائماً وتدفع اسمَ التصنيف
        // خارج الصفّ. والتوسيطُ يتكفّل به الصفُّ داخلها.
        child: Container(
          height: AppPosSizes.cardBadgeHeight,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          decoration: pos.cardSelectedBadge,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_rounded,
                size: AppSizes.iconXs - 4,
                color: pos.onPrimary,
              ),
              if (qty > 0) ...[
                AppSpacing.gapXs,
                Flexible(
                  child: Text(
                    Formatters.qty(qty),
                    style: pos.cardBadgeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// السعر (أخضر) وشارةُ المتاح (لونُها حالتُه).
class _BottomRow extends StatelessWidget {
  const _BottomRow({
    required this.price,
    required this.currencyCode,
    required this.hasPrice,
    required this.level,
    required this.stockLabel,
  });

  final double price;
  final String currencyCode;
  final bool hasPrice;
  final PosStockLevel level;
  final String stockLabel;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    // الشارةُ تأخذ ما تحتاجه (بسقف)، والسعرُ يأخذ الباقي ويتصاغر عند اللزوم.
    //
    // قسمةُ الصفّ بحصصٍ ثابتة (٣:٢) كانت تُقصّ نصَّ الشارة في كرتٍ عرضه ٢١٢
    // («٢٤٠ علبة» إلى «٢٤٠ عل…»). والسعرُ أقدرُ على التصاغر منها: رقمٌ أصغر
    // يبقى مقروءاً، ونصٌّ مقصوصٌ لا.
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              // يتصاغر ولا يُقصّ: رقمٌ مقصوصٌ أسوأ من رقمٍ صغير.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  hasPrice ? Formatters.money(price, currencyCode) : 'بلا سعر',
                  style: hasPrice ? pos.cardPrice : pos.cardNoPrice,
                  maxLines: 1,
                ),
              ),
            ),
          ),
          AppSpacing.hSm,
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: _badgeCap(box.maxWidth, AppPosSizes.stockBadgeMaxWidth),
            ),
            child: _StockBadge(level: level, label: stockLabel),
          ),
        ],
      ),
    );
  }
}

/// المتاح في المستودع — شارةٌ لا نصٌّ عارٍ: الحالة (كافٍ/منخفض/نافد) تُقرأ
/// من أرضيّتها قبل أن يُقرأ رقمها.
class _StockBadge extends StatelessWidget {
  const _StockBadge({required this.level, required this.label});

  final PosStockLevel level;
  final String label;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return Container(
      height: AppPosSizes.stockBadgeHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      decoration: pos.stockBadge(level),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: pos.stockColor(level),
              shape: BoxShape.circle,
            ),
          ),
          AppSpacing.gapXs,
          Flexible(
            child: Text(
              label,
              style: pos.cardStock(level),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
