import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';
import 'package:saydaliati/core/providers/core_providers.dart';

/// سطرٌ في تقرير فواتير التسوية (إدخال/إخراج جرد) — نظيرُ نموذج الموبايل
/// حرفاً بحرف، فالخادم واحد.
class StockAdjustmentRow {
  const StockAdjustmentRow({
    required this.date,
    required this.medicineName,
    required this.isIncrease,
    required this.quantity,
    required this.value,
    this.expiryDate,
    this.note,
  });

  final DateTime date;
  final String medicineName;
  final DateTime? expiryDate;
  final bool isIncrease; // إدخال (زيادة) أو إخراج (نقص)
  final double quantity;
  final double value;
  final String? note;

  factory StockAdjustmentRow.fromJson(Map<String, dynamic> j) =>
      StockAdjustmentRow(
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
