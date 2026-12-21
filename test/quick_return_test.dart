import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/features/sales/data/datasources/sale_return_remote_data_source.dart';
import 'package:saydaliati/features/sales/presentation/quick_return.dart';
import 'package:saydaliati/features/sales/sale_providers.dart';

/// سطران: الأول أُرجع منه ٢ من ٥، والثاني لم يُرجَع منه شيء.
class _FakeApi implements ApiClient {
  Object? posted;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? queryParameters}) =>
      Future.value([
        {
          'saleItemId': 'i1',
          'medicineId': 'm1',
          'medicineName': 'بنادول',
          'unitId': 'u1',
          'unitName': 'علبة',
          'unitPrice': 1000,
          'netUnitPrice': 900, // بعد الحسم
          'originalQuantity': 5,
          'returnedQuantity': 2,
          'remainingQuantity': 3,
        },
        {
          'saleItemId': 'i2',
          'medicineId': 'm2',
          'medicineName': 'بروفين',
          'unitId': 'u1',
          'unitName': 'علبة',
          'unitPrice': 500,
          'originalQuantity': 1,
          'returnedQuantity': 0,
          'remainingQuantity': 1,
        },
      ]);

  @override
  Future<dynamic> post(String path, {Object? data}) {
    posted = data;
    return Future.value(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('whole-sale return sends only what remains, priced net',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _FakeApi();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        saleReturnRemoteDataSourceProvider
            .overrideWithValue(SaleReturnRemoteDataSource(api)),
      ],
      child: MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showQuickSaleReturnDialog(context,
                    saleId: 's1', invoiceNumber: 42),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('بنادول'), findsOneWidget);
    expect(find.textContaining('أُرجع 2'), findsOneWidget);

    await tester.tap(find.text('إرجاع الفاتورة كاملة'));
    await tester.pumpAndSettle();
    // 3 × 900 + 1 × 500 = 3200 — بالصافي لا بسعر الفاتورة (3500).
    expect(find.textContaining('3,200'), findsOneWidget);
    expect(find.textContaining('يُرجَع ما تبقّى فقط'), findsOneWidget);

    await tester.tap(find.text('إرجاع').last);
    await tester.pumpAndSettle();

    final body = api.posted! as Map<String, dynamic>;
    expect(body['saleId'], 's1');
    expect(body['items'], [
      {'saleItemId': 'i1', 'quantity': 3.0},
      {'saleItemId': 'i2', 'quantity': 1.0},
    ]);
    // النافذة أُغلقت بعد النجاح.
    expect(find.text('مرتجع سريع — فاتورة #42'), findsNothing);
  });
}
