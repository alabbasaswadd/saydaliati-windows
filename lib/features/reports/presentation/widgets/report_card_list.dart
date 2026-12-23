import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';

/// قسمٌ في تقرير: عنوانٌ وما تحته من بطاقات.
class ReportGroup<T> {
  const ReportGroup({
    required this.label,
    required this.items,
    this.summary,
    this.color,
  });

  /// «اليوم»، «أمس»، «2026-12-08»، «منتهية الصلاحية»…
  final String label;

  /// مجموعُ القسم — «‏1,836.64 ل.س · فاتورة واحدة». يجيب عن سؤالٍ كان يحتاج
  /// استعلاماً جديداً: «كم بعتُ أمس؟».
  final String? summary;

  /// لونُ العنوان حين يدلّ القسمُ على حالة (منتهٍ، نفد).
  final Color? color;

  final List<T> items;
}

/// قائمةُ بطاقاتٍ مقسَّمةٌ بعناوين لاصقة.
///
/// **مبنيّةٌ على شرائح (slivers) لا على `Column`:** تقريرُ شهرٍ فيه ألفُ فاتورة
/// يبني منها ما يظهر على الشاشة وحده، والعنوانُ يلتصق بأعلاها ما دام قسمُه
/// مارّاً — فلا يضيع «أيُّ يومٍ هذا؟» في منتصف التمرير.
class ReportCardList<T> extends StatelessWidget {
  const ReportCardList({
    required this.groups,
    required this.cardBuilder,
    this.header,
    this.footer,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      0,
      AppSpacing.lg,
      AppSpacing.lg,
    ),
    super.key,
  });

  final List<ReportGroup<T>> groups;
  final Widget Function(BuildContext context, T item) cardBuilder;

  /// يعلو القائمةَ ويمرّ معها (شريطُ الأرقام عادةً).
  final Widget? header;

  /// يُذيَّل به (إجمالياتٌ ختامية مثلاً).
  final Widget? footer;

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        if (header != null)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              padding.left,
              AppSpacing.md,
              padding.right,
              AppSpacing.md,
            ),
            sliver: SliverToBoxAdapter(child: header),
          ),
        for (final group in groups) ...[
          // عنوانٌ واحد لا يُقسّم شيئاً: قسمٌ وحيد بلا تسمية يُعرض بلا ترويسة.
          if (groups.length > 1 || group.summary != null)
            SliverPersistentHeader(
              pinned: true,
              delegate: _GroupHeaderDelegate(
                label: group.label,
                summary: group.summary,
                color: group.color,
                horizontalPadding: padding.left,
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(padding.left, AppSpacing.sm, padding.right, 0),
            sliver: SliverList.builder(
              itemCount: group.items.length,
              itemBuilder: (context, i) => cardBuilder(context, group.items[i]),
            ),
          ),
        ],
        if (footer != null)
          SliverPadding(
            padding: padding,
            sliver: SliverToBoxAdapter(child: footer),
          )
        else
          SliverPadding(padding: EdgeInsets.only(bottom: padding.bottom)),
      ],
    );
  }
}

class _GroupHeaderDelegate extends SliverPersistentHeaderDelegate {
  _GroupHeaderDelegate({
    required this.label,
    required this.summary,
    required this.color,
    required this.horizontalPadding,
  });

  final String label;
  final String? summary;
  final Color? color;
  final double horizontalPadding;

  static const double _height = 40;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final theme = Theme.of(context);
    final semantic = context.semantic;
    final accent = color ?? theme.colorScheme.primary;
    return Container(
      height: _height,
      // خلفيةٌ معتمة لا شفّافة: العنوانُ اللاصق يمرّ فوق البطاقات، وشفافيتُه
      // تجعل النصّين يتراكبان.
      color: theme.scaffoldBackgroundColor,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Row(
        children: [
          Container(width: 3, height: 14, color: accent),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          if (summary != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                summary!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: semantic.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_GroupHeaderDelegate old) =>
      old.label != label || old.summary != summary || old.color != color;
}

/// يقسم عناصرَ تقريرٍ إلى أقسامٍ يوميةٍ بعناوينَ بشرية («اليوم»، «أمس»).
///
/// والترتيبُ من الأحدث إلى الأقدم: تقريرُ فترةٍ يُقرأ من آخر يومٍ فيه، لا من
/// أوّله.
List<ReportGroup<T>> groupByDay<T>(
  Iterable<T> items, {
  required DateTime Function(T item) dateOf,
  String Function(List<T> dayItems)? summaryOf,
}) {
  final byDay = <DateTime, List<T>>{};
  for (final item in items) {
    final d = dateOf(item).toLocal();
    byDay.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(item);
  }

  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      ReportGroup<T>(
        label: dayLabel(day),
        summary: summaryOf?.call(byDay[day]!),
        items: byDay[day]!,
      ),
  ];
}

/// «اليوم» / «أمس» / «2026-12-08».
String dayLabel(DateTime day) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(day.year, day.month, day.day);
  if (d == today) return 'اليوم';
  if (d == today.subtract(const Duration(days: 1))) return 'أمس';
  return '${d.year}-${_two(d.month)}-${_two(d.day)}';
}

String _two(int v) => v.toString().padLeft(2, '0');

/// عدٌّ عربيٌّ سليم: «فاتورة واحدة»، «فاتورتان»، «5 فواتير»، «23 فاتورة».
///
/// التمييزُ بعد العشرة مفردٌ لا جمع، وهو ما يُخطئ فيه العدُّ الآليّ فيكتب
/// «23 فواتير».
String arabicCount(int n, String one, String two, String plural) {
  if (n == 1) return one;
  if (n == 2) return two;
  if (n >= 3 && n <= 10) return '$n $plural';
  return '$n ${one.split(' ').first}';
}

/// «دفعة واحدة» / «دفعتان» / «5 دفعات» — أكثرُ عدٍّ يتكرّر في التقارير.
String arabicBatches(int n) =>
    arabicCount(n, 'دفعة واحدة', 'دفعتان', 'دفعات');
