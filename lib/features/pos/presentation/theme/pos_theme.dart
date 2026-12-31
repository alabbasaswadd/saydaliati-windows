import 'package:flutter/material.dart';
import 'package:saydaliati/core/enums/dosage_form.dart';
import 'package:saydaliati/core/theme/app_segmented_colors.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';

/// هويّة نقطة البيع اللونية — **قيم صريحة لا مشتقّة**.
///
/// الشاشة الوحيدة في التطبيق التي يُنظَر إليها ثماني ساعات متّصلة، فتستحقّ
/// لوحةً مضبوطةً بذاتها: أبيضُ الكرت صريحٌ لا «سطحٌ قد يكون أبيض»، وأرضيّتُها
/// رماديّةٌ محايدة لا نعناعيّة — النعناع يُجمّل شاشةَ تقريرٍ تُفتَح دقيقة،
/// ويُتعِب عيناً تمسح مئة كرتٍ في الساعة.
///
/// تُطبَّق في السمة الفاتحة وحدها؛ والداكنة تُشتقّ من [ThemeData] كما كانت —
/// فالشاشة تعمل في السمتين بلا فرعٍ شرطيّ في أيّ ودجة.
abstract final class PosBrand {
  const PosBrand._();

  /// اللون الأساسي — زيتيُّ التطبيق نفسه.
  static const Color primary = Color(0xFF096844);

  /// نسخةٌ أغمق للنصّ على الأسطح الفاتحة جداً (تباينٌ كافٍ على [primarySoft]).
  static const Color primaryDeep = Color(0xFF064D32);

  /// أخضرُ مخفَّف — خلفيّةُ الكرت المختار والشريحة تحت الفأرة.
  static const Color primarySoft = Color(0xFFE7F2ED);

  /// الخلفية العامّة — رماديّ فاتح جداً تحت الكروت البيضاء.
  static const Color background = Color(0xFFF5F7F8);

  /// سطح الكرت ولوحة الفاتورة.
  static const Color surface = Color(0xFFFFFFFF);

  static const Color text = Color(0xFF263238);

  /// النصّ الثانوي — وحدةٌ تحت اسم، ورأسُ عمود، وتسميةُ سطرٍ في الملخّص.
  static const Color textMuted = Color(0xFF6B7D86);

  /// لون الحدود الشعرية في الشاشة كلّها.
  static const Color border = Color(0xFFE5EAEC);

  /// الأخضر للأسعار والحالات الإيجابية — هو الأساسيّ نفسه: لونان أخضران
  /// متقاربان في شاشةٍ واحدة يُقرآن خطأَ طباعةٍ لا تمييزاً.
  static const Color price = primary;

  /// البرتقالي للتحذيرات (مخزونٌ منخفض، صلاحيةٌ توشك).
  static const Color warning = Color(0xFFE08700);

  /// الأحمر للأخطاء ونفاد المخزون.
  static const Color danger = Color(0xFFE02B20);
}

/// اللغة البصرية لواجهة نقطة البيع — **المكان المركزي الوحيد** لمظهرها.
///
/// لا ودجة من ودجات POS تكتب لوناً أو استدارة أو ظلّاً بنفسها؛ كلّها تقرأ من
/// هنا. السبب أن «النعومة» ليست خاصّية ودجةٍ واحدة بل اتّساقٌ بين ستّ: لو
/// اختار كرتُ الدواء حدّاً بلون وسطرُ الفاتورة حدّاً بلون آخر، سقط الانطباع
/// كلّه ولو كان كلا اللونين جميلاً وحده. وتجميعها هنا يجعل تعديل الطابع
/// كلّه — فاتح أركان، أثقل حدوداً، أدفأ تمييزاً — تعديلَ سطرٍ لا جولةَ بحثٍ
/// في الملفات.
///
/// القيم الفاتحة من [PosBrand] صريحةً، والداكنة مشتقّة من [ThemeData]:
/// الشاشة تعمل في السمتين بلا فرعٍ شرطي في أي ودجة.
///
/// الأبعاد في [AppPosSizes]، والكاتلوغ الموثَّق في `core/theme/design_tokens.dart`.
@immutable
class PosTheme {
  const PosTheme._(this._theme);

  factory PosTheme.of(BuildContext context) => PosTheme._(Theme.of(context));

  final ThemeData _theme;

  ColorScheme get _scheme => _theme.colorScheme;
  TextTheme get _text => _theme.textTheme;
  AppSemanticColors get _semantic => _theme.extension<AppSemanticColors>()!;

  /// السمة الفاتحة تأخذ [PosBrand] صريحاً؛ والداكنة تُشتقّ من الثيم.
  bool get _lightMode => _theme.brightness == Brightness.light;

  // ── الهوية ───────────────────────────────────────────────────────────────

  Color get primary => _lightMode ? PosBrand.primary : _scheme.primary;

  Color get onPrimary => _lightMode ? Colors.white : _scheme.onPrimary;

  /// أخضرُ مخفَّف — خلفيةُ ما هو «مُختار» أو «تحت الفأرة» بلا امتلاءٍ كامل.
  Color get primarySoft => _lightMode
      ? PosBrand.primarySoft
      : _scheme.primary.withValues(alpha: 0.16);

  /// أخضرُ غامق يُقرأ فوق [primarySoft] — نصُّ شارةٍ أو أيقونةٌ عليها.
  Color get primaryDeep => _lightMode ? PosBrand.primaryDeep : _scheme.primary;

  Color get textPrimary => _lightMode ? PosBrand.text : _scheme.onSurface;

  Color get textMuted =>
      _lightMode ? PosBrand.textMuted : _semantic.textSecondary;

  /// أخضر الأسعار والحالات الإيجابية.
  Color get priceColor => _lightMode ? PosBrand.price : _scheme.primary;

  Color get warningColor => _lightMode ? PosBrand.warning : _semantic.warning;

  Color get dangerColor => _lightMode ? PosBrand.danger : _scheme.error;

  // ── الأسطح ───────────────────────────────────────────────────────────────

  /// خلفية الكاتلوغ — **رماديّ فاتح جداً**: الأرضية هي المستوى الهادئ،
  /// والكروتُ البيضاء هي ما يرتفع عنها. (عكسُ الترتيب السابق: كانت الأرضية
  /// بيضاء والكروتُ نعناعية، فكانت الشبكةُ تُقرأ لوحةَ ألوانٍ لا رفَّ أدوية.)
  Color get catalogBackground =>
      _lightMode ? PosBrand.background : _theme.scaffoldBackgroundColor;

  /// سطح الكرت — **أبيضُ موحَّد لكل الكروت**: التمييز في الأيقونة لا في
  /// الخلفية، فتبقى الشبكةُ هادئةً تُمسَح بحثاً عن اسم.
  Color get cardSurface => _lightMode ? PosBrand.surface : _semantic.card;

  /// سطح لوحة الفاتورة — أبيض صريح: هو سطح العمل، فيرتفع عن الخلفية.
  Color get invoiceSurface => _lightMode ? PosBrand.surface : _scheme.surface;

  /// أرضيةٌ خافتة داخل لوحة الفاتورة — كتلةُ الملخّص وشريط الألسنة ورأس
  /// الجدول: ثلاثتها «ليست أسطراً»، فتشترك في أرضيةٍ تقول ذلك.
  Color get invoiceMuted =>
      _lightMode ? PosBrand.background : _theme.scaffoldBackgroundColor;

  /// رأس جدول الفاتورة — تمييز بخلفية خافتة بدل خطٍّ ثقيل أسفله.
  Color get tableHeaderBackground => invoiceMuted;

  /// تمرير الفأرة على سطر — إشارة وجود لا تحديد.
  Color get rowHoverColor => primary.withValues(alpha: 0.05);

  /// لون الحدود الشعرية في كل الشاشة.
  Color get hairline => _lightMode ? PosBrand.border : _semantic.border;

  /// خطّ شعري أفقي — تحت شريط الأدوات، وبين رأس الجدول وسطوره.
  BorderSide get hairlineSide => BorderSide(color: hairline);

  // ── الكروت ───────────────────────────────────────────────────────────────

  /// كرت دواء — **أبيضُ دائماً**، والحالةُ في حدّه وظلّه لا في خلفيته.
  ///
  /// ثلاث حالات لا تتداخل: ساكنٌ (حدٌّ شعري)، تحت الفأرة (حدٌّ أخضر خفيف
  /// وظلٌّ يرفعه)، ومُختار (حدٌّ أخضر صريح وأرضيةٌ نعناعية). و«المختار» هنا
  /// معلومةٌ لا زينة: الدواء على الفاتورة المفتوحة الآن.
  ///
  /// عرضُ الحدّ ثابتٌ في الحالات الثلاث وإنّما يتبدّل لونُه: تغييرُه يُزحزح
  /// محتوى الكرت بكسلاً عند كل مرور فأرة، فترتجف الشبكة كلّها.
  ///
  /// و[outOfStock] حالةٌ رابعة **تركب الثلاث ولا تُزاحمها**: ظلٌّ أحمر خفيف
  /// وحسب. الحدُّ والأرضيةُ محجوزان لـ«تحت الفأرة» و«مختار»، وصبغُهما بحالة
  /// المخزون كان يُخفي إحداهما؛ أمّا الظلُّ فحرٌّ، ويُرى بطرف العين في مسح
  /// الشبكة قبل أن يُقرأ رقمُ المتاح في زاوية الكرت.
  BoxDecoration cardDecoration({
    bool hovered = false,
    bool selected = false,
    bool enabled = true,
    bool outOfStock = false,
  }) {
    final outShadow = outOfStock
        ? [
            BoxShadow(
              color: dangerColor.withValues(alpha: 0.30),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ]
        : null;
    if (!enabled) {
      return BoxDecoration(
        color: cardSurface,
        borderRadius: AppRadius.brMd,
        border: Border.all(color: hairline, width: AppPosSizes.cardBorder),
        boxShadow: outShadow,
      );
    }
    if (selected) {
      return BoxDecoration(
        color: primarySoft,
        borderRadius: AppRadius.brMd,
        border: Border.all(color: primary, width: AppPosSizes.cardBorder),
        boxShadow:
            outShadow ??
            [
              BoxShadow(
                color: primary.withValues(alpha: 0.16),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
      );
    }
    return BoxDecoration(
      color: cardSurface,
      borderRadius: AppRadius.brMd,
      border: Border.all(
        color: hovered ? primary.withValues(alpha: 0.55) : hairline,
        width: AppPosSizes.cardBorder,
      ),
      boxShadow:
          outShadow ??
          [
            BoxShadow(
              color: hovered
                  ? primary.withValues(alpha: 0.12)
                  // ظلٌّ ساكنٌ شديدُ الخفّة: يفصل الكرتَ عن الأرضية بلا أن
                  // يُرى ظلّاً — وغيابُه كان يجعل الشبكة ورقةً مسطّحة.
                  : Colors.black.withValues(alpha: _lightMode ? 0.03 : 0),
              blurRadius: hovered ? 12 : 4,
              offset: Offset(0, hovered ? 4 : 1),
            ),
          ],
    );
  }

  /// مربّع أيقونة التصنيف داخل الكرت — مصبوغٌ بلون التصنيف مخفَّفاً.
  ///
  /// **هذا هو موضع اللون الوحيد في الكرت**: الخلفية بيضاء والنصّ رصاصيّ،
  /// فيصير المربّعُ الصغير علامةَ الشكل الصيدلاني (أقراص · شراب · حقن) تُقرأ
  /// من طرف الشاشة قبل قراءة أي حرف.
  BoxDecoration cardIconBox(Color accent, {bool selected = false}) =>
      BoxDecoration(
        color: accent.withValues(alpha: selected ? 0.18 : 0.12),
        borderRadius: AppRadius.brSm,
      );

  /// شارةُ «على الفاتورة» أعلى الكرت — تحمل كميّة الدواء فيها.
  BoxDecoration get cardSelectedBadge =>
      BoxDecoration(color: primary, borderRadius: AppRadius.brXs);

  /// شارةُ حالة المخزون أسفل الكرت.
  BoxDecoration stockBadge(PosStockLevel level) => BoxDecoration(
    color: stockColor(level).withValues(alpha: 0.10),
    borderRadius: AppRadius.brXs,
  );

  /// لونُ حالة المخزون — كافٍ (هادئ) · منخفض (برتقالي) · نافد (أحمر).
  Color stockColor(PosStockLevel level) => switch (level) {
    PosStockLevel.ok => textMuted,
    PosStockLevel.low => warningColor,
    PosStockLevel.out => dangerColor,
  };

  /// شريحة تصفية في شريط الشركات.
  ///
  /// **المختارة خضراء والباقي بيضاء** — لا لونَ لكلّ شركة. الألوان الثمانية
  /// السابقة كانت تجعل الشريط قوسَ قزح تحت شبكةٍ هادئة، فيسرق الانتباه من
  /// الأدوية نفسها؛ والهويّة الموحَّدة تقول «هذه هي» بلونٍ واحد يُعرَف.
  BoxDecoration filterChip({required bool selected, bool hovered = false}) =>
      BoxDecoration(
        color: selected ? primary : (hovered ? primarySoft : cardSurface),
        borderRadius: AppPosSizes.chipRadius,
        border: Border.all(
          color: selected
              ? primary
              : (hovered ? primary.withValues(alpha: 0.45) : hairline),
        ),
      );

  /// نصّ شريحة التصفية.
  TextStyle? chipLabel({required bool selected, bool hovered = false}) =>
      _text.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: selected ? onPrimary : (hovered ? primaryDeep : textPrimary),
      );

  /// حقل البحث فوق الشبكة — تجاوزٌ موضعيّ لثيم الحقول العام.
  ///
  /// الحقل العام مملوءٌ بلون الكرت وبحشوةٍ تصلح لنموذجٍ طويل؛ وهنا الحقل
  /// أداةُ مسحٍ سريعة فوق شبكة: أبيضُ على أرضيةٍ رمادية، وحدٌّ يخضرّ عند
  /// التركيز فيُرى أين يذهب ما يُكتَب.
  InputDecorationTheme get searchFieldTheme {
    OutlineInputBorder side(Color color, double width) => OutlineInputBorder(
      borderRadius: AppRadius.brMd,
      borderSide: BorderSide(color: color, width: width),
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: cardSurface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      hintStyle: _text.bodyMedium?.copyWith(color: textMuted),
      prefixIconColor: textMuted,
      suffixIconColor: textMuted,
      border: side(hairline, 1),
      enabledBorder: side(hairline, 1),
      focusedBorder: side(primary, 1.6),
    );
  }

  /// لوحةُ المبدّل المجزّأ في الشاشة — **نبرةٌ ممتلئة**: الخانةُ المفتوحة
  /// أخضرُ صلبٌ ونصٌّ أبيضُ عليه، لا تعبئةٌ خفيفة كبقية التطبيق. الفرقُ
  /// مقصود: هذا المبدّل يُقرأ بطرف العين وسط شريطٍ مزدحم ويد الصيدلانيّ على
  /// الفأرة، فالخانةُ المفتوحة تُرى قبل أن تُقرأ.
  ///
  /// الهيكلُ من `AppSegmentedPill` واللونُ من هنا — وهما اللوحتان الوحيدتان
  /// في التطبيق (انظر [AppSegmentedColors.of] للعامّة).
  AppSegmentedColors get segmentedColors => AppSegmentedColors(
    track: invoiceMuted,
    border: hairline,
    selectedFill: primary,
    selectedText: onPrimary,
    hoverFill: primary.withValues(alpha: 0.10),
    hoverText: primaryDeep,
    text: textPrimary,
  );

  /// نصُّ زرّ العملة — رمزُ العملة المفتوحة داخله.
  TextStyle? get currencyButtonLabel =>
      _text.labelMedium?.copyWith(fontWeight: FontWeight.w700, color: textPrimary);

  /// زرُّ العملة حين تكثر العملات عن مبدّلٍ بخانات — يفتح قائمة البحث.
  BoxDecoration currencyButton({bool hovered = false}) => BoxDecoration(
    color: cardSurface,
    borderRadius: AppRadius.brSm,
    border: Border.all(
      color: hovered ? primary : hairline,
      width: hovered ? 1.4 : 1,
    ),
  );

  /// حقل تحرير داخل سطر الفاتورة — حدّ شعري يشتدّ ويخضرّ عند التركيز.
  BoxDecoration inlineFieldDecoration({bool focused = false}) => BoxDecoration(
    color: _lightMode ? PosBrand.surface : _scheme.surface,
    borderRadius: AppRadius.brXs,
    border: Border.all(
      color: focused ? primary : hairline,
      width: focused ? 1.4 : 1,
    ),
  );

  /// زرّا الكمية (−/+) — مربّعان أخضران خفيفان حول الحقل.
  BoxDecoration get stepperDecoration => BoxDecoration(
    color: primary.withValues(alpha: 0.10),
    borderRadius: AppRadius.brXs,
    border: Border.all(color: primary.withValues(alpha: 0.22)),
  );

  /// زرّ حذف السطر — أحمرُ مخفَّف يشتدّ تحت الفأرة.
  BoxDecoration deleteButtonDecoration({bool hovered = false}) => BoxDecoration(
    color: dangerColor.withValues(alpha: hovered ? 0.16 : 0.08),
    borderRadius: AppRadius.brXs,
  );

  /// كتلة الملخّص أسفل الجدول — تُفصَل عن الأسطر بأرضيةٍ خافتة لا بخطّ وحده.
  BoxDecoration get summaryDecoration => BoxDecoration(
    color: invoiceMuted,
    border: Border(top: hairlineSide),
  );

  /// سطر «المبلغ الصافي» — الرقم الذي تقع عليه العين أولاً، على أرضيةٍ خضراء.
  BoxDecoration get netTotalDecoration => BoxDecoration(
    color: primarySoft,
    borderRadius: AppRadius.brSm,
    border: Border.all(color: primary.withValues(alpha: 0.22)),
  );

  // ── الخطوط ───────────────────────────────────────────────────────────────

  /// أرقامٌ أحاديةُ العرض للأسعار والمجاميع: بها تتحاذى خاناتُ عمودٍ من
  /// المبالغ فتُقارَن بالنظر، وبدونها يتزحزح كلُّ رقمٍ بعرض حروفه.
  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  /// رأس عمود في جدول الفاتورة.
  TextStyle? get columnHeader =>
      _text.labelSmall?.copyWith(fontWeight: FontWeight.w700, color: textMuted);

  /// اسم المادة في السطر — عريض: هو ما تبحث عنه العين في عمودٍ من الأرقام.
  TextStyle? get lineTitle => _text.bodyMedium?.copyWith(
    fontWeight: FontWeight.w700,
    color: textPrimary,
  );

  /// الوحدة تحت الاسم.
  TextStyle? get lineSubtitle => _text.labelSmall?.copyWith(color: textMuted);

  /// قيمة محسوبة داخل السطر (الإجمالي).
  TextStyle? get lineValue => _text.bodyMedium?.copyWith(
    fontWeight: FontWeight.w700,
    color: textPrimary,
    fontFeatures: _tabular,
  );

  /// نصّ داخل حقل تحرير.
  TextStyle? get inlineFieldText => _text.bodyMedium?.copyWith(
    color: textPrimary,
    fontWeight: FontWeight.w600,
    fontFeatures: _tabular,
  );

  /// لون الخصم — خطأٌ لا، لكنّه **نقصان**، واللون الأحمر هو ما تقرأه العين
  /// نقصاناً بلا قراءة الرقم.
  Color get discountColor => dangerColor;

  /// الخصم تحت اسم المادة في السطر.
  TextStyle? get lineDiscount => _text.labelSmall?.copyWith(
    fontWeight: FontWeight.w700,
    color: discountColor,
  );

  /// تسمية سطر في كتلة الملخّص.
  TextStyle? get summaryLabel => _text.bodyMedium?.copyWith(color: textMuted);

  /// قيمة سطر عادي في الملخّص.
  TextStyle? get summaryValue => _text.bodyMedium?.copyWith(
    fontWeight: FontWeight.w700,
    color: textPrimary,
    fontFeatures: _tabular,
  );

  /// المبلغ الصافي — الرقم الذي تقع عليه العين أولاً، فيأخذ وحده لون التمييز
  /// والحجم الأكبر. تمييزُ كل سطور الملخّص كان يساوي تمييزَ لا شيء.
  TextStyle? get netTotalLabel => _text.titleMedium?.copyWith(
    fontWeight: FontWeight.w700,
    color: textPrimary,
  );

  TextStyle? get netTotalValue => _text.titleMedium?.copyWith(
    fontWeight: FontWeight.w800,
    color: primaryDeep,
    fontFeatures: _tabular,
  );

  /// اسم الدواء على الكرت — عريض: هو المعلومة الوحيدة التي يُمسَح الكرت
  /// بحثاً عنها، والسعرُ والمتاح يُقرآن بعد أن تقع العين عليه.
  TextStyle? get cardTitle => _text.bodyMedium?.copyWith(
    fontWeight: FontWeight.w700,
    color: textPrimary,
    height: 1.35,
  );

  /// الشكل الصيدلاني أعلى الكرت — يملأ الفراغ بجانب الأيقونة بمعلومة.
  TextStyle? cardCategory(Color accent) =>
      _text.labelSmall?.copyWith(fontWeight: FontWeight.w700, color: accent);

  /// سعر الدواء على الكرت — **أخضر**: السعر هو ما يُقرأ ثانياً بعد الاسم.
  TextStyle? get cardPrice => _text.labelLarge?.copyWith(
    fontWeight: FontWeight.w800,
    color: priceColor,
    fontFeatures: _tabular,
  );

  /// دواءٌ بلا وحدة مسعَّرة — لا سعر له فيُقال ذلك بلون التعطيل لا بالأحمر:
  /// الأحمر إنذارٌ، وهذا نقصُ بيانات.
  TextStyle? get cardNoPrice =>
      _text.labelLarge?.copyWith(fontWeight: FontWeight.w600, color: textMuted);

  /// المخزون المتاح على الكرت — لونه يحمل الحالة: كافٍ/منخفض/نافد.
  TextStyle? cardStock(PosStockLevel level) => _text.labelSmall?.copyWith(
    fontWeight: FontWeight.w700,
    color: stockColor(level),
  );

  /// نصّ شارة «على الفاتورة» — كميّةُ الدواء على الفاتورة المفتوحة.
  TextStyle? get cardBadgeLabel => _text.labelSmall?.copyWith(
    fontWeight: FontWeight.w800,
    color: onPrimary,
    fontFeatures: _tabular,
  );
}

/// أيقونةُ التصنيف ولونه — **الشكل الصيدلاني** لا الشركة المصنِّعة.
///
/// لا صور للأدوية في النظام ولا ينبغي أن تكون: صورةُ علبةٍ لا تُفرّق دواءً
/// عن دواء في صيدلية، وتحميلُ ألفٍ منها يُبطئ الشبكة التي يُمسَح بها الرفّ.
/// والشكلُ الصيدلاني يفعل ما كانت الصورة تَعِد به: يُفرَّق القرصُ عن الشراب
/// عن الحقنة بطرف العين، وهو تصنيفٌ موجودٌ في البيانات أصلاً.
///
/// الألوان متوسّطة الإشباع ومتباعدة في دائرة الألوان، وتُستعمل **مخفّفة**
/// على مربّع الأيقونة (١٢٪) وصريحةً على الأيقونة ونصّ التصنيف — فلا تصبغ
/// الكرت ولا تُزاحم أخضرَ السعر.
abstract final class PosCategory {
  const PosCategory._();

  /// أيقونةٌ لكل شكل صيدلاني. بسيطةٌ ومُفرّغة (outlined) لتبقى خفيفة في
  /// شبكةٍ من مئة كرت.
  static IconData iconOf(DosageForm form) => switch (form) {
    DosageForm.tablet => Icons.medication_outlined,
    DosageForm.capsule => Icons.local_pharmacy_outlined,
    DosageForm.syrup => Icons.medication_liquid_outlined,
    DosageForm.injection => Icons.vaccines_outlined,
    DosageForm.cream => Icons.soap_outlined,
    DosageForm.ointment => Icons.healing_outlined,
    DosageForm.gel => Icons.bubble_chart_outlined,
    DosageForm.drops => Icons.water_drop_outlined,
    DosageForm.inhaler => Icons.air_outlined,
    DosageForm.suppository => Icons.medical_services_outlined,
    DosageForm.powder => Icons.grain_outlined,
    DosageForm.lotion => Icons.sanitizer_outlined,
    DosageForm.solution => Icons.science_outlined,
  };

  /// لونٌ لكل شكل صيدلاني — ثابتٌ لا مشتقٌّ من تجزئة، فيتعلّمه الكاشير.
  static Color colorOf(DosageForm form) => switch (form) {
    DosageForm.tablet => const Color(0xFF096844), // أخضر العلامة
    DosageForm.capsule => const Color(0xFF0E7490), // أزرق مخضرّ
    DosageForm.syrup => const Color(0xFFC2410C), // برتقالي محروق
    DosageForm.injection => const Color(0xFF2563EB), // أزرق طبّي
    DosageForm.cream => const Color(0xFFDB2777), // وردي
    DosageForm.ointment => const Color(0xFF9333EA), // بنفسجي
    DosageForm.gel => const Color(0xFF0891B2), // سماوي
    DosageForm.drops => const Color(0xFF0284C7), // أزرق سماوي
    DosageForm.inhaler => const Color(0xFF4F46E5), // نيليّ
    DosageForm.suppository => const Color(0xFF65A30D), // زيتوني
    DosageForm.powder => const Color(0xFFCA8A04), // ذهبي
    DosageForm.lotion => const Color(0xFFBE185D), // توتيّ
    DosageForm.solution => const Color(0xFF0F766E), // أخضر بحريّ
  };
}

/// إيقاع الحركة في نقطة البيع.
///
/// قيمةٌ واحدة لكل غرض: انتقالُ المحتوى أبطأ من استجابة الزرّ عمداً — الأول
/// يُروى والثاني يُجاب.
abstract final class PosMotion {
  const PosMotion._();

  /// انتقال شبكة الكروت بين الشركات — إخفاتٌ وظهورٌ مع تقرّبٍ طفيف.
  ///
  /// أطولُ من استجابة الزرّ لأنها تُبدّل محتوى الشاشة لا حالةَ عنصر: التبديل
  /// في ١٦٠ms يُقرأ وميضاً، وفي ٢٤٠ms يُقرأ انتقالاً.
  static const Duration panelSwitch = Duration(milliseconds: 240);

  /// استجابة عنصرٍ للمسّ أو التمرير (شريحة، كرت، سطر).
  static const Duration control = Duration(milliseconds: 160);

  static const Curve curve = Curves.easeOutCubic;
}

/// حالة مخزون الدواء كما تُعرَض على الكرت.
enum PosStockLevel {
  ok,
  low,
  out;

  /// الحدّ الافتراضي ريثما يصل إعدادُ الصيدلية (LowStockThreshold) —
  /// المستدعون يمرّرون قيمة الإعداد الفعلية بدل هذا الرقم المثبَّت.
  static const double lowThreshold = 10;

  static PosStockLevel of(
    double quantity, {
    double lowThreshold = PosStockLevel.lowThreshold,
  }) {
    if (quantity <= 0) return out;
    if (quantity <= lowThreshold) return low;
    return ok;
  }
}

/// `context.pos.cardDecoration(...)` — نفس أسلوب `context.semantic`.
extension PosThemeX on BuildContext {
  PosTheme get pos => PosTheme.of(this);
}
