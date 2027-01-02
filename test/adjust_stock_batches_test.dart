import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/stocks/domain/stock_adjustment.dart';
import 'package:saydaliati/features/stocks/presentation/widgets/adjust_stock_dialog.dart';
import 'package:saydaliati/features/stocks/stock_providers.dart';
import 'package:saydaliati/shared/widgets/inputs/app_date_picker.dart';

/// تسويةُ الجرد على دفعات: لكلّ كميةٍ تاريخُ صلاحيتها، وتُرسَل سطراً سطراً.
void main() {
  late List<AdjustStockInput> sent;

  Future<void> openDialog(
    WidgetTester tester, {
    DateTime? expiry,
    Future<String?> Function(List<({DateTime? expiry, double quantity})>)?
    onCreateBatches,
    List<({DateTime? expiry, double quantity})>? batches,
  }) async {
    tester.view.physicalSize = const Size(1100, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    sent = [];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adjustStockProvider.overrideWithValue((input) async {
            sent.add(input);
            return AdjustStockResult(
              previousQuantity: 0,
              newQuantity: input.newQuantity,
              delta: input.newQuantity,
              invoiceType: 'Purchase',
            );
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showAdjustStockDialog(
                      context,
                      medicineId: 'm1',
                      medicineName: 'بانادول 500 ملغ',
                      warehouseId: 'w1',
                      warehouseName: 'المستودع الرئيسي',
                      expiryDate: expiry,
                      currentQuantity: 5,
                      onCreateBatches: onCreateBatches,
                      batches: batches,
                    ),
                    child: const Text('افتح'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.text('تسوية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إصدار الفواتير'));
    await tester.pumpAndSettle();
  }

  testWidgets('يفتح على دفعةٍ واحدة، وتاريخُها قابلٌ للتغيير', (tester) async {
    await openDialog(tester, expiry: DateTime(2027, 5));

    expect(find.text('إضافة دفعة بتاريخ آخر'), findsOneWidget);
    // حقلُ تاريخ الصلاحية حاضرٌ في السطر، لا الكميةُ وحدها.
    expect(find.byType(AppDatePicker), findsOneWidget);
    // سطرٌ وحيد لا يُحذف.
    final close = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.close),
    );
    expect(close.onPressed, isNull);
  });

  testWidgets('دفعةٌ جديدة تُقيَّد ولا تُرسَل تسويةً', (tester) async {
    // الخادمُ يردّ «لا توجد دفعة مطابقة للتسوية» على تاريخٍ لا دفعةَ له،
    // فالجديدُ يمرّ بقيد أول المدّة لا بالضبط.
    final created = <({DateTime? expiry, double quantity})>[];
    await openDialog(
      tester,
      expiry: DateTime(2027, 5),
      onCreateBatches: (fresh) async {
        created.addAll(fresh);
        return null;
      },
    );

    await tester.tap(find.text('إضافة دفعة بتاريخ آخر'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '4');
    await confirm(tester);

    expect(sent, isEmpty, reason: 'لا تسويةَ على دفعةٍ لا وجودَ لها');
    expect(created.single.quantity, 4);
  });

  testWidgets('كميتان بتاريخين ⇒ ضبطٌ للقائمة وقيدٌ للجديدة', (tester) async {
    final created = <({DateTime? expiry, double quantity})>[];
    await openDialog(
      tester,
      expiry: DateTime(2027, 5),
      onCreateBatches: (fresh) async {
        created.addAll(fresh);
        return null;
      },
    );

    // السطرُ الأوّل: من 5 إلى 8.
    await tester.enterText(find.byType(TextField).first, '8');
    await tester.pump();

    await tester.tap(find.text('إضافة دفعة بتاريخ آخر'));
    await tester.pumpAndSettle();
    expect(find.byType(AppDatePicker), findsNWidgets(2));

    // السطرُ الثاني: دفعةٌ جديدة بلا تاريخ، كميتُها 3.
    await tester.enterText(find.byType(TextField).at(1), '3');
    await tester.pump();

    await confirm(tester);

    expect(sent.length, 1, reason: 'الضبطُ للدفعة القائمة وحدها');
    expect(sent.single.newQuantity, 8);
    expect(sent.single.expiryDate, DateTime(2027, 5));
    expect(created.single.quantity, 3, reason: 'والجديدةُ قيدُ أول مدّة');
    expect(created.single.expiry, isNull);
  });

  testWidgets('سطرٌ جديد بصفرٍ لا يُرسَل، والمفتوحُ بكميته لا يُرسَل', (
    tester,
  ) async {
    await openDialog(tester, expiry: DateTime(2027, 5));

    await tester.enterText(find.byType(TextField).first, '9');
    await tester.tap(find.text('إضافة دفعة بتاريخ آخر'));
    await tester.pumpAndSettle();
    // السطرُ الثاني يبقى صفراً — دفعةٌ جديدةٌ لا شيء فيها.
    await confirm(tester);

    expect(sent.length, 1);
    expect(sent.single.newQuantity, 9);
  });

  testWidgets('تاريخان متكرّران يُدمجان في سطرٍ واحد بمجموعهما', (tester) async {
    await openDialog(tester, expiry: null);

    await tester.enterText(find.byType(TextField).first, '8');
    await tester.tap(find.text('إضافة دفعة بتاريخ آخر'));
    await tester.pumpAndSettle();
    // كلاهما بلا تاريخ ⇒ الدفعةُ نفسُها: تُجمع كميتاهما، لا يُطلب جمعُهما باليد.
    await tester.enterText(find.byType(TextField).at(1), '3');
    await confirm(tester);

    expect(find.textContaining('مكرَّر'), findsNothing);
    expect(sent.single.newQuantity, 11);
    expect(sent.single.expiryDate, isNull);
  });

  testWidgets('صفّان عند الخادم بالصلاحية نفسها يُفتحان سطراً واحداً', (
    tester,
  ) async {
    // دواءٌ استُلم مرّتين بالتاريخ نفسه: 13 و1 ⇒ سطرٌ واحد بـ14.
    await openDialog(
      tester,
      batches: [
        (expiry: DateTime(2028, 9, 30), quantity: 25),
        (expiry: DateTime(2029, 10, 10), quantity: 13),
        (expiry: DateTime(2029, 10, 10), quantity: 1),
      ],
    );

    expect(find.byType(AppDatePicker), findsNWidgets(2));
    expect(find.widgetWithText(TextField, '14'), findsOneWidget);
    expect(find.text('10/10/2029'), findsOneWidget);

    // بلا تعديل: لا خطأَ تكرار، ولا شيء يُرسَل.
    await tester.tap(find.text('تسوية'));
    await tester.pumpAndSettle();
    expect(find.textContaining('مكرَّر'), findsNothing);
    expect(find.textContaining('لا شيء تغيّر'), findsOneWidget);

    // وضبطُ السطر المدموج يذهب تسويةً واحدة على التاريخ بمجموعه الجديد.
    await tester.enterText(find.widgetWithText(TextField, '14'), '10');
    await confirm(tester);
    expect(sent.single.newQuantity, 10);
    expect(sent.single.expiryDate, DateTime(2029, 10, 10));
  });

  testWidgets('لا تغيير ⇒ لا تسوية', (tester) async {
    await openDialog(tester, expiry: DateTime(2027, 5));

    await tester.tap(find.text('تسوية'));
    await tester.pumpAndSettle();

    expect(find.textContaining('لا شيء تغيّر'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('حذفُ دفعةٍ معروفة يضبطها إلى صفر — لا «لا شيء تغيّر»', (
    tester,
  ) async {
    // الصنف بدفعتين بتاريخين، يُحذف سطرُ إحداهما.
    await openDialog(
      tester,
      expiry: DateTime(2027, 5, 31),
      batches: [
        (expiry: DateTime(2027, 5, 31), quantity: 5),
        (expiry: DateTime(2028, 1, 31), quantity: 3),
      ],
    );
    final closeButtons = find.widgetWithIcon(IconButton, Icons.close);
    expect(closeButtons, findsNWidgets(2));
    await tester.tap(closeButtons.last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('تسوية'));
    await tester.pumpAndSettle();
    expect(find.textContaining('لا شيء تغيّر'), findsNothing);
    expect(find.textContaining('حذف الدفعة'), findsOneWidget);
    await tester.tap(find.text('إصدار الفواتير'));
    await tester.pumpAndSettle();

    expect(sent, hasLength(1));
    expect(sent.single.newQuantity, 0);
    expect(sent.single.expiryDate, DateTime(2028, 1, 31));
  });
}
