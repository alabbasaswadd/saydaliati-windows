import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/domain/price_change_period.dart'
    show kLevantMonthNames;
import 'package:saydaliati/features/purchases/domain/expiry_month.dart';

/// ما اختاره صاحب المنتقي: تاريخٌ أو «بلا تاريخ».
class MonthYearPick {
  const MonthYearPick(this.date);

  /// `null` = اختار «بلا تاريخ» صراحةً.
  final DateTime? date;
}

/// منتقي انتهاءٍ بخطوتين: السنةُ والشهر، ثم **اليوم** — لا الشهر وحده.
///
/// العبوةُ المطبوعُ عليها MM/YYYY تبقى نقرتين: شهرٌ ثم «آخر الشهر» (وهو
/// المُبرَز افتراضاً فـ Enter يكفي). والمطبوعُ عليها يومٌ بعينه صار يُنقَر
/// من شبكة أيام الشهر بدل «كتابة يدوية» إجباراً.
///
/// يعيد `null` إن أُغلق بلا اختيار (Esc أو خارج النافذة)، و[MonthYearPick]
/// بتاريخٍ أو بـ`null` لـ«بلا تاريخ».
///
/// الأشهرُ والأيام المنقضية تُلوَّن تحذيراً ولا تُمنَع: الجرد يكشف المنتهي
/// أيضاً، وتسجيلُه هو ما يُظهره في تقرير الصلاحية.
Future<MonthYearPick?> showMonthYearPicker(
  BuildContext context, {
  DateTime? initial,
  String? title,
}) => showDialog<MonthYearPick>(
  context: context,
  builder: (_) => _MonthYearDialog(initial: initial, title: title),
);

class _MonthYearDialog extends StatefulWidget {
  const _MonthYearDialog({this.initial, this.title});

  final DateTime? initial;
  final String? title;

  @override
  State<_MonthYearDialog> createState() => _MonthYearDialogState();
}

class _MonthYearDialogState extends State<_MonthYearDialog> {
  late final DateTime _now = DateTime.now();
  late final DateTime _today = DateTime(_now.year, _now.month, _now.day);

  /// السنة المعروضة — سنةُ القيمة الحالية، وإلا السنة القادمة: أغلب ما على
  /// الرفّ ينتهي بعد عام أو أكثر، فالسنة الجارية نقرةٌ إلى الوراء.
  late int _year = widget.initial?.year ?? _now.year + 1;

  /// الشهر المُبرَز بلوحة المفاتيح في خطوة الأشهر.
  late int _focusMonth = widget.initial?.month ?? 1;

  /// خطوة الأيام: الشهرُ المفتوح، و`null` = ما نزال في خطوة الأشهر.
  int? _dayMonth;

  /// اليوم المُبرَز بلوحة المفاتيح في خطوة الأيام.
  int _focusDay = 1;

  static const int _minYear = 2000;
  static const int _maxYear = 2099;

  int get _daysInMonth => ExpiryMonth.endOf(_year, _dayMonth ?? 1).day;

  void _openDays(int month) => setState(() {
    _dayMonth = month;
    // المُبرَز افتراضاً آخرُ الشهر (الحالة الشائعة: المطبوع MM/YYYY) —
    // أو يومُ القيمة الحالية إن كنا نعدّلها في شهرها نفسه.
    final initial = widget.initial;
    _focusDay =
        (initial != null && initial.year == _year && initial.month == month)
        ? initial.day
        : ExpiryMonth.endOf(_year, month).day;
  });

  void _backToMonths() => setState(() {
    _focusMonth = _dayMonth ?? _focusMonth;
    _dayMonth = null;
  });

  void _pickDay(int day) => Navigator.of(
    context,
  ).pop(MonthYearPick(DateTime(_year, _dayMonth!, day)));

  void _pickEndOfMonth() => Navigator.of(
    context,
  ).pop(MonthYearPick(ExpiryMonth.endOf(_year, _dayMonth!)));

  void _shiftYear(int delta) => setState(() {
    _year = (_year + delta).clamp(_minYear, _maxYear).toInt();
    if (_dayMonth != null) _focusDay = _focusDay.clamp(1, _daysInMonth);
  });

  /// لوحة المفاتيح — في الأشهر: الأسهم تتنقّل (وتعبر السنة عند الطرفين)،
  /// PageUp/PageDown للسنة، وEnter يفتح أيام الشهر. وفي الأيام: الأسهم
  /// باليوم والأسبوع، Enter يختار، وBackspace يرجع للأشهر.
  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final k = e.logicalKey;

    if (_dayMonth != null) {
      void moveDay(int d) => setState(
        () => _focusDay = (_focusDay + d).clamp(1, _daysInMonth).toInt(),
      );
      if (k == LogicalKeyboardKey.arrowLeft) {
        moveDay(rtl ? 1 : -1);
      } else if (k == LogicalKeyboardKey.arrowRight) {
        moveDay(rtl ? -1 : 1);
      } else if (k == LogicalKeyboardKey.arrowDown) {
        moveDay(7);
      } else if (k == LogicalKeyboardKey.arrowUp) {
        moveDay(-7);
      } else if (k == LogicalKeyboardKey.pageUp) {
        _shiftYear(1);
      } else if (k == LogicalKeyboardKey.pageDown) {
        _shiftYear(-1);
      } else if (k == LogicalKeyboardKey.backspace) {
        _backToMonths();
      } else if (k == LogicalKeyboardKey.enter ||
          k == LogicalKeyboardKey.numpadEnter) {
        _pickDay(_focusDay);
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }

    void move(int d) {
      var m = _focusMonth + d;
      var y = _year;
      if (m < 1) {
        m += 12;
        y--;
      } else if (m > 12) {
        m -= 12;
        y++;
      }
      setState(() {
        _focusMonth = m;
        _year = y.clamp(_minYear, _maxYear).toInt();
      });
    }

    if (k == LogicalKeyboardKey.arrowLeft) {
      move(rtl ? 1 : -1);
    } else if (k == LogicalKeyboardKey.arrowRight) {
      move(rtl ? -1 : 1);
    } else if (k == LogicalKeyboardKey.arrowDown) {
      move(6);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      move(-6);
    } else if (k == LogicalKeyboardKey.pageUp) {
      _shiftYear(1);
    } else if (k == LogicalKeyboardKey.pageDown) {
      _shiftYear(-1);
    } else if (k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter) {
      _openDays(_focusMonth);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inDays = _dayMonth != null;

    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: AlertDialog(
        title: Row(
          children: [
            if (inDays)
              IconButton(
                tooltip: 'رجوع إلى الأشهر (Backspace)',
                icon: const Icon(Icons.arrow_forward),
                onPressed: _backToMonths,
              ),
            Expanded(
              child: Text(
                inDays
                    ? '${kLevantMonthNames[_dayMonth! - 1]} $_year — اختر اليوم'
                    : (widget.title ?? 'تاريخ الانتهاء'),
              ),
            ),
          ],
        ),
        contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _yearBar(theme),
              const SizedBox(height: AppSpacing.md),
              if (inDays) _daysGrid(theme) else _monthsGrid(theme),
              const SizedBox(height: AppSpacing.sm),
              Text(
                inDays
                    ? 'الأسهم للتنقّل · Enter للاختيار · Backspace للرجوع'
                    : 'الأسهم للتنقّل · PageUp/PageDown للسنة · Enter للأيام',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.hintColor,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('كتابة يدوية'),
          ),
          if (inDays)
            // المطبوعُ على أغلب العبوات شهرٌ وسنة فحسب — فآخرُ الشهر زرٌّ
            // واحد بارز لا بحثٌ عن الرقم في الشبكة.
            FilledButton.tonal(
              onPressed: _pickEndOfMonth,
              child: Text('آخر الشهر ($_daysInMonth)'),
            ),
          OutlinedButton(
            onPressed: () =>
                Navigator.of(context).pop(const MonthYearPick(null)),
            child: const Text('بلا تاريخ'),
          ),
        ],
      ),
    );
  }

  // ── السنة ──
  Widget _yearBar(ThemeData theme) {
    Widget yearChip(int y) {
      final active = y == _year;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ChoiceChip(
          label: Text('$y'),
          selected: active,
          showCheckmark: false,
          onSelected: (_) => setState(() {
            _year = y;
            if (_dayMonth != null) {
              _focusDay = _focusDay.clamp(1, _daysInMonth);
            }
          }),
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // في العربية الزمن يتقدّم نحو اليسار: السابقة على اليمين وسهمها
        // يشير يميناً، والتالية على اليسار وسهمها يساراً. `chevron_*`
        // تنعكس من تلقائها في RTL، فيُثبَّت اتجاهها هنا لتُرسَم كما كُتبت.
        IconButton(
          tooltip: 'السنة السابقة',
          icon: const Directionality(
            textDirection: TextDirection.ltr,
            child: Icon(Icons.chevron_right),
          ),
          onPressed: _year > _minYear ? () => _shiftYear(-1) : null,
        ),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                yearChip(_year - 1),
                yearChip(_year),
                yearChip(_year + 1),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: 'السنة التالية',
          icon: const Directionality(
            textDirection: TextDirection.ltr,
            child: Icon(Icons.chevron_left),
          ),
          onPressed: _year < _maxYear ? () => _shiftYear(1) : null,
        ),
      ],
    );
  }

  // ── الأشهر ──
  Widget _monthsGrid(ThemeData theme) {
    final scheme = theme.colorScheme;
    final selected = widget.initial;
    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: 4,
      mainAxisSpacing: AppSpacing.sm,
      crossAxisSpacing: AppSpacing.sm,
      childAspectRatio: 1.7,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var m = 1; m <= 12; m++)
          () {
            final isSelected =
                selected != null &&
                selected.year == _year &&
                selected.month == m;
            final focused = m == _focusMonth;
            final past = ExpiryMonth.endOf(_year, m).isBefore(_today);
            final fg = isSelected
                ? scheme.onPrimary
                : past
                ? scheme.error
                : scheme.onSurface;
            return Material(
              color: isSelected
                  ? scheme.primary
                  : past
                  ? scheme.errorContainer.withValues(alpha: 0.35)
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.brSm,
                side: focused
                    ? BorderSide(color: scheme.primary, width: 2)
                    : BorderSide.none,
              ),
              child: InkWell(
                borderRadius: AppRadius.brSm,
                onTap: () => _openDays(m),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            m.toString().padLeft(2, '0'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: fg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            kLevantMonthNames[m - 1],
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }(),
      ],
    );
  }

  // ── الأيام ──
  Widget _daysGrid(ThemeData theme) {
    final scheme = theme.colorScheme;
    final selected = widget.initial;
    final days = _daysInMonth;
    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: 7,
      mainAxisSpacing: AppSpacing.xs,
      crossAxisSpacing: AppSpacing.xs,
      childAspectRatio: 1.25,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var d = 1; d <= days; d++)
          () {
            final isSelected =
                selected != null &&
                selected.year == _year &&
                selected.month == _dayMonth &&
                selected.day == d;
            final focused = d == _focusDay;
            final past = DateTime(_year, _dayMonth!, d).isBefore(_today);
            final fg = isSelected
                ? scheme.onPrimary
                : past
                ? scheme.error
                : scheme.onSurface;
            return Material(
              color: isSelected
                  ? scheme.primary
                  : past
                  ? scheme.errorContainer.withValues(alpha: 0.35)
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.brSm,
                side: focused
                    ? BorderSide(color: scheme.primary, width: 2)
                    : BorderSide.none,
              ),
              child: InkWell(
                borderRadius: AppRadius.brSm,
                onTap: () => _pickDay(d),
                child: Center(
                  child: Text(
                    '$d',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            );
          }(),
      ],
    );
  }
}
