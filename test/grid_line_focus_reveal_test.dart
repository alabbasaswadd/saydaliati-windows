import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/shared/widgets/grids/grid_line_focus.dart';
import 'package:trina_grid/trina_grid.dart';

/// بعد إضافة سطرٍ إلى فاتورةٍ طويلة تُبنى الشبكة من جديد؛ يجب أن تظهر عند
/// السطر الجديد لا أن تعود إلى أوّل صنف.
void main() {
  testWidgets(
    'selecting the last line after a rebuild scrolls the grid to it',
    (tester) async {
      tester.view.physicalSize = const Size(800, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final ids = [for (var i = 1; i <= 40; i++) 'line-$i'];
      late TrinaGridStateManager manager;
      final focus = GridLineFocus(
        idField: 'id',
        qtyField: 'qty',
        rowIds: () => ids,
        isMounted: () => true,
      )..select('line-40'); // السطر الذي أُضيف للتوّ

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TrinaGrid(
              columns: [
                TrinaColumn(
                  title: 'id',
                  field: 'id',
                  type: TrinaColumnType.text(),
                ),
                TrinaColumn(
                  title: 'qty',
                  field: 'qty',
                  type: TrinaColumnType.number(),
                ),
              ],
              rows: [
                for (final id in ids)
                  TrinaRow(
                    cells: {
                      'id': TrinaCell(value: id),
                      'qty': TrinaCell(value: 1),
                    },
                  ),
              ],
              onLoaded: (e) {
                manager = e.stateManager;
                focus.attach(e.stateManager);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(manager.currentRow?.cells['id']?.value, 'line-40');
      expect(
        manager.scroll.verticalOffset,
        greaterThan(0),
        reason: 'الشبكة يجب أن تمرّر إلى السطر الجديد لا أن تبقى في أعلاها',
      );
      expect(find.text('line-40'), findsOneWidget);
      expect(find.text('line-1'), findsNothing);
      focus.dispose();
    },
  );
}
