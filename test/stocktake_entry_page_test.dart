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

Future<void> _pump(WidgetTester tester, {double width = 1600}) async {
  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [medicineCatalogProvider.overrideWith(_FakeCatalog.new)],
      // RTL فوق الـNavigator كله — كما في التطبيق العربي — فتشمل النوافذ
      // المنبثقة أيضاً لا الصفحة وحدها.
      child: MaterialApp(
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
        home: const StocktakeEntryPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// يختار الصنف، فيظهر منتقي الشهر/السنة من تلقائه.
Future<void> _pickMedicine(WidgetTester tester) async {
  await tester.tap(find.text('اضغط Enter للبحث عن صنف…'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('بنادول').last);
  await tester.pumpAndSettle();
  expect(find.text('انتهاء بنادول'), findsOneWidget);
}

/// يختار [year] ثم [month] من المنتقي، ثم يكتب الكمية و Enter.
Future<void> _enter(
    WidgetTester tester, int year, String month, String qty) async {
  await _pickMedicine(tester);
  // السنة المعروضة ±١ ظاهرة؛ نقفز إليها بالأسهم إن لزم.
  while (find.text('$year').evaluate().isEmpty) {
    await tester.tap(find.byTooltip('السنة التالية'));
    await tester.pump();
  }
  await tester.tap(find.text('$year'));
  await tester.pump();
  await tester.tap(find.text(month));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(1), qty);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle(const Duration(seconds: 1));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('pick → month/year picker → qty adds a batch, same batch merges',
      (tester) async {
    await _pump(tester);
    expect(find.text('لم يُجرَد شيء بعد'), findsOneWidget);

    await _enter(tester, 2027, '05', '10');
    expect(find.text('لم يُجرَد شيء بعد'), findsNothing);
    expect(find.widgetWithText(TextField, '05/2027'), findsOneWidget);
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);

    // الدفعة نفسها (صنف + وحدة + انتهاء) تُجمَع ولا تُكرَّر.
    await _enter(tester, 2027, '05', '5');
    expect(find.widgetWithText(TextField, '15'), findsOneWidget);
    expect(find.widgetWithText(TextField, '05/2027'), findsOneWidget);

    // انتهاءٌ آخر = دفعة مستقلّة.
    await _enter(tester, 2028, '11', '3');
    expect(find.widgetWithText(TextField, '11/2028'), findsOneWidget);
    expect(find.widgetWithText(TextField, '15'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final draft = jsonDecode(prefs.getString('stocktake_entry_draft_v1')!)
        as List;
    expect(draft, hasLength(2));
  });

  testWidgets('«بلا تاريخ» adds an undated batch', (tester) async {
    await _pump(tester);
    await _pickMedicine(tester);
    await tester.tap(find.text('بلا تاريخ'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '4');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.widgetWithText(TextField, '4'), findsOneWidget);
    expect(find.text('لم يُجرَد شيء بعد'), findsNothing);
  });

  testWidgets('manual typing still works and an unreadable expiry is refused',
      (tester) async {
    await _pump(tester);
    await _pickMedicine(tester);
    await tester.tap(find.text('كتابة يدوية'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '13/27');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('اكتب الشهر/السنة مثل 05/2027'), findsOneWidget);
    expect(find.text('لم يُجرَد شيء بعد'), findsOneWidget);
  });

  testWidgets('year arrows: next on the left pointing left, previous on the right',
      (tester) async {
    await _pump(tester);
    await _pickMedicine(tester);
    final next = find.byTooltip('السنة التالية');
    final prev = find.byTooltip('السنة السابقة');
    expect(tester.getCenter(next).dx, lessThan(tester.getCenter(prev).dx));

    // الاتجاه المرسوم فعلاً: الأيقونة تُرسَم في سياق LTR فلا تنعكس.
    void expectDrawn(Finder button, IconData icon) {
      final iconFinder =
          find.descendant(of: button, matching: find.byIcon(icon));
      expect(iconFinder, findsOneWidget);
      expect(Directionality.of(tester.element(iconFinder)), TextDirection.ltr);
    }

    expectDrawn(next, Icons.chevron_left);
    expectDrawn(prev, Icons.chevron_right);

    // التالية تزيد السنة فعلاً.
    final before = int.parse((tester.widget<ChoiceChip>(find.byWidgetPredicate(
            (w) => w is ChoiceChip && w.selected)).label as Text)
        .data!);
    await tester.tap(next);
    await tester.pump();
    final after = int.parse((tester.widget<ChoiceChip>(find.byWidgetPredicate(
            (w) => w is ChoiceChip && w.selected)).label as Text)
        .data!);
    expect(after, before + 1);
  });

  // لا أبعاد ثابتة في شريط الإدخال: يتّسع ويضيق بلا فيضان، وزرّ الكاتلوغ
  // حاضرٌ في كل عرض (تصميمٌ بسطرين تحت عتبة العرض المتوسط).
  for (final width in [1600.0, 1024.0, 760.0, 600.0]) {
    testWidgets('entry bar lays out without overflow at ${width.toInt()} px',
        (tester) async {
      await _pump(tester, width: width);
      expect(tester.takeException(), isNull);
      expect(find.text('من الكاتلوغ'), findsOneWidget);
      expect(find.text('إضافة'), findsOneWidget);
    });
  }
}
