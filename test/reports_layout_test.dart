import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/reports/domain/entities/sales_grid.dart';
import 'package:saydaliati/features/reports/domain/report_period.dart';
import 'package:saydaliati/features/reports/presentation/pages/sales_report_page.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_view_mode.dart';
import 'package:saydaliati/features/reports/report_providers.dart';

/// تخطيطُ تقرير المبيعات في عرضَيه — لا فيضَ في بطاقةٍ ولا في خليّة جدول.
///
/// الفيضُ في فلاتر ليس تحذيراً يُهمَل: شريطٌ أحمرُ مشطَّب يظهر للمستخدم على
/// حافّة ما فاض، وهو ما كان يُرى على عمود «الإجراءات» في الجدول.
void main() {
  final period = ReportPeriod.today(DateTime(2026, 12, 23, 12));

  List<SalesGridInvoice> fixtures() => [
    for (var i = 1; i <= 6; i++)
      SalesGridInvoice(
        saleId: 'sale-$i',
        invoiceNumber: i,
        saleDate: DateTime(2026, 12, 23, 9 + i),
        customerName: i.isEven ? 'صيدلية الشفاء' : '',
        paymentMethod: 1,
        currencyCode: 'SYP',
        currencySymbol: 'ل.س',
        totalAmount: 1836.64 * i,
        cost: 1222.83 * i,
        profit: i.isOdd ? 613.81 * i : -258.77 * i,
        profitMargin: i.isOdd ? 33.4 : -17.47,
        discountAmount: i == 3 ? 50 : 0,
        items: [
          for (var j = 1; j <= 3; j++)
            SalesGridItem(
              brandName: 'بانادول 500 ملغ',
              unitName: 'علبة',
              quantity: j.toDouble(),
              unitPrice: 612.21,
              subTotal: 612.21 * j,
              lineCost: 400.0 * j,
              lineProfit: 212.21 * j,
            ),
        ],
      ),
  ];

  Future<List<String>> pumpAt(
    WidgetTester tester,
    Size size,
    ReportViewMode mode,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final errors = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) {
      errors.add(d.exceptionAsString());
      if (errors.length == 1) debugPrint(d.toString());
    };
    addTearDown(() => FlutterError.onError = old);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          salesGridProvider(
            period.startUtcIso,
            period.endUtcIso,
          ).overrideWith((ref) async => fixtures()),
          reportViewProvider.overrideWith(() => _FixedView(mode)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SalesReportPage(initialPeriod: period),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    FlutterError.onError = old;
    return errors;
  }

  for (final size in const [
    Size(1600, 900),
    Size(1366, 768),
    Size(1000, 700),
    Size(760, 640),
  ]) {
    testWidgets(
      'الجدول بلا فيض عند ${size.width.toInt()}×${size.height.toInt()}',
      (tester) async {
        final errors = await pumpAt(tester, size, ReportViewMode.table);
        expect(errors, isEmpty, reason: errors.take(3).join('\n---\n'));
      },
    );

    testWidgets(
      'البطاقات بلا فيض عند ${size.width.toInt()}×${size.height.toInt()}',
      (tester) async {
        final errors = await pumpAt(tester, size, ReportViewMode.cards);
        expect(errors, isEmpty, reason: errors.take(3).join('\n---\n'));
      },
    );
  }

  testWidgets('البطاقاتُ تتوزّع أعمدةً بعرض النافذة', (tester) async {
    await pumpAt(tester, const Size(1600, 900), ReportViewMode.cards);
    // 1600 ناقصَ الحشوة ÷ 320 ⇒ أربعةُ أعمدة، فستُّ فواتير في صفّين.
    expect(find.byType(Card), findsNWidgets(6));

    await pumpAt(tester, const Size(760, 640), ReportViewMode.cards);
    expect(find.byType(Card), findsNWidgets(6));
  });
}

/// يثبّت وضعَ العرض فلا يقرأ الاختبارُ تفضيلاً محفوظاً.
class _FixedView extends ReportView {
  _FixedView(this._mode);

  final ReportViewMode _mode;

  @override
  ReportViewMode build() => _mode;
}
