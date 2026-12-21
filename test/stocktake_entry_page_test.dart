import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/enums/dosage_form.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/purchases/presentation/pages/stocktake_entry_page.dart';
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

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1600, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [medicineCatalogProvider.overrideWith(_FakeCatalog.new)],
      child: const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: StocktakeEntryPage(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String expiry, String qty) async {
  await tester.tap(find.text('اضغط Enter للبحث عن صنف…'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('بنادول').last);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(0), expiry);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
  await tester.enterText(find.byType(TextField).at(1), qty);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle(const Duration(seconds: 1));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('pick → month/year → qty adds a batch, same batch merges',
      (tester) async {
    await _pump(tester);
    expect(find.text('لم يُجرَد شيء بعد'), findsOneWidget);

    await _enter(tester, '5/27', '10');
    expect(find.text('لم يُجرَد شيء بعد'), findsNothing);
    // الانتهاء يُعرض بالصيغة الموحَّدة.
    expect(find.widgetWithText(TextField, '05/2027'), findsOneWidget);
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);

    // الدفعة نفسها (صنف + وحدة + انتهاء) تُجمَع ولا تُكرَّر.
    await _enter(tester, '05/2027', '5');
    expect(find.widgetWithText(TextField, '15'), findsOneWidget);
    expect(find.widgetWithText(TextField, '05/2027'), findsOneWidget);

    // انتهاءٌ آخر = دفعة مستقلّة.
    await _enter(tester, '11/2028', '3');
    expect(find.widgetWithText(TextField, '11/2028'), findsOneWidget);
    expect(find.widgetWithText(TextField, '15'), findsOneWidget);

    // المسودة محفوظة محلياً.
    final prefs = await SharedPreferences.getInstance();
    final draft = jsonDecode(prefs.getString('stocktake_entry_draft_v1')!)
        as List;
    expect(draft, hasLength(2));
  });

  testWidgets('an unreadable expiry is refused', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('اضغط Enter للبحث عن صنف…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بنادول').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '13/27');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('اكتب الشهر/السنة مثل 05/2027'), findsOneWidget);
    expect(find.text('لم يُجرَد شيء بعد'), findsOneWidget);
  });
}
