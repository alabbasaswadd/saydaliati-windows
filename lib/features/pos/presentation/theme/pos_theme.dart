import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';

/// اللغة البصرية لواجهة نقطة البيع — **المكان المركزي الوحيد** لمظهرها.
///
/// لا ودجة من ودجات POS تكتب لوناً أو استدارة أو ظلّاً بنفسها؛ كلّها تقرأ من
/// هنا. السبب أن «النعومة» ليست خاصّية ودجةٍ واحدة بل اتّساقٌ بين ستّ: لو
/// اختار كرتُ الدواء حدّاً بلون وسطرُ الفاتورة حدّاً بلون آخر، سقط الانطباع
/// كلّه ولو كان كلا اللونين جميلاً وحده. وتجميعها هنا يجعل تعديل الطابع
/// كلّه — فاتح أركان، أثقل حدوداً، أدفأ تمييزاً — تعديلَ سطرٍ لا جولةَ بحثٍ
/// في الملفات.
///
/// كل قيمة مشتقّة من [ThemeData]، لا ثابتة: الشاشة تعمل في السمتين الفاتحة
/// والداكنة بلا فرعٍ شرطي في أي ودجة.
///
/// الأبعاد في [AppPosSizes]، والكتالوج الموثَّق في `core/theme/design_tokens.dart`.
@immutable
class PosTheme {
  const PosTheme._(this._theme);

  factory PosTheme.of(BuildContext context) => PosTheme._(Theme.of(context));

  final ThemeData _theme;

  ColorScheme get _scheme => _theme.colorScheme;
  TextTheme get _text => _theme.textTheme;
  AppSemanticColors get _semantic =>
      _theme.extension<AppSemanticColors>()!;

  // ── الأسطح ───────────────────────────────────────────────────────────────

  /// خلفية الكتالوج — **بيضاء**: الأرضية هي المستوى الهادئ، والكروت هي ما
  /// يرتفع عنها بلونٍ خفيف. (عكسُ الترتيب المعتاد: كانت الأرضية نعناعية
  /// والكروتُ بيضاء، فكان الكرتُ يذوب في بياض بقية الشاشة.)
  Color get catalogBackground => _scheme.surface;

  /// سطح الكرت — نعناعيّ خفيف، فيُقرأ حدّ الكرت من مسافة بلا ظلّ ولا إطار
  /// ثقيل. هو لون الخلفية السابق، تبادل الدورَ مع الأرضية.
  Color get cardSurface => _theme.scaffoldBackgroundColor;

  /// سطح لوحة الفاتورة — أبيض صريح: هو سطح العمل، فيرتفع عن الخلفية.
  Color get invoiceSurface => _scheme.surface;

  /// رأس جدول الفاتورة — تمييز بخلفية خافتة بدل خطٍّ ثقيل أسفله.
  Color get tableHeaderBackground => _scheme.primary.withValues(alpha: 0.04);

  /// تمرير الفأرة على سطر — إشارة وجود لا تحديد.
  Color get rowHoverColor => _scheme.primary.withValues(alpha: 0.05);

  /// لون الحدود الشعرية في كل الشاشة.
  Color get hairline => _semantic.border;

  /// خطّ شعري أفقي — تحت شريط الأدوات، وبين رأس الجدول وسطوره.
  BorderSide get hairlineSide => BorderSide(color: hairline);

  // ── الكروت ───────────────────────────────────────────────────────────────

  /// كرت دواء، مصبوغٌ بلون شركته [accent].
  ///
  /// الصبغة **خفيفة جداً** (٨٪ ساكناً، ١٤٪ تحت الفأرة): الغرض أن تُفرَّق
  /// مجموعةُ كروتٍ عن أخرى بطرف العين، لا أن يُقرأ كلُّ كرتٍ على أنه تنبيه.
  /// ولو أُشبِعت الألوان لصارت الشبكةُ لوحةَ ألوانٍ يصعب مسحُها بحثاً عن اسم.
  ///
  /// [hovered] يرفعه بحدٍّ أوضح وظلٍّ من لونه — بلا تغيير حجم حتى لا ترتجف
  /// الشبكة تحت الفأرة. [enabled] الكاذبة لدواءٍ بلا سعر أو بلا مخزون.
  BoxDecoration cardDecoration({
    required Color accent,
    bool hovered = false,
    bool enabled = true,
  }) {
    if (!enabled) {
      return BoxDecoration(
        color: cardSurface,
        borderRadius: AppRadius.brMd,
        border: Border.all(color: hairline),
      );
    }
    return BoxDecoration(
      color: accent.withValues(alpha: hovered ? 0.14 : 0.08),
      borderRadius: AppRadius.brMd,
      border: Border.all(
        color: accent.withValues(alpha: hovered ? 0.55 : 0.22),
      ),
      boxShadow: hovered
          ? [
              BoxShadow(
                color: accent.withValues(alpha: 0.18),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ]
          : null,
    );
  }

  /// مربّع الأيقونة داخل الكرت — أبيضُ السطح بحدٍّ من لون الشركة، فيرتفع عن
  /// الكرت المصبوغ ويحمل لونه في آنٍ واحد.
  BoxDecoration cardIconBox(Color accent) => BoxDecoration(
        color: _scheme.surface.withValues(alpha: 0.75),
        borderRadius: AppRadius.brMd,
        border: Border.all(color: accent.withValues(alpha: 0.20)),
      );

  /// شريحة شركة في شريط التصفية.
  BoxDecoration manufacturerChip({
    required Color accent,
    required bool selected,
  }) =>
      BoxDecoration(
        // المختارة مملوءة بلونها، وغيرها مُلمَّحة إليه فقط: الفارق بين
        // «هذه هي» و«هذه متاحة» يجب أن يُرى قبل قراءة أي اسم.
        color: selected ? accent : accent.withValues(alpha: 0.10),
        borderRadius: AppPosSizes.chipRadius,
        border: Border.all(
          color: selected ? accent : accent.withValues(alpha: 0.28),
        ),
      );

  /// نصّ شريحة الشركة.
  TextStyle? chipLabel({required Color accent, required bool selected}) =>
      _text.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: selected ? _scheme.onPrimary : accent,
      );

  /// حقل تحرير داخل سطر الفاتورة — حدّ شعري يشتدّ عند التركيز.
  BoxDecoration inlineFieldDecoration({bool focused = false}) => BoxDecoration(
        color: _scheme.surface,
        borderRadius: AppRadius.brXs,
        border: Border.all(
          color: focused ? _scheme.primary : hairline,
          width: focused ? 1.4 : 1,
        ),
      );

  /// زرّا الكمية (−/+).
  BoxDecoration get stepperDecoration => BoxDecoration(
        color: _scheme.primary.withValues(alpha: 0.08),
        borderRadius: AppRadius.brXs,
      );

  // ── الخطوط ───────────────────────────────────────────────────────────────

  /// رأس عمود في جدول الفاتورة.
  TextStyle? get columnHeader => _text.labelSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: _semantic.textSecondary,
      );

  /// اسم المادة في السطر — عريض: هو ما تبحث عنه العين في عمودٍ من الأرقام.
  TextStyle? get lineTitle => _text.bodyMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: _scheme.onSurface,
      );

  /// الوحدة تحت الاسم.
  TextStyle? get lineSubtitle =>
      _text.labelSmall?.copyWith(color: _semantic.textSecondary);

  /// قيمة محسوبة داخل السطر (الإجمالي).
  TextStyle? get lineValue => _text.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: _scheme.onSurface,
      );

  /// نصّ داخل حقل تحرير.
  TextStyle? get inlineFieldText =>
      _text.bodyMedium?.copyWith(color: _scheme.onSurface);

  /// لون الخصم — خطأٌ لا، لكنّه **نقصان**، واللون الأحمر هو ما تقرأه العين
  /// نقصاناً بلا قراءة الرقم.
  Color get discountColor => _scheme.error;

  /// الخصم تحت اسم المادة في السطر.
  TextStyle? get lineDiscount => _text.labelSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: discountColor,
      );

  /// تسمية سطر في كتلة الملخّص.
  TextStyle? get summaryLabel =>
      _text.bodyMedium?.copyWith(color: _semantic.textSecondary);

  /// قيمة سطر عادي في الملخّص.
  TextStyle? get summaryValue => _text.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: _scheme.onSurface,
      );

  /// المبلغ الصافي — الرقم الذي تقع عليه العين أولاً، فيأخذ وحده لون التمييز
  /// والحجم الأكبر. تمييزُ كل سطور الملخّص كان يساوي تمييزَ لا شيء.
  TextStyle? get netTotalLabel => _text.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: _scheme.onSurface,
      );

  TextStyle? get netTotalValue => _text.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: _scheme.primary,
      );

  /// اسم الدواء على الكرت — عريض: هو المعلومة الوحيدة التي يُمسَح الكرت
  /// بحثاً عنها، والسعرُ والمتاح يُقرآن بعد أن تقع العين عليه.
  TextStyle? get cardTitle => _text.bodyMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: _scheme.onSurface,
      );

  /// سعر الدواء على الكرت.
  TextStyle? get cardPrice => _text.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: _scheme.primary,
      );

  /// المخزون المتاح على الكرت — لونه يحمل الحالة: كافٍ/منخفض/نافد.
  TextStyle? cardStock(PosStockLevel level) => _text.labelSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: switch (level) {
          PosStockLevel.ok => _semantic.textSecondary,
          PosStockLevel.low => _semantic.warning,
          PosStockLevel.out => _scheme.error,
        },
      );
}

/// لونُ تمييزٍ لكل شركة مصنِّعة.
///
/// **ليس عشوائياً وإن بدا كذلك**: اللون يُشتقّ من معرّف الشركة بدالة ثابتة،
/// فتأخذ الشركةُ لونَها نفسه في كل تشغيل وعلى كل جهاز. والعشوائيّ الحقيقي
/// كان سيُبدّل الألوان مع كل إقلاع فيُبطل الفائدة كلّها: الكاشير يحفظ
/// «الأزرق = شركة كذا» بعد يومين، لا يقرأ الاسم في كل مرّة.
///
/// الألوان متوسّطة الإشباع ومتباعدة في دائرة الألوان حتى تُفرَّق بلمحة،
/// وتُستعمل **مخفّفة** على الأسطح (٨٪-٢٢٪) وصريحةً على الأيقونة والنصّ.
abstract final class PosPalette {
  const PosPalette._();

  /// ثمانية ألوان: أكثر من ذلك يُنتج درجاتٍ متقاربة لا تُفرَّق، وأقلّ يجعل
  /// شركتين متجاورتين في القائمة تتشاركان اللون كثيراً.
  static const List<Color> accents = [
    Color(0xFF0FA06A), // أخضر زمرّدي (لون العلامة)
    Color(0xFF2F80ED), // أزرق طبّي
    Color(0xFF7C3AED), // بنفسجي
    Color(0xFFDB2777), // وردي
    Color(0xFFEA580C), // برتقالي
    Color(0xFF0891B2), // سماوي
    Color(0xFF65A30D), // زيتوني
    Color(0xFFCA8A04), // ذهبي
  ];

  /// لون «الكل» — رماديّ محايد: هو غيابُ تصفيةٍ لا شركةٌ بعينها.
  ///
  /// كان يُشتقّ من `onSurface`، فجاءت الشريحة مملوءةً بالأسود وهي الحالة
  /// **الافتراضية** — أثقل عنصرٍ في الشريط يحمل أقلَّ معنى. والرماديّ
  /// يقولها بلا أن يسرق الانتباه من ألوان الشركات، وهي المقصودة بالتمييز.
  static Color neutral(BuildContext context) => context.semantic.textSecondary;

  /// لونٌ لكل معرّف شركة، **موزَّعٌ بالترتيب لا بالتجزئة**.
  ///
  /// التجزئة (hash) كانت تُعطي شركتين اللونَ نفسه بفرصة ١/٨ — وهو ما وقع
  /// فعلاً بأول شركتين في القائمة، فبطل الغرض كلّه: لونان متطابقان لا
  /// يُفرّقان شيئاً. والترتيبُ يضمن تمايز أول ثماني شركات قطعاً.
  ///
  /// الفرز بالمعرّف لا بالاسم: الاسم يُحرَّر فتتبدّل ألوان القائمة كلّها
  /// بتصحيح حرفٍ واحد، والمعرّف ثابتٌ ما دامت الشركة قائمة.
  static Map<String, Color> assign(Iterable<String> ids) {
    final sorted = ids.where((id) => id.isNotEmpty).toSet().toList()..sort();
    return {
      for (var i = 0; i < sorted.length; i++)
        sorted[i]: accents[i % accents.length],
    };
  }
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

  /// الحدّ الذي يصير دونه المخزون «منخفضاً». قيمة واحدة هنا لا رقمٌ مبثوث
  /// في الودجات.
  static const double lowThreshold = 10;

  static PosStockLevel of(double quantity) {
    if (quantity <= 0) return out;
    if (quantity < lowThreshold) return low;
    return ok;
  }
}

/// `context.pos.cardDecoration(...)` — نفس أسلوب `context.semantic`.
extension PosThemeX on BuildContext {
  PosTheme get pos => PosTheme.of(this);
}
