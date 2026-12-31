import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/catalog/data/catalog_item_dto.dart';
import 'package:saydaliati/features/catalog/presentation/pages/catalog_detail_page.dart';
import 'package:saydaliati/features/catalog/presentation/widgets/catalog_net_price.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';

/// «سعر النت» و«سعر الصيدلاني» سعرٌ واحد في الكاتلوغ.
void main() {
  Future<void> pump(
      WidgetTester tester, bool allowed, Map<String, dynamic> json) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        planAccessProvider
            .overrideWithValue(PlanAccess({PlanKeys.netPrices: allowed})),
        mySubscriptionProvider.overrideWith((ref) => throw 'بلا خادم'),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: CatalogDetailPage(
            item: CatalogItemDto.fromJson(
                {'id': '1', 'brandName': 'بنادول', 'pricePublic': 1000, ...json}),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('يظهر مرّة واحدة، وخارج البطاقة التي تُشارَك صورةً',
      (tester) async {
    await pump(tester, true, {'pricePharmacist': 640, 'netPrice': 640});
    expect(find.text('سعر النت'), findsOneWidget);
    final price = find.textContaining('640');
    expect(price, findsOneWidget);
    final card = find
        .ancestor(
            of: find.text('بطاقة دواء من الكاتلوغ'),
            matching: find.byType(RepaintBoundary))
        .first;
    expect(find.descendant(of: card, matching: price), findsNothing);
  });

  for (final json in [
    {'pricePharmacist': 640},
    {'pricePharmacist': 0, 'netPriceLocked': true},
  ]) {
    testWidgets('الأساسية ترى قفلاً لا رقماً: $json', (tester) async {
      await pump(tester, false, json);
      expect(find.textContaining('640'), findsNothing);
      expect(
          find.descendant(
              of: find.byType(CatalogNetPrice),
              matching: find.byIcon(Icons.lock_outline_rounded)),
          findsOneWidget);
    });
  }

  testWidgets('بلا سعر: لا عنوانَ ولا قفل', (tester) async {
    await pump(tester, false, {'pricePharmacist': 0});
    expect(find.text('سعر النت'), findsNothing);
  });
}
