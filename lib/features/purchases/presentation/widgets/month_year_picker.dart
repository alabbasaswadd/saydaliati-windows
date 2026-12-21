import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/domain/price_change_period.dart'
    show kLevantMonthNames;
import 'package:saydaliati/features/purchases/domain/expiry_month.dart';

/// ما اختاره صاحب المنتقي: تاريخٌ (آخر يوم في الشهر) أو «بلا تاريخ».
class MonthYearPick {
  const MonthYearPick(this.date);

  /// `null` = اختار «بلا تاريخ» صراحةً.
  final DateTime? date;
}

/// منتقي انتهاءٍ بالشهر والسنة — نقرتان بدل الكتابة: السنة ثم الشهر.
///
/// يعيد `null` إن أُغلق بلا اختيار (Esc أو خارج النافذة)، و[MonthYearPick]
/// بتاريخٍ أو بـ`null` لـ«بلا تاريخ».
///
/// الشهر يُخزَّن آخرَ يومٍ فيه (انظر [ExpiryMonth]). والأشهر المنقضية تُلوَّن
/// تحذيراً ولا تُمنَع: الجرد يكشف المنتهي أيضاً، وتسجيله هو ما يُظهره في
/// تقرير الصلاحية.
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

  /// السنة المعروضة — سنةُ القيمة الحالية، وإلا السنة القادمة: أغلب ما على
  /// الرفّ ينتهي بعد عام أو أكثر، فالسنة الجارية نقرةٌ إلى الوراء.
  late int _year = widget.initial?.year ?? _now.year + 1;

  /// الشهر المُبرَز بلوحة المفاتيح.
  late int _focusMonth = widget.initial?.month ?? 1;

  static const int _minYear = 2000;
  static const int _maxYear = 2099;

  void _pick(int month) =>
      Navigator.of(context).pop(MonthYearPick(ExpiryMonth.endOf(_year, month)));

  void _shiftYear(int delta) =>
      setState(() => _year = (_year + delta).clamp(_minYear, _maxYear).toInt());

  /// لوحة المفاتيح: الأسهم تتنقّل بين الأشهر (وتعبر السنة عند الطرفين)،
  /// وPageUp/PageDown تغيّران السنة، وEnter يختار.
  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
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

    final k = e.logicalKey;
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
      _pick(_focusMonth);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = widget.initial;

    Widget yearChip(int y) {
      final active = y == _year;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ChoiceChip(
          label: Text('$y'),
          selected: active,
          showCheckmark: false,
          onSelected: (_) => setState(() => _year = y),
        ),
      );
    }

    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: AlertDialog(
        title: Text(widget.title ?? 'تاريخ الانتهاء'),
        contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── السنة ──
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // في العربية الزمن يتقدّم نحو اليسار: السابقة على اليمين
                  // وسهمها يشير يميناً، والتالية على اليسار وسهمها يساراً.
                  // `chevron_*` تنعكس من تلقائها في RTL، فيُثبَّت اتجاهها
                  // هنا لتُرسَم كما كُتبت.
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
              ),
              const SizedBox(height: AppSpacing.md),
              // ── الأشهر ──
              GridView.count(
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
                      final past = ExpiryMonth.endOf(
                        _year,
                        m,
                      ).isBefore(DateTime(_now.year, _now.month, _now.day));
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
                            : scheme.surfaceContainerHighest.withValues(
                                alpha: 0.6,
                              ),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.brSm,
                          side: focused
                              ? BorderSide(color: scheme.primary, width: 2)
                              : BorderSide.none,
                        ),
                        child: InkWell(
                          borderRadius: AppRadius.brSm,
                          onTap: () => _pick(m),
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
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            color: fg,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    Text(
                                      kLevantMonthNames[m - 1],
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: fg),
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
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'الأسهم للتنقّل · PageUp/PageDown للسنة · Enter للاختيار',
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
          OutlinedButton(
            onPressed: () =>
                Navigator.of(context).pop(const MonthYearPick(null)),
            child: const Text('بلا تاريخ'),
          ),
        ],
      ),
    );
  }
}
