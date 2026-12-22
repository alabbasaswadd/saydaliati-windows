/// الأشهر الميلادية بأسمائها المشرقية — آذار لا مارس، كما تقرأ النشرة وكما
/// يقولها الصيدلي.
const List<String> kLevantMonthNames = [
  'كانون الثاني',
  'شباط',
  'آذار',
  'نيسان',
  'أيّار',
  'حزيران',
  'تمّوز',
  'آب',
  'أيلول',
  'تشرين الأوّل',
  'تشرين الثاني',
  'كانون الأوّل',
];

/// Which window of the price-change log is being read.
enum PriceChangePeriodKind {
  /// Today, from local midnight. The screen's default — the question a
  /// pharmacist opens it with is «ما الذي تغيّر اليوم».
  today,

  /// The week in progress, from Saturday — the same first day
  /// `ReportPeriod.week` uses, so «هذا الأسبوع» means one thing app-wide.
  thisWeek,

  /// The calendar month in progress, from its first day.
  thisMonth,

  /// A named calendar month: آب ٢٠٢٦.
  month,
}

/// A window over the log, as whole local days and whole calendar months.
///
/// The bounds are **local**: a month is the pharmacist's month, starting at
/// their own midnight, because that is what «آب» means to the person reading
/// the screen. They are converted to UTC only on the way to the API, which is
/// the one place the wire's timezone matters.
///
/// Half-open `[start, end)`, the same shape `ReportPeriod` uses, so a day is
/// `[today, tomorrow)` and never has to name its own last millisecond.
///
/// Calendar months, not rolling thirty-day spans: the server keeps whole
/// months for exactly this reason, so «آب» is August from its first day to its
/// last rather than whatever part of it fell inside a window.
class PriceChangePeriod {
  const PriceChangePeriod._(this.kind, this.start, this.end);

  final PriceChangePeriodKind kind;

  /// Inclusive local start.
  final DateTime start;

  /// Exclusive local end.
  final DateTime end;

  factory PriceChangePeriod.today([DateTime? now]) {
    final n = now ?? DateTime.now();
    final midnight = DateTime(n.year, n.month, n.day);
    return PriceChangePeriod._(
      PriceChangePeriodKind.today,
      midnight,
      midnight.add(const Duration(days: 1)),
    );
  }

  factory PriceChangePeriod.thisWeek([DateTime? now]) {
    final n = now ?? DateTime.now();
    final midnight = DateTime(n.year, n.month, n.day);
    // السبت أول الأسبوع (Sat=6 → 0، Sun=7 → 1 … Fri=5 → 6).
    final offset = (midnight.weekday + 1) % 7;
    final saturday = midnight.subtract(Duration(days: offset));
    return PriceChangePeriod._(
      PriceChangePeriodKind.thisWeek,
      saturday,
      saturday.add(const Duration(days: 7)),
    );
  }

  factory PriceChangePeriod.thisMonth([DateTime? now]) {
    final n = now ?? DateTime.now();
    return PriceChangePeriod._(
      PriceChangePeriodKind.thisMonth,
      DateTime(n.year, n.month),
      DateTime(n.year, n.month + 1),
    );
  }

  /// A specific calendar month. `DateTime(y, m + 1)` rolls the year over on
  /// its own, so December needs no special case.
  factory PriceChangePeriod.month(int year, int month) => PriceChangePeriod._(
        PriceChangePeriodKind.month,
        DateTime(year, month),
        DateTime(year, month + 1),
      );

  /// What the chip says: «اليوم», «هذا الشهر», «آب ٢٠٢٦».
  String get label => switch (kind) {
        PriceChangePeriodKind.today => 'اليوم',
        PriceChangePeriodKind.thisWeek => 'هذا الأسبوع',
        PriceChangePeriodKind.thisMonth => 'هذا الشهر',
        PriceChangePeriodKind.month => monthLabel(start.year, start.month),
      };

  /// «آب ٢٠٢٦». The year is always said: a month name alone is ambiguous the
  /// moment the log holds more than one year of them.
  static String monthLabel(int year, int month) =>
      '${kLevantMonthNames[month - 1]} $year';

  /// The window as the API wants it — UTC, ISO-8601.
  String get fromUtcIso => start.toUtc().toIso8601String();
  String get toUtcIso => end.toUtc().toIso8601String();

  /// The last [count] calendar months, newest first, starting from the one in
  /// progress — the server's retention window, so every one of them can hold
  /// rows rather than being an option that is always empty.
  static List<PriceChangePeriod> recentMonths(int count, [DateTime? now]) {
    final n = now ?? DateTime.now();
    return [
      for (var back = 0; back < count; back++)
        () {
          // Normalising through DateTime handles the year rollover for us.
          final m = DateTime(n.year, n.month - back);
          return PriceChangePeriod.month(m.year, m.month);
        }(),
    ];
  }

  /// Same window, so the chip and the list agree on what is selected.
  bool sameAs(PriceChangePeriod other) =>
      kind == other.kind && start == other.start;
}
