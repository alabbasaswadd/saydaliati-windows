import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/data/catalog_remote_data_source.dart';
import 'package:saydaliati/features/catalog/domain/price_change_period.dart';
import 'package:saydaliati/features/catalog/presentation/pages/catalog_price_changes_page.dart';

/// يسجّل الاستعلامات ويعيد صفّين: تغيّر سعر وصنف جديد.
class _FakeApi implements ApiClient {
  final List<Map<String, dynamic>> calls = [];

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? queryParameters}) {
    calls.add(queryParameters ?? const {});
    final type = queryParameters?['changeType'];
    final rows = [
      if (type == null || type == 2)
        {
          'id': '1',
          'catalogItemId': 'c1',
          'brandName': 'Panadol',
          'manufacturerName': 'GSK',
          'changeType': 2,
          'oldPrice': 1000,
          'newPrice': 1250,
          'currency': 'SYP',
          'changedOn': DateTime.now().toUtc().toIso8601String(),
        },
      if (type == null || type == 1)
        {
          'id': '2',
          'catalogItemId': 'c2',
          'brandName': 'Brufen',
          'manufacturerName': 'Abbott',
          'changeType': 1,
          'oldPrice': null,
          'newPrice': 900,
          'currency': 'SYP',
          'changedOn': DateTime.now().toUtc().toIso8601String(),
        },
    ];
    return Future.value({
      'items': rows,
      'totalCount': rows.length,
      'limit': 100,
      'offset': 0,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('lists changes and filters by kind', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _FakeApi();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        catalogRemoteDataSourceProvider
            .overrideWithValue(CatalogRemoteDataSource(api)),
      ],
      child: const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: CatalogPriceChangesPage(),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Panadol'), findsOneWidget);
    expect(find.text('Brufen'), findsOneWidget);
    expect(find.text('▲ 25.0%'), findsOneWidget);
    expect(find.text('جديد'), findsOneWidget);
    // تُفتح على اليوم: نافذة [منتصف الليل، الغد).
    final today = PriceChangePeriod.today();
    expect(api.calls.first['from'], today.fromUtcIso);
    expect(api.calls.first['to'], today.toUtcIso);

    await tester.tap(find.text('أصناف جديدة'));
    await tester.pumpAndSettle();
    expect(api.calls.last['changeType'], 1);
    expect(find.text('Panadol'), findsNothing);
    expect(find.text('Brufen'), findsOneWidget);
  });

  test('recent months roll over the year and are labelled', () {
    final months = PriceChangePeriod.recentMonths(3, DateTime(2027, 1, 15));
    expect(months.map((m) => m.label).toList(),
        ['كانون الثاني 2027', 'كانون الأوّل 2026', 'تشرين الثاني 2026']);
    final week = PriceChangePeriod.thisWeek(DateTime(2026, 12, 21)); // Monday
    expect(week.start, DateTime(2026, 12, 19)); // Saturday
  });
}
