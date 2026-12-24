import 'dart:async';

import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/core/theme/app_breakpoints.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/shared/widgets/buttons/app_segmented_pill.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'report_view_mode.g.dart';

/// كيف يُعرض التقرير: بطاقاتٌ أم جدول.
enum ReportViewMode { cards, table }

/// الاختيارُ محفوظ: صيدليٌّ يفضّل الجدول لا يُعاد إلى البطاقات في كل شاشةٍ
/// يفتحها، ولا عند كلّ إقلاع.
///
/// وهو اختيارٌ واحد لكلّ التقارير لا لكلّ تقرير: «روحٌ واحدة» تعني أن يختار
/// المستخدمُ طريقةَ قراءته مرّةً، لا أن يُلاحق عشرَ شاشاتٍ ليضبط كلَّ واحدة.
@Riverpod(keepAlive: true)
class ReportView extends _$ReportView {
  static const String _prefKey = 'reports.view';

  @override
  ReportViewMode build() {
    unawaited(_load());
    return ReportViewMode.cards;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey);
    if (saved == ReportViewMode.table.name) state = ReportViewMode.table;
  }

  Future<void> set(ReportViewMode mode) async {
    if (state == mode) return;
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, mode.name);
  }
}

/// الوضعُ الفعّال بعد حساب عرض النافذة.
///
/// **الجدولُ لا يُعرض على نافذةٍ ضيّقة.** تقريرٌ بثلاثةَ عشرَ عموداً دون تسعمئة
/// بكسل لا يُقرأ: الأعمدةُ تنضغط حتى يفيض محتواها بشريطٍ أحمرَ مشطَّب على كلّ
/// سطر، وما بقي منها يُمرَّر أفقياً. فتبقى البطاقاتُ هناك مهما كان المحفوظ —
/// وتعود الخيارُ للمستخدم متى اتّسعت النافذة.
ReportViewMode effectiveReportView(BuildContext context, ReportViewMode mode) =>
    context.isCompact ? ReportViewMode.cards : mode;

/// مبدّلُ العرض في شريط التقرير.
class ReportViewSwitch extends StatelessWidget {
  const ReportViewSwitch({
    required this.mode,
    required this.onChanged,
    super.key,
  });

  final ReportViewMode mode;
  final ValueChanged<ReportViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: AppSegmentedPill<ReportViewMode>(
        dense: true,
        options: const [
          AppSegmentedOption(
            value: ReportViewMode.cards,
            icon: Icons.view_agenda_outlined,
            tooltip: 'بطاقات',
          ),
          AppSegmentedOption(
            value: ReportViewMode.table,
            icon: Icons.table_rows_outlined,
            tooltip: 'جدول',
          ),
        ],
        selected: mode,
        onChanged: onChanged,
      ),
    );
  }
}
