import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/errors/failure.dart';
import 'package:saydaliati/core/result/result.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/purchases/domain/entities/purchase_return.dart';
import 'package:saydaliati/features/purchases/domain/repositories/purchase_return_repository.dart';
import 'package:saydaliati/features/purchases/presentation/pages/purchase_return_page.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/features/sales/domain/entities/sale_return.dart';
import 'package:saydaliati/features/sales/presentation/pages/sale_return_page.dart';
import 'package:saydaliati/features/sales/sale_providers.dart';
import 'package:saydaliati/features/shortcuts/domain/shortcut_action.dart';
import 'package:saydaliati/features/shortcuts/shortcut_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trina_grid/trina_grid.dart';

class _PurchaseReturns extends Fake implements PurchaseReturnRepository {
  final sent = <CreatePurchaseReturnInput>[];

  @override
  Future<Result<bool>> createReturn(CreatePurchaseReturnInput input) async {
    sent.add(input);
    return const Result.failure(UnknownFailure());
  }
}

void main() {
  final returns = _PurchaseReturns();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  final pages = <String, Widget>{
    'المشتريات': const PurchaseReturnPage(purchaseId: 'x', invoiceNumber: 1),
    'المبيعات': const SaleReturnPage(saleId: 'x', invoiceNumber: 1),
  };

  for (final MapEntry(key: name, value: page) in pages.entries) {
    Future<void> openQuantity(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          purchaseReturnRepositoryProvider.overrideWithValue(returns),
          purchaseReturnableLinesProvider('x').overrideWith((ref) async => const [
                PurchaseReturnableLine(
                  purchaseItemId: 'l1',
                  medicineId: 'm',
                  medicineName: 'دواء',
                  unitId: 'u',
                  unitName: 'علبة',
                  unitPrice: 777,
                  netUnitPrice: 700,
                  originalQuantity: 20,
                  returnedQuantity: 0,
                  remainingQuantity: 20,
                  availableInStock: 20,
                ),
              ]),
          saleReturnableLinesProvider('x').overrideWith((ref) async => const [
                SaleReturnableLine(
                  saleItemId: 'l1',
                  medicineId: 'm',
                  medicineName: 'دواء',
                  unitId: 'u',
                  unitName: 'علبة',
                  unitPrice: 777,
                  netUnitPrice: 700,
                  originalQuantity: 20,
                  returnedQuantity: 0,
                  remainingQuantity: 20,
                ),
              ]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Directionality(textDirection: TextDirection.rtl, child: page),
        ),
      ));
      await tester.pumpAndSettle();
      final grid = tester
          .stateList<TrinaGridState>(find.byType(TrinaGrid))
          .single
          .stateManager;
      grid.setKeepFocus(true);
      grid.setCurrentCell(grid.refRows.first.cells['qty'], 0);
      grid.setEditing(true);
      await tester.pumpAndSettle();
    }

    Finder field() => find.descendant(
        of: find.byType(TrinaGrid), matching: find.byType(TextField));

    testWidgets('مرتجع $name: الإجمالي يظهر أثناء الكتابة ويبقى بعدها',
        (tester) async {
      await openQuantity(tester);
      await tester.enterText(field(), '3');
      await tester.pump();
      // الجدول والمجموع أسفله — بلا مغادرة الخليّة.
      expect(find.text('2,100'), findsNWidgets(2));

      await tester.enterText(field(), '12');
      await tester.pump();
      expect(find.text('8,400'), findsNWidgets(2));

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('8,400'), findsNWidgets(2));
    });

    testWidgets('مرتجع $name: ما يفوق الحدّ يُرفَض وتعود الخليّة لما اعتُمد',
        (tester) async {
      await openQuantity(tester);
      await tester.enterText(field(), '50');
      await tester.pump();
      expect(find.text('3,500'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('50'), findsNothing);
      expect(find.text('35,000'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('مرتجع $name: حذف السطر بالاختصار يُفرّغ الكمية والإجمالي',
        (tester) async {
      await openQuantity(tester);
      await tester.enterText(field(), '3');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      final ProviderContainer container =
          ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
      expect(find.text('2,100'), findsNWidgets(2));
      container
          .read(shortcutHandlersProvider)
          .invoke(ShortcutAction.invoiceDeleteLine);
      await tester.pumpAndSettle();
      expect(find.text('2,100'), findsNothing);
    });

    if (name == 'المشتريات') {
      testWidgets('التأكيد والخليّة مفتوحة يُرسل الكمية المعروضة',
          (tester) async {
        returns.sent.clear();
        await openQuantity(tester);
        await tester.enterText(field(), '50');
        await tester.tap(find.text('تأكيد المرتجع'));
        await tester.pump();
        expect(returns.sent, isEmpty);
        await tester.pumpAndSettle();

        await tester.enterText(field(), '7');
        await tester.tap(find.text('تأكيد المرتجع'));
        await tester.pump();
        expect(returns.sent.single.lines.single.quantity, 7);
        await tester.pumpAndSettle();
      });
    }
  }
}
