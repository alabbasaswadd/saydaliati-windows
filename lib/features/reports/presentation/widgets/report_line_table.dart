import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';

/// سطرٌ في تفصيل البطاقة: اسمٌ، وقِيَمٌ قليلة بعده.
class ReportLine {
  const ReportLine({
    required this.title,
    this.subtitle,
    this.values = const [],
    this.color,
  });

  final String title;
  final String? subtitle;

  /// قيمٌ مصفوفةٌ في أعمدةٍ محاذاةً — تُمرَّر بالترتيب نفسه في كل سطر.
  final List<String> values;

  final Color? color;
}

/// جدولٌ صغير داخل بطاقة: أسطرُ الفاتورة، حركاتُ الحساب، دفعاتُ الصنف.
///
/// **محاذاةٌ لا شبكةٌ كاملة.** هذه ليست `TrinaGrid` مصغَّرة: لا فرزَ ولا
/// تصفيةَ ولا أعمدةَ تُسحب — سطورٌ قليلة تُقرأ بلمحة تحت بطاقتها، فكلُّ ما
/// زاد على ذلك ثِقلٌ في قائمةٍ قد تحمل مئاتِ البطاقات.
class ReportLineTable extends StatelessWidget {
  const ReportLineTable({
    required this.lines,
    this.headers = const [],
    this.valueWidth = 92,
    super.key,
  });

  final List<ReportLine> lines;

  /// عناوينُ أعمدة القيم — تظهر مرّةً فوق الأسطر.
  final List<String> headers;

  final double valueWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (headers.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              children: [
                const Spacer(),
                // `start` لا `end`: القيمُ تحتها تُكتب LTR فتستقرّ على الحافة
                // اليمنى من خانتها، وعنوانٌ بـ`end` في سياق RTL يذهب إلى
                // اليسار — فيقف كلُّ عنوانٍ فوق غير عموده.
                for (final h in headers)
                  SizedBox(
                    width: valueWidth,
                    child: Text(
                      h,
                      textAlign: TextAlign.start,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: semantic.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        line.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: line.color,
                        ),
                      ),
                      if (line.subtitle != null)
                        Text(
                          line.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: semantic.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                for (final v in line.values)
                  SizedBox(
                    width: valueWidth,
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        v,
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
