import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/debts/data/debt_remote_data_source.dart';
import 'package:saydaliati/features/debts/debt_providers.dart';
import 'package:saydaliati/features/debts/domain/party_debt.dart';
import 'package:saydaliati/features/debts/domain/party_statement.dart';
import 'package:saydaliati/features/debts/presentation/pages/debts_page.dart';

final _now = DateTime(2026, 12, 29, 12);

/// ردُّ `Ledger/statement` كما يبنيه الخادم: متراكمٌ باصطلاح الأستاذ.
/// `(قبل كم يوم، مدين، دائن، نوع المصدر، البيان)`.
Map<String, dynamic> _json(
  List<(int, double, double, int, String)> rows, {
  double opening = 0,
  DateTime? now,
}) {
  var running = opening;
  return {
    'partyName': 'طرف',
    'entries': [
      for (final (ago, debit, credit, ref, note) in rows)
        {
          'id': 'e$ago',
          'direction': debit > 0 ? 1 : 2,
          'amount': debit > 0 ? debit : credit,
          'runningBalance': running += debit - credit,
          'refType': ref,
          'note': note,
          'occurredOn': (now ?? _now)
              .subtract(Duration(days: ago))
              .toUtc()
              .toIso8601String(),
        },
    ],
    'balance': running,
  };
}

List<OpenDebt> _open(PartyType type, Map<String, dynamic> json) =>
    openDebtsOf(PartyStatement.fromJson(type, json), now: _now);

class _FakeSource implements DebtRemoteDataSource {
  _FakeSource(this.statements);

  final Map<String, Map<String, dynamic>> statements;
  final requested = <String>[];

  @override
  Future<Map<String, dynamic>> statement(int partyType, String partyId,
      {DateTime? from, DateTime? to, bool includeSettled = false}) async {
    requested.add(partyId);
    return statements[partyId]!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('الدفعة تُسدّد الأقدم أولاً، والجزئيّة تُبقي المتبقّي', () {
    final open = _open(
      PartyType.customer,
      _json([
        (100, 1000, 0, 1, 'قيد فاتورة مبيعات رقم 1'),
        (45, 500, 0, 1, 'قيد فاتورة مبيعات رقم 2'),
        (10, 0, 1200, 3, 'سند قبض'),
        (5, 300, 0, 1, 'قيد فاتورة مبيعات رقم 3'),
      ]),
    );
    expect(open.map((d) => (d.amount, d.remaining, d.ageDays)),
        [(500.0, 300.0, 45), (300.0, 300.0, 5)]);
    expect(agingOf(open)[AgeBucket.upTo60], 300);
    expect(agingOf(open)[AgeBucket.upTo30], 300);
  });

  test('المرتجع يُخصم من فاتورته لا من الأقدم، والزائد يُوزَّع', () {
    final open = _open(
      PartyType.customer,
      _json([
        (100, 1000, 0, 1, 'قيد فاتورة مبيعات رقم 1'),
        (20, 500, 0, 1, 'قيد فاتورة مبيعات رقم 11'),
        (10, 0, 200, 5, 'قيد مرتجع مبيعات - فاتورة رقم 11'),
      ]),
    );
    expect(open.map((d) => d.remaining), [1000, 300]);

    final other = _open(
      PartyType.customer,
      _json([
        (100, 1000, 0, 1, 'قيد فاتورة مبيعات رقم 1'),
        (20, 500, 0, 1, 'ملاحظة كتبها المستخدم'),
        (10, 0, 200, 5, 'قيد مرتجع مبيعات - فاتورة رقم 11'),
      ]),
    );
    expect(other.map((d) => d.remaining), [800, 500]);
  });

  test('المدفوعةُ فوراً تظهر في الكشف ولا تمسّ المفتوح ولا الرصيد', () {
    final json = _json([
      (100, 1000, 0, 1, 'قيد فاتورة مبيعات رقم 1'),
      (50, 700, 0, 1, 'قيد فاتورة مبيعات رقم 2'),
      (50, 0, 700, 3, 'سداد نقدي — فاتورة مبيعات رقم 2'),
    ]);
    for (final e in (json['entries'] as List).skip(1)) {
      (e as Map<String, dynamic>)['settled'] = true;
    }
    final s = PartyStatement.fromJson(PartyType.customer, json);
    expect(s.entries, hasLength(3));
    expect(s.closingBalance, 1000);
    final open = openDebtsOf(s, now: _now).single;
    expect((open.remaining, open.ageDays), (1000, 100));
  });

  test('المورّد: الدائن دينٌ، والرصيد يُقلَب موجباً مع رصيدٍ سابق', () {
    final s = PartyStatement.fromJson(
      PartyType.supplier,
      _json([
        (40, 0, 900, 2, 'قيد فاتورة شراء رقم 1'),
        (3, 400, 0, 3, 'سند دفع'),
      ], opening: -100),
    );
    expect((s.openingBalance, s.closingBalance), (100, 600));
    expect(s.entries.map((e) => e.balance), [1000, 600]);
    expect(openDebtsOf(s, now: _now).single.remaining, 500);
  });

  test('المتبقّي المفتوح يساوي الرصيد، والمسدَّد كلُّه بلا مفتوح', () {
    final json = _json([
      (200, 333.33, 0, 1, 'قيد فاتورة مبيعات رقم 1'),
      (91, 666.67, 0, 1, 'قيد فاتورة مبيعات رقم 2'),
      (90, 0.5, 0, 1, 'قيد فاتورة مبيعات رقم 3'),
      (60, 0, 400, 5, 'قيد مرتجع مبيعات - فاتورة رقم 1'),
      (30, 0, 100.25, 3, 'سند قبض'),
    ]);
    final sum = _open(PartyType.customer, json)
        .fold<double>(0, (s, d) => s + d.remaining);
    expect(sum, closeTo((json['balance'] as num).toDouble(), 0.001));

    expect(
      _open(PartyType.customer,
          _json([(9, 50, 0, 1, 'x'), (1, 0, 80, 3, 'سند')])),
      isEmpty,
    );
  });

  test('حدود الشرائح', () {
    expect([30, 31, 60, 61, 90, 91].map(AgeBucket.of), [
      AgeBucket.upTo30,
      AgeBucket.upTo60,
      AgeBucket.upTo60,
      AgeBucket.upTo90,
      AgeBucket.upTo90,
      AgeBucket.over90,
    ]);
  });

  testWidgets('الرصيد المعكوس خارج المجموع وبلا زرّ قبض، والأعمار والكشف',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final today = DateTime.now();
    final source = _FakeSource({
      'a': _json([
        (75, 6000, 0, 1, 'قيد فاتورة مبيعات رقم 1'),
        (2, 3000, 0, 1, 'قيد فاتورة مبيعات رقم 2'),
      ], now: today),
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [
        debtRemoteDataSourceProvider.overrideWithValue(source),
        customerDebtsProvider.overrideWith((ref) async => const [
              PartyDebt(partyId: 'a', partyName: 'أحمد', balance: 9000),
              PartyDebt(partyId: 'b', partyName: 'سامر', balance: -700),
            ]),
        currenciesProvider.overrideWith((ref) async => const []),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: CustomerDebtsPage(),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // المجموع والأكبر والصفّ: 9000 لا 8300.
    expect(find.text('9,000'), findsNWidgets(3));
    expect(find.text('8,300'), findsNothing);
    expect(find.text('قبض'), findsOneWidget);
    expect(find.text('له رصيد'), findsOneWidget);
    expect(source.requested, isEmpty);

    await tester.tap(find.text('أعمار الديون'));
    await tester.pumpAndSettle();
    expect(source.requested, ['a']);
    // في الشريط وفي الصفّ.
    expect(find.text('6,000'), findsNWidgets(2));
    expect(find.text('3,000'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('كشف').first);
    // الشبكة تنتظر نقرةً ثانية محتملة قبل أن تُسلّم النقرة للزرّ.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('كشف حساب — أحمد'), findsOneWidget);
    expect(find.text('قيد فاتورة مبيعات رقم 1'), findsOneWidget);
    await tester.tap(find.text('كل الحركات'));
    await tester.pumpAndSettle();
    expect(find.text('الرصيد الختامي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
