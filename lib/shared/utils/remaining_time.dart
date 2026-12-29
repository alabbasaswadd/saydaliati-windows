/// المدّة المتبقّية بلغةٍ تُقرأ: «1 يوم»، «30 يوم»، «2 شهر و 20 يوم»،
/// «1 سنة و 3 أشهر».
///
/// حتى ٣٠ يوماً تُقال بالأيام، وما فوقها بأشهر التقويم الفعلية ابتداءً من
/// [now] لا بأشهرٍ من ٣٠ يوماً — تلك تنحرف أياماً كلّما بعد التاريخ. وفوق
/// السنة تُطوى الأيام: لا قرار يُبنى عليها.
///
/// السالب مدّةٌ مضت: «منذ 5 أيام».
String remainingTimeLabel(int daysLeft, {DateTime? now}) {
  if (daysLeft == 0) return 'اليوم';
  final n = now ?? DateTime.now();
  // UTC: فرقُ الأيام لا يتأثّر بالتوقيت الصيفي.
  final today = DateTime.utc(n.year, n.month, n.day);
  final other = today.add(Duration(days: daysLeft));
  return daysLeft < 0
      ? 'منذ ${_span(other, today)}'
      : _span(today, other);
}

String _span(DateTime from, DateTime to) {
  final totalDays = to.difference(from).inDays;
  if (totalDays <= 30) return _count(totalDays, 'يوم', 'أيام');

  var months = (to.year - from.year) * 12 + to.month - from.month;
  if (_addMonths(from, months).isAfter(to)) months--;
  final days = to.difference(_addMonths(from, months)).inDays;
  final years = months ~/ 12;
  final restMonths = months % 12;

  return [
    if (years > 0) _count(years, 'سنة', 'سنوات'),
    if (restMonths > 0) _count(restMonths, 'شهر', 'أشهر'),
    if (years == 0 && days > 0) _count(days, 'يوم', 'أيام'),
  ].join(' و ');
}

String _count(int n, String one, String plural) =>
    '$n ${n >= 3 && n <= 10 ? plural : one}';

/// اليوم يُقصَر على آخر الشهر: ٣١ كانون الثاني + شهر = ٢٨ شباط.
DateTime _addMonths(DateTime d, int months) {
  final lastDay = DateTime.utc(d.year, d.month + months + 1, 0).day;
  return DateTime.utc(
      d.year, d.month + months, d.day > lastDay ? lastDay : d.day);
}
