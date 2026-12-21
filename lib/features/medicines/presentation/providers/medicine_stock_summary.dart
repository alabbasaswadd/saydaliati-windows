import 'package:saydaliati/features/stock/domain/entities/stock.dart';

/// أقلّ نافذةٍ يعرضها تقرير الصلاحية — لا رقمٌ مخترَع هنا.
const int kExpiringSoonDays = 30;

/// ما يقوله جدول المخزون عن دواءٍ واحد، مجمَّعاً على دفعاته — منقول من
/// الموبايل: كم بقي منه، ومتى تنتهي أقرب دفعة.
class MedicineStockSummary {
  const MedicineStockSummary({required this.quantity, this.nearestExpiry});

  final double quantity;

  /// أقرب انتهاءٍ بين الدفعات التي **ما زال فيها شيء**: دفعةٌ نفدت لا تجرّ
  /// شارة انتهاءٍ على دواءٍ لم يعد يحمل منها شيئاً.
  final DateTime? nearestExpiry;

  /// الأيام حتى أقرب انتهاء؛ سالبةٌ بعد انقضائه.
  int? daysLeft([DateTime? now]) {
    final e = nearestExpiry;
    if (e == null) return null;
    final today = now ?? DateTime.now();
    return DateTime(e.year, e.month, e.day)
        .difference(DateTime(today.year, today.month, today.day))
        .inDays;
  }

  bool expired([DateTime? now]) => (daysLeft(now) ?? 1) < 0;

  bool expiringSoon([DateTime? now]) {
    final d = daysLeft(now);
    return d != null && d >= 0 && d <= kExpiringSoonDays;
  }

  /// يجمع المخزون حسب الدواء.
  static Map<String, MedicineStockSummary> fromStocks(Iterable<Stock> stocks) {
    final qty = <String, double>{};
    final nearest = <String, DateTime>{};
    for (final s in stocks) {
      qty[s.medicineId] = (qty[s.medicineId] ?? 0) + s.quantityAvailable;
      final e = s.expiryDate;
      if (e == null || s.quantityAvailable <= 0) continue;
      final cur = nearest[s.medicineId];
      if (cur == null || e.isBefore(cur)) nearest[s.medicineId] = e;
    }
    return {
      for (final id in qty.keys)
        id: MedicineStockSummary(quantity: qty[id]!, nearestExpiry: nearest[id]),
    };
  }
}
