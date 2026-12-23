import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';

/// مُرشِّح إدخالٍ رقمي يقبل **الأرقام العربية الهندية** أيضاً.
///
/// `RegExp(r'\d')` في دارت يطابق ٠-٩ اللاتينية فقط، فكان المرشِّح يبتلع ما
/// تكتبه لوحة المفاتيح العربية حرفاً حرفاً: يضغط الصيدلي «٥٠٠» فلا يظهر في
/// الحقل شيء ولا رسالةَ خطأ تدلّه على السبب.
///
/// فواصل الآلاف مقبولةٌ كتابةً (يلصقها مَن ينسخ رقماً معروضاً) ويطرحها
/// [Formatters.parse] عند القراءة — فالمرشِّح لا يُعاقب على لصقةٍ معقولة.
///
/// `final` لا `const`: [RegExp] ليس تعبيراً ثابتاً في دارت.
final numericInputFormatter = FilteringTextInputFormatter.allow(
  RegExp('[0-9٠-٩۰-۹.٫,٬،]'),
);

/// حقل رقمي يُحرَّر **داخل خليّة الجدول**.
///
/// حقلٌ عادي بزخرفة Material يأتي بحشوةٍ وخطّ سفليّ وارتفاعٍ لا يسعها سطرٌ
/// بارتفاع [AppPosSizes.lineRowHeight]، فيُقصّ أو يُمدّد السطر. وهنا تُنزَع
/// الزخرفة كلّها ويُركَّب الحدّ من [PosTheme] — فيتطابق مظهره مع بقية
/// الشاشة ويبقى داخل إيقاع السطر.
class PosInlineField extends StatefulWidget {
  const PosInlineField({
    required this.controller,
    required this.onChanged,
    this.width = AppPosSizes.inlineFieldWidth,
    this.enabled = true,
    this.textAlign = TextAlign.center,
    this.extraFormatters = const [],
    super.key,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final double width;
  final bool enabled;
  final TextAlign textAlign;

  /// مرشّحاتٌ تُضاف إلى المرشّح الرقميّ — دقّةُ العملة مثلاً.
  final List<TextInputFormatter> extraFormatters;

  @override
  State<PosInlineField> createState() => _PosInlineFieldState();
}

class _PosInlineFieldState extends State<PosInlineField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChanged);
  }

  /// تحديد النصّ كاملاً عند التركيز: الكاشير يكتب رقماً جديداً لا يُذيّل
  /// القديم، فالكتابة فوق المحدَّد هي ما يتوقّعه.
  void _onFocusChanged() {
    if (_focus.hasFocus) {
      widget.controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.controller.text.length,
      );
    }
    setState(() {});
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return Container(
      width: widget.width,
      height: AppPosSizes.inlineFieldHeight,
      alignment: Alignment.center,
      decoration: pos.inlineFieldDecoration(focused: _focus.hasFocus),
      child: TextField(
        controller: widget.controller,
        focusNode: _focus,
        enabled: widget.enabled,
        textAlign: widget.textAlign,
        style: pos.inlineFieldText,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [numericInputFormatter, ...widget.extraFormatters],
        decoration: const InputDecoration(
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        ),
        onChanged: widget.onChanged,
      ),
    );
  }
}

/// زرّ «−» أو «+» بجانب حقل الكمية.
///
/// مربّعٌ بأرضيةٍ خضراء خفيفة **وحدٍّ يُحدّده**: الأرضيةُ وحدها (كما كان) لا
/// تُرى على سطرٍ أبيض إلا بتدقيق، فكان الزرّان يُقرآن أيقونتين عائمتين لا
/// زرّين — ومَن لم يرهما زرّين كتب الكمية بلوحة المفاتيح في كل مرّة.
///
/// [size] يُمرّره السطر: الوضع المضغوط يسترجع بكسلات لصالح اسم الدواء —
/// انظر [AppPosSizes.stepperButtonCompact].
class PosStepperButton extends StatelessWidget {
  const PosStepperButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = AppPosSizes.stepperButton,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final enabled = onPressed != null;
    final button = Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: AppRadius.brXs,
          child: Container(
            width: size,
            height: size,
            decoration: pos.stepperDecoration,
            child: Icon(icon, size: AppSizes.iconXs, color: pos.primary),
          ),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
