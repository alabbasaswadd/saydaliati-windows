import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/localization/app_material_localizations.dart';
import 'package:saydaliati/features/purchases/presentation/widgets/month_year_picker.dart';
import 'package:saydaliati/shared/widgets/inputs/app_date_picker.dart';

Widget _app(void Function(BuildContext) onPressed) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: const [
    AppMaterialLocalizationsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => onPressed(context),
        child: const Text('open'),
      ),
    ),
  ),
);

void main() {
  testWidgets('منتقي التاريخ: الشهر رقمٌ لا اسم', (tester) async {
    await tester.pumpWidget(
      _app((c) => showAppDatePicker(c, initial: DateTime(2026, 11, 26))),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('11/2026'), findsOneWidget); // عنوان التقويم
    expect(find.text('الخميس، 26/11'), findsOneWidget); // الترويسة
    expect(find.textContaining('نوفمبر'), findsNothing);
  });

  testWidgets('منتقي الصلاحية بالإطار نفسه وبالأرقام', (tester) async {
    await tester.pumpWidget(
      _app((c) => showMonthYearPicker(c, initial: DateTime(2027, 5, 31))),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('آخر الشهر 31/05/2027'), findsOneWidget);
    // الترويسة باليوم المحدَّد كاملاً، وعنوانُ التقويم بالشهر.
    expect(find.text('31/05/2027'), findsOneWidget);
    expect(find.text('05/2027'), findsWidgets);
    expect(find.textContaining('أيار'), findsNothing);
    expect(find.textContaining('مايو'), findsNothing);
  });

  testWidgets('اختيار السنة لا يُغلق منتقي الصلاحية — اليوم وحده يُغلقه', (
    tester,
  ) async {
    MonthYearPick? result;
    var closed = false;
    await tester.pumpWidget(
      _app((c) async {
        result = await showMonthYearPicker(c, initial: DateTime(2027, 5, 31));
        closed = true;
      }),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // عنوان «الشهر/السنة» داخل التقويم يفتح شبكة السنوات.
    final calendar = find.byType(CalendarDatePicker);
    await tester.tap(
      find.descendant(of: calendar, matching: find.text('05/2027')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('2029'));
    await tester.pumpAndSettle();

    expect(closed, isFalse, reason: 'اختيار السنة يجب ألّا يُغلق النافذة');
    expect(find.text('آخر الشهر 31/05/2029'), findsOneWidget);

    // ثم شهرٌ آخر بالسهم، ثم اليوم.
    await tester.tap(find.byTooltip('الشهر التالي'));
    await tester.pumpAndSettle();
    expect(closed, isFalse);
    await tester.tap(find.descendant(of: calendar, matching: find.text('15')));
    await tester.pumpAndSettle();

    expect(closed, isTrue);
    expect(result?.date, DateTime(2029, 6, 15));
  });
}
