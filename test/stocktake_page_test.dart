import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/enums/dosage_form.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/purchases/presentation/pages/stocktake_page.dart';
import 'package:saydaliati/features/reports/domain/entities/stocktake.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _med = Medicine(
  id: 'm1',
  brandName: 'Panadol',
  brandNameArabic: 'بنادول',
  genericName: 'Paracetamol',
  barcode: '111',
  dosageForm: DosageForm.values.first,
  categoryId: 'c1',
  units: const [
    MedicineUnit(
        unitId: 'u1', unitName: 'علبة', salePrice: 1000, isDefault: true),
  ],
);

class _FakeCatalog extends MedicineCatalog {
  @override
  Future<List<Medicine>> build() async => [_med];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('one stocktake screen: entry and view tabs, state kept across',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        medicineCatalogProvider.overrideWith(_FakeCatalog.new),
        stocktakeProvider.overrideWith((ref) async => const Stocktake(
              totalCostValue: 7400,
              medicinesCount: 1,
            )),
      ],
      child: MaterialApp(
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const StocktakePage(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('إدخال الجرد'), findsOneWidget);
    expect(find.text('عرض الجرد'), findsOneWidget);

    // يبدأ إدخالاً: اختيار صنف، ثم ترك المنتقي للكتابة اليدوية.
    await tester.tap(find.text('اضغط Enter للبحث عن صنف…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بنادول').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('كتابة يدوية'));
    await tester.pumpAndSettle();

    // إلى العرض ثم العودة: الصنف المختار باقٍ.
    await tester.tap(find.text('عرض الجرد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إدخال الجرد'));
    await tester.pumpAndSettle();
    expect(find.text('بنادول'), findsOneWidget);
  });
}
