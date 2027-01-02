import 'package:flutter/material.dart';
import 'package:saydaliati/features/purchases/domain/expiry_month.dart';

/// ما اختاره صاحب المنتقي: تاريخٌ أو «بلا تاريخ».
class MonthYearPick {
  const MonthYearPick(this.date);

  /// `null` = اختار «بلا تاريخ» صراحةً.
  final DateTime? date;
}

/// منتقي انتهاءٍ بتقويمٍ حقيقي — الشكلُ الذي تعرفه اليدُ من كل تطبيق:
/// شبكةُ شهرٍ بأيام الأسبوع، أسهمُ تنقّلٍ بين الأشهر، ونقرُ السنة في
/// الترويسة يفتح شبكةَ سنواتٍ للقفز البعيد. نقرةُ اليوم تختار فوراً.
///
/// والحالةُ الصيدلانية الغالبة (المطبوعُ على العبوة شهرٌ وسنة فحسب) زرٌّ
/// واحد: «آخر ‹الشهر المعروض›» — انتقل إلى الشهر ثم انقره، بلا بحثٍ عن
/// يومٍ لم تذكره العبوة. و«بلا تاريخ» و«كتابة يدوية» باقيان.
///
/// يعيد `null` إن أُغلق بلا اختيار (Esc أو خارج النافذة)، و[MonthYearPick]
/// بتاريخٍ أو بـ`null` لـ«بلا تاريخ». التواريخ المنقضية تُنتقى عمداً:
/// الجرد يكشف المنتهي أيضاً، وتسجيلُه هو ما يُظهره في تقرير الصلاحية.
Future<MonthYearPick?> showMonthYearPicker(
  BuildContext context, {
  DateTime? initial,
  String? title,
}) => showDialog<MonthYearPick>(
  context: context,
  builder: (_) => _ExpiryCalendarDialog(initial: initial, title: title),
);

class _ExpiryCalendarDialog extends StatefulWidget {
  const _ExpiryCalendarDialog({this.initial, this.title});

  final DateTime? initial;
  final String? title;

  @override
  State<_ExpiryCalendarDialog> createState() => _ExpiryCalendarDialogState();
}

class _ExpiryCalendarDialogState extends State<_ExpiryCalendarDialog> {
  static final DateTime _first = DateTime(2000, 1, 1);
  static final DateTime _last = DateTime(2099, 12, 31);

  /// نقطةُ البداية — القيمةُ الحالية عند التعديل، وإلا الشهرُ نفسُه من
  /// السنة القادمة: أغلبُ ما على الرفّ ينتهي بعد عامٍ أو أكثر.
  late final DateTime _initial = () {
    final now = DateTime.now();
    final candidate =
        widget.initial ?? ExpiryMonth.endOf(now.year + 1, now.month);
    if (candidate.isBefore(_first)) return _first;
    if (candidate.isAfter(_last)) return _last;
    return candidate;
  }();

  /// الشهرُ المعروضُ الآن في التقويم — به يُسمّى زرُّ «آخر الشهر» ويُحسب.
  late DateTime _displayed = _initial;

  DateTime get _endOfDisplayed =>
      ExpiryMonth.endOf(_displayed.year, _displayed.month);

  static String _mmYyyy(DateTime d) =>
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// ما تقوله الترويسة: اليومُ المحدَّد كاملاً ما دام شهرُه معروضاً، فيُرى
  /// اليومُ الذي سيُحفظ لا الشهرُ وحده. وفي شهرٍ آخر لم يُختر منه يومٌ بعد
  /// يُسمّى الشهرُ المعروض.
  String get _headline =>
      _displayed.year == _initial.year && _displayed.month == _initial.month
          ? ExpiryMonth.format(_initial)
          : _mmYyyy(_displayed);

  final GlobalKey _calendarKey = GlobalKey();

  /// هل شبكةُ السنوات معروضةٌ الآن؟
  ///
  /// `CalendarDatePicker` يستدعي `onDateChanged` عند اختيار **سنة** كما عند
  /// نقر **يوم** (ينقل التحديد إلى اليوم نفسه من السنة الجديدة). فكان اختيارُ
  /// السنة يُغلق النافذة بتاريخٍ لم يُختَر — وغالباً بشهرٍ غير المقصود. ولا
  /// يُميَّز بين الحالتين إلا بما كان معروضاً لحظة النقر: شبكةُ السنوات
  /// (`YearPicker`) أم أيامُ الشهر. والشجرةُ لم يُعَد بناؤها بعدُ حين يصل
  /// الاستدعاء، فما فيها هو ما نقره المستخدم.
  bool _yearGridShown() {
    var found = false;
    void visit(Element e) {
      if (found) return;
      if (e.widget is YearPicker) {
        found = true;
        return;
      }
      e.visitChildren(visit);
    }

    _calendarKey.currentContext?.visitChildElements(visit);
    return found;
  }

  void _onDateChanged(DateTime d) {
    // اختيارُ سنة: يُنقَل العرضُ إليها فقط، ويبقى المنتقي مفتوحاً لاختيار
    // الشهر (بالأسهم) ثم اليوم أو «آخر الشهر».
    if (_yearGridShown()) {
      setState(() => _displayed = DateTime(d.year, d.month));
      return;
    }
    Navigator.of(context).pop(MonthYearPick(d));
  }

  /// **إطارُ منتقي التاريخ الافتراضي نفسه** (`showDatePicker`): الخلفية
  /// والزوايا والترويسة (عنوان صغير + سطر كبير) والفاصل والتقويم — من ثيم
  /// منتقي التاريخ لا قيمٍ مكتوبةٍ يدوياً، فيبقى توأمَه في الفاتح والداكن.
  /// والفرق الوحيد أزرار الأسفل الخاصة بالصلاحية.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dp = DatePickerTheme.of(context);
    final defaults = DatePickerTheme.defaults(context);
    final headerFg = dp.headerForegroundColor ?? defaults.headerForegroundColor;
    final helpStyle = (dp.headerHelpStyle ?? defaults.headerHelpStyle)
        ?.copyWith(color: headerFg);
    final headlineStyle =
        (dp.headerHeadlineStyle ?? defaults.headerHeadlineStyle)?.copyWith(
          color: headerFg,
        );

    return Dialog(
      backgroundColor: dp.backgroundColor ?? defaults.backgroundColor,
      elevation: dp.elevation ?? defaults.elevation,
      shadowColor: dp.shadowColor ?? defaults.shadowColor,
      surfaceTintColor: dp.surfaceTintColor ?? defaults.surfaceTintColor,
      shape: dp.shape ?? defaults.shape,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 360,
        // نافذةٌ قصيرة لا تقصّ الأزرار: يُمرَّر المحتوى بدل الفيضان.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // الترويسة: كترويسة منتقي التاريخ تماماً — العنوان أعلاها،
              // والشهر المعروض بخطٍّ كبير أسفلها.
              SizedBox(
                height: 120,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(widget.title ?? 'تاريخ الانتهاء', style: helpStyle),
                      Text(
                        _headline,
                        style: headlineStyle,
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
              ),
              Divider(
                height: 1,
                color: dp.dividerColor ?? defaults.dividerColor,
              ),
              CalendarDatePicker(
                key: _calendarKey,
                initialDate: _initial,
                firstDate: _first,
                lastDate: _last,
                currentDate: DateTime.now(),
                // نقرةُ اليوم تختار وتُغلق — لا زرّ «موافق» بعدها: التقويمُ
                // هنا منتقٍ سريع في منتصف إدخال فاتورة، لا نموذجُ إعدادات.
                // أمّا اختيارُ السنة فلا يُغلق (انظر [_onDateChanged]).
                onDateChanged: _onDateChanged,
                onDisplayedMonthChanged: (d) => setState(() => _displayed = d),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 12),
                child: OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  overflowAlignment: OverflowBarAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('كتابة يدوية'),
                    ),
                    TextButton(
                      onPressed: () =>
                          Navigator.of(context).pop(const MonthYearPick(null)),
                      style: TextButton.styleFrom(
                        foregroundColor: theme.colorScheme.onSurfaceVariant,
                      ),
                      child: const Text('بلا تاريخ'),
                    ),
                    // المطبوعُ على أغلب العبوات شهرٌ وسنة فحسب — والعُرفُ أن
                    // الدواء صالحٌ حتى نهاية شهره، فآخرُ الشهرِ المعروضِ زرٌّ
                    // واحد.
                    FilledButton.tonal(
                      onPressed: () =>
                          Navigator.of(context)
                              .pop(MonthYearPick(_endOfDisplayed)),
                      // باليوم صريحاً: يُرى أيُّ يومٍ سيُحفظ قبل النقر.
                      child: Text(
                          'آخر الشهر ${ExpiryMonth.format(_endOfDisplayed)}'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
