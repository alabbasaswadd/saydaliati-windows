import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card_list.dart';

/// نظامُ بطاقات التقارير: ما يُعرض، ومتى يُبنى، وكيف تُقسَم الأيام.
void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        // سمةُ التطبيق لا سمةٌ افتراضية: البطاقاتُ تقرأ ألوانَ المعنى
        // (`context.semantic`) من امتدادٍ تُركّبه هذه السمة وحدها.
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: child),
        ),
      ),
    );
    await tester.pump();
  }

  group('ReportCard', () {
    testWidgets('يعرض الترويسة وشبكة الأرقام', (tester) async {
      await pump(
        tester,
        const ReportCard(
          icon: Icons.receipt_long_outlined,
          title: 'فاتورة #18',
          subtitle: 'نقدي · 3 أصناف',
          trailing: '2026-12-22',
          metrics: [
            ReportMetric('الإجمالي', '1,836.64', strong: true),
            ReportMetric('التكلفة', '0.00'),
            ReportMetric('الربح', '1,836.64'),
            ReportMetric('الهامش', '100%'),
          ],
        ),
      );

      expect(find.text('فاتورة #18'), findsOneWidget);
      expect(find.text('نقدي · 3 أصناف'), findsOneWidget);
      expect(find.text('2026-12-22'), findsOneWidget);
      for (final label in ['الإجمالي', 'التكلفة', 'الربح', 'الهامش']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('1,836.64'), findsNWidgets(2));
    });

    testWidgets('التفصيلُ نافذةٌ تُفتح وتُغلق، ولا يُبنى قبل أن يُطلب',
        (tester) async {
      var builds = 0;
      await pump(
        tester,
        ReportCard(
          icon: Icons.receipt_long_outlined,
          title: 'فاتورة #18',
          subtitle: 'نقدي · 3 أصناف',
          expandLabel: 'عرض الأصناف',
          expandedBuilder: (_) {
            builds++;
            return const Text('بانادول 500');
          },
        ),
      );

      expect(builds, 0, reason: 'بطاقةٌ مغلقةٌ لا تبني تفصيلها');
      expect(find.text('بانادول 500'), findsNothing);

      await tester.tap(find.text('عرض الأصناف'));
      await tester.pumpAndSettle();
      expect(builds, 1);
      expect(find.text('بانادول 500'), findsOneWidget);
      // النافذةُ تحمل تعريفَ البطاقة معها: عنوانٌ وسطرٌ تحته.
      expect(find.text('فاتورة #18'), findsNWidgets(2));
      expect(find.text('نقدي · 3 أصناف'), findsNWidgets(2));

      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pumpAndSettle();
      expect(find.text('بانادول 500'), findsNothing);
      expect(find.text('فاتورة #18'), findsOneWidget);
    });

    testWidgets('الوسمُ والحافّةُ الملوّنة للحالة، والإجراءاتُ تعمل',
        (tester) async {
      var pressed = 0;
      await pump(
        tester,
        ReportCard(
          icon: Icons.receipt_long_outlined,
          title: 'فاتورة #4',
          badge: const ReportCardBadge('خسارة', color: Colors.orange),
          accent: Colors.orange,
          actions: [
            ReportCardAction(
              icon: Icons.picture_as_pdf_outlined,
              tooltip: 'تصدير PDF',
              onPressed: () => pressed++,
            ),
          ],
        ),
      );

      expect(find.text('خسارة'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.picture_as_pdf_outlined));
      await tester.pump();
      expect(pressed, 1);
    });
  });

  group('groupByDay', () {
    final today = DateTime.now();
    final yesterday = today.subtract(const Duration(days: 1));
    final older = DateTime(2026, 12, 8, 10);

    testWidgets('يقسم بالأيام، من الأحدث، بعناوينَ بشرية', (tester) async {
      final groups = groupByDay<DateTime>(
        [older, today, yesterday, older],
        dateOf: (d) => d,
        summaryOf: (day) => '${day.length}',
      );

      expect(groups.map((g) => g.label).toList(), [
        'اليوم',
        'أمس',
        '2026-12-08',
      ]);
      expect(groups.last.items.length, 2);
      expect(groups.last.summary, '2');
    });

    testWidgets('العناوينُ تظهر فوق بطاقاتها في القائمة', (tester) async {
      await pump(
        tester,
        ReportCardList<DateTime>(
          groups: groupByDay<DateTime>(
            [today, older],
            dateOf: (d) => d,
            summaryOf: (day) => 'مجموع ${day.length}',
          ),
          cardBuilder: (_, d) => ReportCard(
            icon: Icons.receipt_long_outlined,
            title: 'يوم ${d.day}',
          ),
        ),
      );

      expect(find.text('اليوم'), findsOneWidget);
      expect(find.text('2026-12-08'), findsOneWidget);
      expect(find.text('مجموع 1'), findsNWidgets(2));
      expect(find.byType(ReportCard), findsNWidgets(2));
    });
  });

  group('arabicCount', () {
    test('المفردُ والمثنّى والجمعُ وما بعد العشرة', () {
      expect(arabicCount(1, 'فاتورة واحدة', 'فاتورتان', 'فواتير'),
          'فاتورة واحدة');
      expect(arabicCount(2, 'فاتورة واحدة', 'فاتورتان', 'فواتير'), 'فاتورتان');
      expect(arabicCount(5, 'فاتورة واحدة', 'فاتورتان', 'فواتير'), '5 فواتير');
      expect(arabicCount(10, 'فاتورة واحدة', 'فاتورتان', 'فواتير'),
          '10 فواتير');
      // بعد العشرة يعود التمييزُ مفرداً: «23 فاتورة» لا «23 فواتير».
      expect(arabicCount(23, 'فاتورة واحدة', 'فاتورتان', 'فواتير'),
          '23 فاتورة');
    });
  });
}
