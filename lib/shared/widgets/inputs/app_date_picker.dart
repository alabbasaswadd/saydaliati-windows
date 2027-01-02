import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/purchases/presentation/widgets/month_year_picker.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// **منتقي التاريخ الوحيد في البرنامج** — لا `showDatePicker` مباشرةً في أيّ
/// شاشة.
///
/// تقويم ماتيريال الافتراضي: يفتح على [initial] — أو **اليوم** إن لم يُعطَ —
/// واليومُ الحالي مُعلَّم دائماً، ومنه يُختار اليوم، والشهر بالسهمين، والسنة
/// بالضغط على عنوان «الشهر السنة» أعلاه. يُقصّ [initial] إلى المدى المسموح
/// فلا ينهار المنتقي بقيمة قديمة خارجه.
Future<DateTime?> showAppDatePicker(
  BuildContext context, {
  DateTime? initial,
  DateTime? firstDate,
  DateTime? lastDate,
  String? helpText,
}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final first = _dateOnly(firstDate ?? DateTime(2000));
  final last = _dateOnly(lastDate ?? DateTime(now.year + 15, 12, 31));
  var start = _dateOnly(initial ?? today);
  if (start.isBefore(first)) start = first;
  if (start.isAfter(last)) start = last;
  return showDatePicker(
    context: context,
    initialDate: start,
    firstDate: first,
    lastDate: last,
    currentDate: today,
    initialEntryMode: DatePickerEntryMode.calendar,
    initialDatePickerMode: DatePickerMode.day,
    helpText: helpText ?? 'اختر التاريخ',
    cancelText: 'إلغاء',
    confirmText: 'موافق',
  );
}

/// فترة «من — إلى» بمنتقيين متتاليين من [showAppDatePicker] نفسه — لا منتقي
/// المدى الخاصّ (يملأ الشاشة، ولا اختيارَ سنةٍ فيه إلا بالتمرير شهراً شهراً).
/// «إلى» لا يسبق «من». الإلغاء في أيّ خطوة يُلغي الكلّ.
Future<DateTimeRange?> showAppDateRangePicker(
  BuildContext context, {
  DateTimeRange? initial,
  DateTime? firstDate,
  DateTime? lastDate,
}) async {
  final from = await showAppDatePicker(
    context,
    initial: initial?.start,
    firstDate: firstDate,
    lastDate: lastDate,
    helpText: 'من تاريخ',
  );
  if (from == null || !context.mounted) return null;
  final prevEnd = initial?.end;
  final to = await showAppDatePicker(
    context,
    initial: prevEnd != null && !prevEnd.isBefore(from) ? prevEnd : from,
    firstDate: from,
    lastDate: lastDate,
    helpText: 'إلى تاريخ',
  );
  if (to == null) return null;
  return DateTimeRange(start: from, end: to);
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// اليومُ الذي اختاره المستخدم **بساعة [timeSource]** (أو بساعة الآن إن لم
/// تُعطَ).
///
/// منتقي التاريخ يُرجع منتصفَ ليل اليوم المختار، فكانت كلُّ فاتورةٍ أو
/// مرتجعٍ أو مصروفٍ غُيِّر تاريخه — ولو أُعيد اختيارُ اليوم نفسه — يُحفظ
/// في الساعة 00:00، فيختلط ترتيبُ الحركات في الكشوف والتقارير. والساعةُ
/// على اليوم الحالي لا تتجاوز الآن: لا حركةَ بوقتٍ لم يأتِ بعد.
DateTime withTimeOf(DateTime day, DateTime? timeSource) {
  final now = DateTime.now();
  final t = timeSource ?? now;
  final combined =
      DateTime(day.year, day.month, day.day, t.hour, t.minute, t.second);
  return combined.isAfter(now) && _dateOnly(day) == _dateOnly(now)
      ? now
      : combined;
}

/// A date field that opens the unified date picker ([showAppDatePicker]).
/// Read-only text showing the selected date; tapping picks a new one.
///
/// [monthYear] = حقل **صلاحية**: يفتح منتقي الصلاحية (كالجرد) ويعرض التاريخ
/// يوماً/شهراً/سنة دائماً — يُرى اليومُ الذي حُفظ ولو كان آخرَ الشهر. و«بلا
/// تاريخ» في المنتقي يستدعي [onCleared] إن وُجد.
class AppDatePicker extends StatelessWidget {
  const AppDatePicker({
    required this.value,
    required this.onChanged,
    this.label,
    this.hint,
    this.isRequired = false,
    this.enabled = true,
    this.firstDate,
    this.lastDate,
    this.monthYear = false,
    this.onCleared,
    super.key,
  });

  /// حقل صلاحية بالشهر والسنة.
  const AppDatePicker.expiry({
    required this.value,
    required this.onChanged,
    this.label,
    this.hint,
    this.isRequired = false,
    this.enabled = true,
    this.onCleared,
    super.key,
  })  : monthYear = true,
        firstDate = null,
        lastDate = null;

  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final String? label;
  final String? hint;
  final bool isRequired;
  final bool enabled;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool monthYear;
  final VoidCallback? onCleared;

  Future<void> _pick(BuildContext context) async {
    if (monthYear) {
      final pick = await showMonthYearPicker(
        context,
        initial: value,
        title: label,
      );
      if (pick == null) return;
      final d = pick.date;
      if (d == null) {
        onCleared?.call();
      } else {
        onChanged(d);
      }
      return;
    }
    final picked = await showAppDatePicker(
      context,
      initial: value,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: label,
    );
    // تُحفظ ساعةُ القيمة السابقة (أو الآن) — انظر [withTimeOf].
    if (picked != null) onChanged(withTimeOf(picked, value));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = value == null
        ? (hint ?? '')
        : monthYear
            ? Formatters.expiry(value!)
            : AppDate.ymd(value!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          RichText(
            text: TextSpan(
              text: label,
              style: theme.textTheme.labelLarge,
              children: [
                if (isRequired)
                  TextSpan(
                    text: ' *',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: theme.colorScheme.error),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        InkWell(
          onTap: enabled ? () => _pick(context) : null,
          borderRadius: AppRadius.brMd,
          child: InputDecorator(
            decoration: InputDecoration(
              prefixIcon: Icon(monthYear
                  ? Icons.event_outlined
                  : Icons.calendar_today_outlined),
            ),
            child: Text(
              text,
              style: value == null
                  ? theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor)
                  : theme.textTheme.bodyMedium,
            ),
          ),
        ),
      ],
    );
  }
}
