import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_segmented_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';

/// خيارٌ واحد في [AppSegmentedPill] — نصٌّ أو أيقونةٌ أو كلاهما، وتلميحٌ
/// اختياري. الأيقونةُ وحدها تُلزِم تلميحاً: خانةٌ بلا نصٍّ ولا تلميح لغزٌ
/// يُجرَّب بالنقر.
@immutable
class AppSegmentedOption<T> {
  const AppSegmentedOption({
    required this.value,
    this.label,
    this.icon,
    this.tooltip,
  })  : assert(label != null || icon != null,
            'الخانة تحتاج نصّاً أو أيقونة على الأقل'),
        assert(label != null || tooltip != null,
            'خانةٌ بأيقونةٍ وحدها تحتاج تلميحاً يُسمّيها');

  final T value;
  final String? label;
  final IconData? icon;
  final String? tooltip;
}

/// مبدّلٌ مجزّأ بأسلوب التطبيق — **الودجةُ الوحيدة لكلّ مبدّلٍ في الشاشات**.
///
/// كان في التطبيق ثلاثةُ مظاهر لمعنىً واحد: [SegmentedButton] القياسي (وهو
/// أزرقُ مملوء في تطبيقٍ أخضر، لأنّ `secondaryContainer` كان يسقط إلى
/// `secondary`)، وهذه الشريحة، وخاناتُ مبدّل العملة في نقطة البيع. فاجتمع
/// الهيكلُ هنا — الحشوة والاستدارة والحركة والتمرير وما يفعله النقر — وبقي
/// اللونُ في [AppSegmentedColors] يُمرَّر لمن أراد نبرةً أخرى.
///
/// النقرُ على المفتوحة أصلاً لا يفعل شيئاً: في مبدّل العملة يُعيد تسعيرَ
/// الفاتورة كلّها ويمحو ما عُدِّل يدوياً، وفي غيرها عملٌ بلا أثر.
class AppSegmentedPill<T> extends StatelessWidget {
  const AppSegmentedPill({
    required this.options,
    required this.selected,
    required this.onChanged,
    this.colors,
    this.expand = false,
    this.dense = false,
    this.height,
    super.key,
  });

  /// الحالةُ الشائعة: خياراتٌ نصّيةٌ بحتة — `(القيمة، النصّ)`.
  AppSegmentedPill.labels({
    required List<(T, String)> options,
    required this.selected,
    required this.onChanged,
    this.colors,
    this.expand = false,
    this.dense = false,
    this.height,
    super.key,
  }) : options = [
          for (final (value, label) in options)
            AppSegmentedOption(value: value, label: label),
        ];

  /// الخيارات بترتيب العرض.
  final List<AppSegmentedOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;

  /// لوحةُ ألوانٍ بديلة — تُترَك فارغةً فتُقرأ اللوحةُ العامّة من الثيم.
  final AppSegmentedColors? colors;

  /// الخاناتُ تقتسم العرضَ المتاح بالتساوي بدل أن تحتضن نصوصَها.
  final bool expand;

  /// حشوةٌ أضيق وأيقونةٌ أصغر (والخطُّ نفسه) — لمبدّلٍ في شريط عنوانٍ
  /// أو شريط أدوات.
  final bool dense;

  /// ارتفاعٌ ثابت يُحاذي به المبدّلُ جيرانَه على خطٍّ واحد.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final palette = colors ?? AppSegmentedColors.of(context);

    final track = Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: palette.track,
        border: Border.all(color: palette.border),
        borderRadius: AppRadius.brMd,
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (final option in options)
            if (expand)
              Expanded(child: _segment(option, palette))
            else
              _segment(option, palette),
        ],
      ),
    );

    return height == null ? track : SizedBox(height: height, child: track);
  }

  Widget _segment(AppSegmentedOption<T> option, AppSegmentedColors palette) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: _Segment<T>(
          option: option,
          palette: palette,
          selected: option.value == selected,
          dense: dense,
          onTap: () => onChanged(option.value),
        ),
      );
}

class _Segment<T> extends StatefulWidget {
  const _Segment({
    required this.option,
    required this.palette,
    required this.selected,
    required this.dense,
    required this.onTap,
  });

  final AppSegmentedOption<T> option;
  final AppSegmentedColors palette;
  final bool selected;
  final bool dense;
  final VoidCallback onTap;

  @override
  State<_Segment<T>> createState() => _SegmentState<T>();
}

class _SegmentState<T> extends State<_Segment<T>> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = widget.palette;
    final option = widget.option;
    final selected = widget.selected;
    // لا تمريرَ على المفتوحة: حالتُها هي الغاية، وتلوينُها ثانيةً ارتجافٌ.
    final hovered = _hovered && !selected;

    final color = selected
        ? palette.selectedText
        : (hovered ? palette.hoverText : palette.text);

    // قياسُ خطٍّ واحد للمبدّل كلّه: «الكثيف» يضيق حشوةً وأيقونةً لا حرفاً.
    // نصٌّ أصغرُ في شريط عنوانٍ يُقرأ هامشاً لا خياراً يُنقَر.
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      color: color,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
    );

    final segment = AnimatedContainer(
      duration: AppMotion.control,
      curve: AppMotion.curve,
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(
        horizontal: widget.dense ? AppSpacing.sm + 2 : AppSpacing.md,
        vertical: widget.dense ? AppSpacing.xs : AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: selected
            ? palette.selectedFill
            : (hovered ? palette.hoverFill : Colors.transparent),
        borderRadius: AppRadius.brSm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (option.icon != null)
            Icon(
              option.icon,
              size: widget.dense ? AppSizes.iconXs : AppSizes.iconSm,
              color: color,
            ),
          if (option.icon != null && option.label != null) AppSpacing.gapSm,
          if (option.label != null)
            Flexible(
              child: AnimatedDefaultTextStyle(
                duration: AppMotion.control,
                curve: AppMotion.curve,
                style: labelStyle ?? const TextStyle(),
                child: Text(
                  option.label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );

    final interactive = MouseRegion(
      cursor:
          selected ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: selected ? null : widget.onTap,
        child: segment,
      ),
    );

    final labelled = Semantics(
      button: true,
      selected: selected,
      label: option.label ?? option.tooltip,
      child: interactive,
    );

    return option.tooltip == null
        ? labelled
        : Tooltip(message: option.tooltip!, child: labelled);
  }
}
