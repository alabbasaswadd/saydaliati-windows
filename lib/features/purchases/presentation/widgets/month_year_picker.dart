import 'package:flutter/material.dart';
import 'package:saydaliati/features/catalog/domain/price_change_period.dart'
    show kLevantMonthNames;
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
    final candidate = widget.initial ?? ExpiryMonth.endOf(now.year + 1, now.month);
    if (candidate.isBefore(_first)) return _first;
    if (candidate.isAfter(_last)) return _last;
    return candidate;
  }();

  /// الشهرُ المعروضُ الآن في التقويم — به يُسمّى زرُّ «آخر الشهر» ويُحسب.
  late DateTime _displayed = _initial;

  DateTime get _endOfDisplayed =>
      ExpiryMonth.endOf(_displayed.year, _displayed.month);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title ?? 'تاريخ الانتهاء'),
      contentPadding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      content: SizedBox(
        // عرضُ تقويم ماتيريال الطبيعي — أضيقُ منه يقصّ الترويسة.
        width: 330,
        child: CalendarDatePicker(
          initialDate: _initial,
          firstDate: _first,
          lastDate: _last,
          // نقرةُ اليوم تختار وتُغلق — لا زرّ «موافق» بعدها: التقويمُ هنا
          // منتقٍ سريع في منتصف إدخال فاتورة، لا نموذجُ إعدادات.
          onDateChanged: (d) =>
              Navigator.of(context).pop(MonthYearPick(d)),
          onDisplayedMonthChanged: (d) => setState(() => _displayed = d),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('كتابة يدوية'),
        ),
        // المطبوعُ على أغلب العبوات شهرٌ وسنة فحسب — والعُرفُ أن الدواء
        // صالحٌ حتى نهاية شهره، فآخرُ الشهرِ المعروضِ زرٌّ واحد.
        FilledButton.tonal(
          onPressed: () =>
              Navigator.of(context).pop(MonthYearPick(_endOfDisplayed)),
          child: Text(
            'آخر ${kLevantMonthNames[_displayed.month - 1]} '
            '(${_endOfDisplayed.day})',
          ),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(const MonthYearPick(null)),
          child: const Text('بلا تاريخ'),
        ),
      ],
    );
  }
}
