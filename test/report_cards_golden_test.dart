import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_card_list.dart';
import 'package:saydaliati/features/reports/presentation/widgets/report_line_table.dart';

/// لقطةٌ مرجعية لتصميم بطاقات التقارير — بخطّ التطبيق نفسِه وباتّجاهه.
///
/// ليست اختبارَ منطق: هي عقدُ الشكل. تغييرٌ في البطاقة أو عنوانِ اليوم أو
/// شبكةِ الأرقام يُسقط هذا الاختبار، فيُرى ما تغيّر قبل أن يصل إلى صيدلية.
/// التحديثُ المقصود: `flutter test --update-goldens`.
void main() {
  testWidgets('تقرير المبيعات بالبطاقات', (tester) async {
    // الخطُّ يُحمَّل داخل الاختبار: `rootBundle` لا يكون جاهزاً في `setUpAll`
    // قبل أن يُركِّب `testWidgets` ربطَه.
    final loader = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo-Variable.ttf'));
    await loader.load();
    // أيقوناتُ ماتيريال كذلك — لقطةٌ بمربّعاتٍ فارغة مكان الأيقونات لا تُري
    // التصميم.
    try {
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    } catch (_) {
      // غيابُ الخطّ في حزمة الاختبار لا يُسقط اللقطة.
    }

    tester.view.physicalSize = const Size(900, 1180);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            appBar: AppBar(title: const Text('تقرير المبيعات')),
            body: ReportCardList<_Invoice>(
              header: const _StatsStrip(),
              groups: [
                ReportGroup<_Invoice>(
                  label: 'اليوم',
                  summary: '1,836.64 ل.س · فاتورة واحدة',
                  items: const [
                    _Invoice(
                      number: 18,
                      party: 'نقدي',
                      total: '1,836.64',
                      cost: '0.00',
                      profit: '1,836.64',
                      margin: '100%',
                      items: 3,
                    ),
                  ],
                ),
                ReportGroup<_Invoice>(
                  label: '2026-12-08',
                  summary: '2,215.50 ل.س · فاتورتان',
                  items: const [
                    _Invoice(
                      number: 17,
                      party: 'صيدلية الشفاء',
                      total: '733.90',
                      cost: '185.00',
                      profit: '548.90',
                      margin: '74.79%',
                      items: 2,
                    ),
                    _Invoice(
                      number: 16,
                      party: 'نقدي',
                      total: '1,481.60',
                      cost: '1,222.83',
                      profit: '-258.77',
                      margin: '-17.47%',
                      items: 1,
                      loss: true,
                    ),
                  ],
                ),
              ],
              cardBuilder: (context, inv) => _card(context, inv),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // بطاقةٌ مفتوحة في اللقطة: التفصيلُ جزءٌ من التصميم لا ملحقٌ به.
    await tester.tap(find.text('عرض الأصناف').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sales_report_cards.png'),
    );
    // اللقطةُ مُولَّدةٌ على ويندوز، ورسمُ الخطوط يختلف بين الأنظمة — فتشغيلُها
    // على غيره يُسقطها بفروقِ تنعيمٍ لا بفروقِ تصميم.
  }, skip: !Platform.isWindows);
}

class _Invoice {
  const _Invoice({
    required this.number,
    required this.party,
    required this.total,
    required this.cost,
    required this.profit,
    required this.margin,
    required this.items,
    this.loss = false,
  });

  final int number;
  final String party;
  final String total;
  final String cost;
  final String profit;
  final String margin;
  final int items;
  final bool loss;
}

Widget _card(BuildContext context, _Invoice inv) {
  final theme = Theme.of(context);
  final profitColor =
      inv.loss ? theme.colorScheme.error : const Color(0xFF2E7D32);
  final warning = const Color(0xFFEF6C00);

  return ReportCard(
    icon: Icons.receipt_long_outlined,
    title: 'فاتورة #${inv.number}',
    subtitle:
        '${inv.party} · نقدي · ${arabicCount(inv.items, 'صنف واحد', 'صنفان', 'أصناف')}',
    trailing: '2026-12-08',
    accent: inv.loss ? warning : null,
    badge: inv.loss ? ReportCardBadge('خسارة', color: warning) : null,
    metrics: [
      ReportMetric('الإجمالي', inv.total,
          color: theme.colorScheme.primary, strong: true),
      ReportMetric('التكلفة', inv.cost),
      ReportMetric('الربح', inv.profit, color: profitColor),
      ReportMetric('الهامش', inv.margin, color: profitColor),
    ],
    expandLabel: 'عرض الأصناف',
    expandedBuilder: (context) => const ReportLineTable(
      headers: ['الإفرادي', 'الكمية', 'الإجمالي'],
      lines: [
        ReportLine(
          title: 'بانادول 500 ملغ',
          subtitle: 'علبة',
          values: ['612.21', '2', '1,224.42'],
        ),
        ReportLine(
          title: 'بروفين جل',
          subtitle: 'أنبوب',
          values: ['612.21', '1', '612.21'],
        ),
      ],
    ),
    actions: [
      ReportCardAction(
        icon: Icons.picture_as_pdf_outlined,
        tooltip: 'تصدير PDF',
        onPressed: () {},
      ),
      ReportCardAction(
        icon: Icons.assignment_return_outlined,
        tooltip: 'مرتجع',
        onPressed: () {},
      ),
    ],
  );
}

class _StatsStrip extends StatelessWidget {
  const _StatsStrip();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (label, value, color) in [
          ('الربح الإجمالي', '2,127.00 ل.س', const Color(0xFF2E7D32)),
          ('إجمالي الإيراد', '4,052.14 ل.س', null),
          ('تكلفة البضاعة', '1,407.83 ل.س', theme.colorScheme.secondary),
          ('عدد الفواتير', '3', null),
        ])
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.cardTheme.color,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: theme.textTheme.labelSmall),
                const SizedBox(width: 8),
                Text(
                  value,
                  style: theme.textTheme.labelLarge?.copyWith(color: color),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
