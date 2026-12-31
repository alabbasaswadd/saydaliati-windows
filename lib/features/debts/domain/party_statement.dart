import 'package:saydaliati/features/debts/domain/party_debt.dart';

/// مصدر الحركة — يطابق `LedgerRefTypeEnum` بالباك.
enum PartyEntryKind {
  sale(1),
  purchase(2),
  payment(3),
  openingBalance(4),
  saleReturn(5);

  const PartyEntryKind(this.wire);

  final int wire;

  static PartyEntryKind fromWire(int? wire) => values.firstWhere(
        (k) => k.wire == wire,
        orElse: () => PartyEntryKind.payment,
      );
}

/// حركةٌ في كشف طرف، بالعملة الأساسية.
class PartyStatementEntry {
  const PartyStatementEntry({
    required this.id,
    required this.date,
    required this.note,
    required this.kind,
    required this.debit,
    required this.credit,
    required this.balance,
    this.currencyCode,
    this.settled = false,
  });

  final String id;
  final DateTime date;
  final String note;
  final PartyEntryKind kind;
  final double debit;
  final double credit;

  /// الرصيد بعد الحركة — موجبٌ يعني «مستحقّ» في الاتجاهين، كصفحة الديون.
  final double balance;
  final String? currencyCode;

  /// فاتورةٌ دُفعت لحظةَ إصدارها، أو سدادُها — زوجٌ صافيه صفر يُعرض في الكشف
  /// ولا يمسّ الرصيد ولا الديون المفتوحة.
  final bool settled;
}

/// كشف طرف (عميل/مورّد) من حسابه في دفتر الأستاذ.
class PartyStatement {
  const PartyStatement({
    required this.partyType,
    required this.partyName,
    required this.openingBalance,
    required this.closingBalance,
    required this.entries,
  });

  /// الخادم يرسل الرصيد باصطلاح الأستاذ (رصيد المورّد سالب)، فيُقلَب للمورّد
  /// ليُقرأ كما في صفحة الديون: الموجبُ مستحقٌّ عليه لنا، أو علينا له.
  factory PartyStatement.fromJson(PartyType type, Map<String, dynamic> j) {
    final sign = type == PartyType.customer ? 1.0 : -1.0;
    // `+ 0.0` يمحو «سالب الصفر» الذي يُطبع «-0».
    double signed(Object? v) => sign * ((v ?? 0) as num).toDouble() + 0.0;

    final entries = [
      for (final e in ((j['entries'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>())
        _entry(e, signed),
    ];
    final closing = signed(j['balance']);
    // الخادم يُدخل الرصيد السابق في المتراكم ولا يرسله وحده، فيُستخرَج من
    // أوّل حركة.
    final opening = entries.isEmpty
        ? closing
        : entries.first.balance -
            sign * (entries.first.debit - entries.first.credit);
    return PartyStatement(
      partyType: type,
      partyName: (j['partyName'] ?? '').toString(),
      openingBalance: opening.abs() < 0.005 ? 0 : opening,
      closingBalance: closing,
      entries: entries,
    );
  }

  static PartyStatementEntry _entry(
    Map<String, dynamic> e,
    double Function(Object?) signed,
  ) {
    final amount = ((e['amount'] ?? 0) as num).toDouble();
    final isDebit = e['direction'] == 1;
    return PartyStatementEntry(
      id: (e['id'] ?? '').toString(),
      date: DateTime.tryParse('${e['occurredOn']}') ?? DateTime(1970),
      note: (e['note'] ?? '').toString(),
      kind: PartyEntryKind.fromWire((e['refType'] as num?)?.toInt()),
      debit: isDebit ? amount : 0,
      credit: isDebit ? 0 : amount,
      balance: signed(e['runningBalance']),
      currencyCode: e['currencyCode'] as String?,
      settled: e['settled'] == true,
    );
  }

  final PartyType partyType;
  final String partyName;
  final double openingBalance;
  final double closingBalance;
  final List<PartyStatementEntry> entries;
}

/// فاتورةٌ (أو قيدُ دين) لم تُسدَّد كلُّها.
class OpenDebt {
  const OpenDebt({
    required this.date,
    required this.note,
    required this.amount,
    required this.remaining,
    required this.ageDays,
  });

  final DateTime date;
  final String note;
  final double amount;
  final double remaining;
  final int ageDays;
}

/// ما بقي مفتوحاً من فواتير الطرف، الأقدمُ أوّلاً.
///
/// الدفعة تُسجَّل على رصيد الطرف كلِّه لا على فاتورةٍ بعينها، فتُوزَّع هنا على
/// **الأقدم فالأقدم**. ويُستثنى المرتجع: بيانُه يحمل رقم فاتورته، فيُخصم منها
/// أوّلاً، وما زاد عن المتبقّي منها يُوزَّع كالدفعات.
///
/// يلزمها الكشفُ **كاملاً بلا فترة**: فترةٌ مقصوصة تُسقط ديناً أو سداداً.
List<OpenDebt> openDebtsOf(PartyStatement statement, {DateTime? now}) {
  final isCustomer = statement.partyType == PartyType.customer;
  final charges = <({PartyStatementEntry entry, double amount})>[];
  final remaining = <double>[];
  final returns = <(String?, double)>[];
  var pool = 0.0;

  for (final e in statement.entries) {
    if (e.settled) continue;
    final charge = isCustomer ? e.debit : e.credit;
    final settled = isCustomer ? e.credit : e.debit;
    if (charge > 0) {
      charges.add((entry: e, amount: charge));
      remaining.add(charge);
    }
    if (settled > 0) {
      if (e.kind == PartyEntryKind.saleReturn) {
        returns.add((_invoiceNumber(e.note), settled));
      } else {
        pool += settled;
      }
    }
  }

  for (final (number, amount) in returns) {
    final i = number == null
        ? -1
        : charges.indexWhere((c) =>
            (c.entry.kind == PartyEntryKind.sale ||
                c.entry.kind == PartyEntryKind.purchase) &&
            _invoiceNumber(c.entry.note) == number);
    final own = i < 0 ? 0.0 : (amount < remaining[i] ? amount : remaining[i]);
    if (i >= 0) remaining[i] -= own;
    pool += amount - own;
  }

  final order = [for (var i = 0; i < charges.length; i++) i]
    ..sort((a, b) {
      final byDate = charges[a].entry.date.compareTo(charges[b].entry.date);
      return byDate != 0 ? byDate : a.compareTo(b);
    });
  final open = <OpenDebt>[];
  for (final i in order) {
    final paid = pool < remaining[i] ? pool : remaining[i];
    pool -= paid;
    final left = remaining[i] - paid;
    if (left < 0.005) continue;
    final e = charges[i].entry;
    open.add(OpenDebt(
      date: e.date,
      note: e.note,
      amount: charges[i].amount,
      remaining: left,
      ageDays: _daysBetween(e.date, now ?? DateTime.now()),
    ));
  }
  return open;
}

/// رقم الفاتورة من بيانٍ ولّده الخادم («… رقم 12»). بيانٌ كتبه المستخدم بيده
/// لا يحمله، فيُعاد `null` ويُعامَل مرتجعُها كدفعة.
String? _invoiceNumber(String note) =>
    RegExp(r'^قيد .*رقم (\d+)$').firstMatch(note.trim())?.group(1);

int _daysBetween(DateTime from, DateTime to) {
  final a = from.toLocal();
  final b = to.toLocal();
  // UTC بمكوّنات اليوم المحلّي: يومٌ بلا توقيتٍ صيفيّ يُنقصه ساعة.
  final days = DateTime.utc(b.year, b.month, b.day)
      .difference(DateTime.utc(a.year, a.month, a.day))
      .inDays;
  return days < 0 ? 0 : days;
}

/// شرائح أعمار الديون.
enum AgeBucket {
  upTo30('0–30 يوم'),
  upTo60('31–60 يوم'),
  upTo90('61–90 يوم'),
  over90('أكثر من 90');

  const AgeBucket(this.label);

  final String label;

  static AgeBucket of(int days) => switch (days) {
        <= 30 => upTo30,
        <= 60 => upTo60,
        <= 90 => upTo90,
        _ => over90,
      };
}

Map<AgeBucket, double> agingOf(Iterable<OpenDebt> open) {
  final out = {for (final b in AgeBucket.values) b: 0.0};
  for (final d in open) {
    final b = AgeBucket.of(d.ageDays);
    out[b] = out[b]! + d.remaining;
  }
  return out;
}
