import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';

/// حقلٌ في ترويسةٍ ووزنُه في الصفّ.
typedef HeaderField = ({int flex, Widget child});

/// حقولُ ترويسةِ شاشةٍ موزَّعةٌ **بالوزن، وتتكسّر بعرض النافذة**.
///
/// المشكلةُ التي تحلّها: صفٌّ من `Expanded` يقسم العرضَ بالتساوي مهما اتّسع،
/// فحقلُ تاريخٍ يقول «2026-12-23 15:09» يأخذ أربعَمئة بكسل، وحقلُ مورّدٍ باسمٍ
/// طويل يُقَصّ. ثمّ إن ضاقت النافذةُ انضغط الجميعُ معاً حتى لا يُقرأ شيء.
///
/// فهنا: لكلّ حقلٍ وزنٌ يُقسَم به ما يفضل، ولا ينزل أيُّ حقلٍ عن
/// [minFieldWidth] — وإن ضاق الصفُّ عن ذلك انتقل ما زاد إلى سطرٍ تحته.
class HeaderFields extends StatelessWidget {
  const HeaderFields({
    required this.fields,
    this.minFieldWidth = 210,
    this.gap = AppSpacing.sm,
    super.key,
  });

  final List<HeaderField> fields;

  /// أقلُّ عرضٍ يَسَع تسميةَ حقلٍ وقيمتَه معاً.
  final double minFieldWidth;

  final double gap;

  List<List<HeaderField>> _chunk(int perRow) {
    final rows = <List<HeaderField>>[];
    for (var i = 0; i < fields.length; i += perRow) {
      rows.add(
        fields.sublist(
          i,
          i + perRow > fields.length ? fields.length : i + perRow,
        ),
      );
    }
    return rows;
  }

  /// **الحدُّ على أضيق حقلٍ لا على متوسّطها.** قسمةُ العرض بالأوزان تُعطي
  /// حقلَ وزنِ ٢ في صفٍّ (٣،٢،٢) أقلَّ من المتوسّط بكثير — فحسابٌ يقنع
  /// بالمتوسّط يُمرّر صفّاً فيه حقلٌ مقصوص. فيُجرَّب أكبرُ عددٍ ثمّ ينقص حتى
  /// يبلغ أصغرُ حقلٍ في كلّ صفٍّ حدَّه.
  int _perRow(double available) {
    for (var n = fields.length; n > 1; n--) {
      final rows = _chunk(n);
      final fits = rows.every((row) {
        final totalFlex = row.fold<int>(0, (sum, f) => sum + f.flex);
        final usable = available - gap * (row.length - 1);
        if (usable <= 0 || totalFlex == 0) return false;
        final smallest = row.map((f) => f.flex).reduce((a, b) => a < b ? a : b);
        return usable * smallest / totalFlex >= minFieldWidth;
      });
      if (fits) return n;
    }
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    if (fields.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, box) {
        final perRow = _perRow(box.maxWidth);
        final rows = _chunk(perRow);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final row in rows)
              Padding(
                padding: EdgeInsets.only(bottom: row == rows.last ? 0 : gap),
                child: Row(
                  // التسمياتُ فوق الحقول وارتفاعاتُها تختلف (حقلٌ برسالة
                  // تنبيهٍ أطولُ من منتقٍ)، فتُحاذى من أسفل حتى تستقرّ
                  // الحقولُ على خطٍّ واحد.
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < row.length; i++) ...[
                      if (i > 0) SizedBox(width: gap),
                      Expanded(flex: row[i].flex, child: row[i].child),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
