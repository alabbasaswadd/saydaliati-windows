import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';

/// لوحةُ المبدّل المجزّأ — **ألوانُه تُعرَّف هنا، وهيكلُه في ودجةٍ واحدة**.
///
/// المبدّل عنصرٌ واحدٌ في معناه (خياراتٌ متجاورة، واحدٌ منها مفتوح)، وكان في
/// التطبيق ثلاثةَ مظاهر: كروم [SegmentedButton] القياسي، وشريحةُ
/// `AppSegmentedPill` الهادئة، وخاناتُ مبدّل العملة الممتلئة في نقطة البيع.
/// وكان أوّلها أزرقَ مملوءاً في تطبيقٍ أخضر — لا لأنّ أحداً اختار الأزرق، بل
/// لأنّ `secondaryContainer` لم يُملأ في [ColorScheme] فسقط إلى `secondary`.
///
/// فصار اللونُ هنا والهيكلُ هناك: مَن أراد نبرةً أخرى مرّر لوحةً أخرى ولا
/// يكتب ودجةً ثانية. ولوحتان لا غير تُعرَّفان في التطبيق كلّه — [of] الهادئة
/// العامّة، و`PosTheme.segmentedColors` الممتلئة في شاشة الإقلاع.
@immutable
class AppSegmentedColors {
  const AppSegmentedColors({
    required this.track,
    required this.border,
    required this.selectedFill,
    required this.selectedText,
    required this.hoverFill,
    required this.hoverText,
    required this.text,
  });

  /// اللوحةُ العامّة — **نبرةٌ هادئة**: الخانةُ المفتوحة تعبئةٌ أساسية 12%
  /// ونصٌّ أساسيٌّ غامق، وهي نفسُ معاملة العنصر النشِط في الشريط الجانبي.
  /// فيُقرأ المبدّل من عائلة الشاشة لا ضيفاً عليها.
  /// الحدُّ يُقرأ من [AppSemanticColors] إن وُجدت، وإلّا من `outlineVariant`:
  /// الودجةُ المشتركة تُبنى في اختبارٍ بثيمٍ عارٍ كما تُبنى في التطبيق،
  /// وسقوطُها هناك على امتدادٍ غائب عطبٌ في الودجة لا في الاختبار.
  factory AppSegmentedColors.of(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>();
    return AppSegmentedColors(
      track: scheme.surface,
      border: semantic?.border ?? scheme.outlineVariant,
      selectedFill: scheme.primary.withValues(alpha: 0.12),
      selectedText: scheme.primary,
      hoverFill: scheme.primary.withValues(alpha: 0.06),
      hoverText: scheme.primary,
      text: scheme.onSurface,
    );
  }

  /// أرضيةُ المسار الذي تجلس فيه الخانات.
  final Color track;

  /// حدُّ المسار — شعريٌّ يفصله عمّا تحته.
  final Color border;

  /// تعبئةُ الخانة المفتوحة ونصُّها.
  final Color selectedFill;
  final Color selectedText;

  /// الخانةُ تحت الفأرة — تلميحُ وجودٍ لا تحديد.
  final Color hoverFill;
  final Color hoverText;

  /// نصُّ الخانة الساكنة.
  final Color text;
}
