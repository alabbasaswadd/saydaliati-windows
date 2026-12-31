import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';
import 'package:saydaliati/core/providers/core_providers.dart';
import 'package:saydaliati/core/refresh/ledger_refresh.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';

/// سطرٌ في تقرير فواتير التسوية (إدخال/إخراج جرد) — نظيرُ نموذج الموبايل
/// حرفاً بحرف، فالخادم واحد.
class StockAdjustmentRow {
  const StockAdjustmentRow({
    required this.date,
    required this.medicineName,
    required this.isIncrease,
    required this.quantity,
    required this.value,
    this.id = '',
    this.canEdit = false,
    this.expiryDate,
    this.note,
  });

  final String id;

  /// تسويةُ جردٍ يعرف الخادم سندَها؛ خادمٌ أقدم لا يرسلها فتبقى للعرض.
  final bool canEdit;
  final DateTime date;
  final String medicineName;
  final DateTime? expiryDate;
  final bool isIncrease; // إدخال (زيادة) أو إخراج (نقص)
  final double quantity;
  final double value;
  final String? note;

  factory StockAdjustmentRow.fromJson(Map<String, dynamic> j) =>
      StockAdjustmentRow(
        id: (j['id'] ?? '').toString(),
        canEdit: j['canEdit'] == true,
        date: DateTime.tryParse('${j['date']}')?.toLocal() ?? DateTime(1970),
        medicineName: (j['medicineName'] ?? '').toString(),
        expiryDate: j['expiryDate'] != null
            ? DateTime.tryParse('${j['expiryDate']}')?.toLocal()
            : null,
        isIncrease: j['isIncrease'] == true,
        quantity: ((j['quantity'] ?? 0) as num).toDouble(),
        value: ((j['value'] ?? 0) as num).toDouble(),
        note: j['note'] as String?,
      );
}

/// تعديلُ فاتورة تسوية وحذفُها: الخادم يُعيد المخزونَ والسندَ معها، ويرفض ما
/// يُخرج أحدَهما عن الآخر (بِيع بعضُه، أو تغيّرت كلفةُ دفعته).
class StockAdjustmentActions {
  const StockAdjustmentActions(this._api);

  final ApiClient _api;

  Future<void> update(String id, double quantity, String note) => _api.put(
        ApiEndpoints.stockAdjustmentById(id),
        data: {'quantity': quantity, 'note': note},
      );

  Future<void> delete(String id) =>
      _api.delete(ApiEndpoints.stockAdjustmentById(id));
}

final stockAdjustmentActionsProvider = Provider<StockAdjustmentActions>(
    (ref) => StockAdjustmentActions(ref.watch(apiClientProvider)));

/// ما يُعاد قراءتُه بعد تسويةٍ أُنشئت أو عُدّلت أو حُذفت: الرفُّ والدفتر.
void refreshAfterStockAdjustment(WidgetRef ref) {
  ref
    ..invalidate(stockAdjustmentsProvider)
    ..invalidate(stockListProvider)
    ..invalidate(inventoryReportProvider)
    ..invalidate(dashboardProvider);
  refreshLedgerViews(ref);
}

/// فواتير التسوية خلال فترة (مفتاحها ISO بداية/نهاية UTC). Online.
///
/// مزوّدٌ يدويّ في ملفٍّ مستقلّ (لا codegen فلا build_runner)، ويُبقي نتيجته
/// دقيقتين بعد مغادرة الشاشة على عادة بقيّة التقارير في report_providers.
final stockAdjustmentsProvider = FutureProvider.autoDispose.family<
    List<StockAdjustmentRow>, ({String startIso, String endIso})>((ref, p) async {
  final link = ref.keepAlive();
  final timer = Timer(const Duration(minutes: 2), link.close);
  ref.onDispose(timer.cancel);

  final data = await ref.watch(apiClientProvider).get(
    ApiEndpoints.stockAdjustmentsReport,
    queryParameters: {'from': p.startIso, 'to': p.endIso},
  );
  final list = (data as List?) ?? const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(StockAdjustmentRow.fromJson)
      .toList();
});
