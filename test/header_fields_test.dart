import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/shared/widgets/filters/header_fields.dart';

/// توزيعُ حقول الترويسة: بالوزن، وبتكسّرٍ يتبع عرضَ النافذة.
void main() {
  Future<void> pump(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: HeaderFields(
              fields: [
                (flex: 3, child: _Box('المورّد')),
                (flex: 2, child: _Box('العملة')),
                (flex: 2, child: _Box('التاريخ')),
                (flex: 2, child: _Box('طريقة الدفع')),
                (flex: 3, child: _Box('حساب الدفع')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double widthOf(WidgetTester tester, String label) =>
      tester.getSize(find.widgetWithText(_Box, label)).width;

  testWidgets('نافذةٌ عريضة: صفٌّ واحد، والوزنُ يقسم العرض', (tester) async {
    await pump(tester, 1600);

    // كلُّها على خطٍّ واحد.
    final tops = [
      for (final l in ['المورّد', 'العملة', 'التاريخ', 'طريقة الدفع'])
        tester.getTopLeft(find.widgetWithText(_Box, l)).dy,
    ];
    expect(tops.toSet().length, 1, reason: 'صفٌّ واحد على نافذةٍ عريضة');

    // وزنُ ٣ أعرضُ من وزنِ ٢ — لا تساوياً أعمى.
    expect(widthOf(tester, 'المورّد'),
        greaterThan(widthOf(tester, 'التاريخ') + 50));
  });

  testWidgets('نافذةٌ ضيّقة: يتكسّر إلى أسطر ولا ينضغط دون الحدّ',
      (tester) async {
    await pump(tester, 700);

    final supplierTop =
        tester.getTopLeft(find.widgetWithText(_Box, 'المورّد')).dy;
    final accountTop =
        tester.getTopLeft(find.widgetWithText(_Box, 'حساب الدفع')).dy;
    expect(accountTop, greaterThan(supplierTop), reason: 'انتقل إلى سطرٍ تحته');

    // ٧٠٠ بكسل تَسَع ثلاثةً بحدّ ٢١٠: لا حقلَ أضيقُ من الحدّ.
    for (final l in ['المورّد', 'العملة', 'التاريخ']) {
      expect(widthOf(tester, l), greaterThanOrEqualTo(200.0), reason: l);
    }
  });

  testWidgets('نافذةٌ شديدةُ الضيق: حقلٌ لكلّ سطر', (tester) async {
    await pump(tester, 300);

    final tops = {
      for (final l in ['المورّد', 'العملة', 'التاريخ'])
        tester.getTopLeft(find.widgetWithText(_Box, l)).dy,
    };
    expect(tops.length, 3, reason: 'ثلاثةُ أسطرٍ لثلاثة حقول');
  });
}

class _Box extends StatelessWidget {
  const _Box(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFFEEEEEE),
    child: SizedBox(height: 48, child: Center(child: Text(label))),
  );
}
