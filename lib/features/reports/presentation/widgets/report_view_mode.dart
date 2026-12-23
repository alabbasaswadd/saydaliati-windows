import 'dart:async';

import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/core/theme/app_breakpoints.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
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
      child: SegmentedButton<ReportViewMode>(
        segments: const [
          ButtonSegment(
            value: ReportViewMode.cards,
            icon: Icon(Icons.view_agenda_outlined, size: 18),
            tooltip: 'بطاقات',
          ),
          ButtonSegment(
            value: ReportViewMode.table,
            icon: Icon(Icons.table_rows_outlined, size: 18),
            tooltip: 'جدول',
          ),
        ],
        selected: {mode},
        showSelectedIcon: false,
        onSelectionChanged: (s) => onChanged(s.first),
        style: const ButtonStyle(
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}
