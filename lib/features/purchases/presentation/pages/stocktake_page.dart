import 'package:flutter/material.dart';
import 'package:saydaliati/features/purchases/presentation/pages/stocktake_entry_page.dart';
import 'package:saydaliati/features/reports/presentation/pages/stocktake_report_page.dart';

/// «الجرد» — شاشةٌ واحدة بتبويبين: **إدخال الجرد** (عدّ الرفّ صنفاً صنفاً)
/// و**عرض الجرد** (المخزون الموجود بقيمته بالكلفة أو بالمبيع).
///
/// كانا شاشتين باسمٍ واحد في الشريط الجانبي — إحداهما في العمليات والأخرى في
/// التقارير — فلا يدري الصيدلي أيّهما «الجرد». والعملان وجهان لشيءٍ واحد:
/// يُدخَل الجرد ثم يُراجَع، فمكانهما معاً.
///
/// التبويبان مُركَّبان معاً (`IndexedStack` لا `TabBarView`): الانتقال إلى
/// العرض وسطَ جردٍ لا يمسح سطر الإدخال ولا موضع الجدول.
class StocktakePage extends StatefulWidget {
  const StocktakePage({this.initialTab = 0, super.key});

  /// 0 = إدخال الجرد، 1 = عرض الجرد.
  final int initialTab;

  @override
  State<StocktakePage> createState() => _StocktakePageState();
}

class _StocktakePageState extends State<StocktakePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs =
      TabController(
        length: 2,
        vsync: this,
        initialIndex: widget.initialTab.clamp(0, 1),
      )..addListener(() {
        if (!_tabs.indexIsChanging) setState(() {});
      });

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الجرد'),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(icon: Icon(Icons.edit_note_outlined), text: 'إدخال الجرد'),
            Tab(icon: Icon(Icons.table_chart_outlined), text: 'عرض الجرد'),
          ],
        ),
      ),
      body: IndexedStack(
        index: _tabs.index,
        children: const [
          StocktakeEntryPage(embedded: true),
          StocktakeReportPage(embedded: true),
        ],
      ),
    );
  }
}
