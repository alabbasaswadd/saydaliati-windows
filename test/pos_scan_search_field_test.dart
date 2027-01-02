import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/features/catalog/presentation/report_missing_medicine_dialog.dart';
import 'package:saydaliati/shared/widgets/inputs/app_search_field.dart';

void main() {
  test('رقمٌ طويل باركود، وغيرُه اسم', () {
    expect(looksLikeBarcode('6221234567890'), isTrue);
    expect(looksLikeBarcode(' 123456 '), isTrue);
    expect(looksLikeBarcode('12345'), isFalse);
    expect(looksLikeBarcode('بنادول 500'), isFalse);
    expect(looksLikeBarcode(''), isFalse);
  });

  testWidgets('Enter يسلّم المسحة ويُبقي الحقل مركَّزاً للتالية', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final scans = <String>[];

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AppSearchField(
          autofocus: true,
          controller: controller,
          onChanged: (_) {},
          onSubmitted: (v) {
            scans.add(v);
            controller.clear();
          },
        ),
      ),
    ));
    await tester.pump();

    for (final code in ['6221234567890', '6229876543210']) {
      await tester.enterText(find.byType(TextField), code);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
    }

    expect(scans, ['6221234567890', '6229876543210']);
    expect(controller.text, isEmpty);
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.focusNode.hasFocus, isTrue,
        reason: 'مسحةٌ تُسقط التركيز تُضيع التي بعدها');
    // زرُّ المسح يختفي مع التفريغ الخارجي.
    expect(find.byIcon(Icons.close), findsNothing);
  });
}
