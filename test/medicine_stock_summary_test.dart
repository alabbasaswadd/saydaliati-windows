import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicine_stock_summary.dart';
import 'package:saydaliati/features/stock/domain/entities/stock.dart';

Stock _s(String med, double q, [DateTime? exp]) => Stock(
      id: '$med-$q-$exp',
      medicineId: med,
      medicineName: med,
      quantityAvailable: q,
      purchasePrice: 0,
      sellingPrice: 0,
      expiryDate: exp,
    );

void main() {
  test('sums batches and picks the nearest expiry among non-empty ones', () {
    final m = MedicineStockSummary.fromStocks([
      _s('a', 5, DateTime(2027, 5, 31)),
      _s('a', 3, DateTime(2026, 12, 31)),
      _s('a', 0, DateTime(2026, 1, 31)), // نفدت: لا تجرّ الانتهاء
      _s('b', 0),
    ]);
    expect(m['a']!.quantity, 8);
    expect(m['a']!.nearestExpiry, DateTime(2026, 12, 31));
    expect(m['b']!.quantity, 0);
    expect(m['b']!.nearestExpiry, isNull);
  });

  test('expired / expiring soon relative to today', () {
    final now = DateTime(2026, 12, 21);
    final soon = MedicineStockSummary(
        quantity: 1, nearestExpiry: DateTime(2027, 1, 10));
    final past = MedicineStockSummary(
        quantity: 1, nearestExpiry: DateTime(2026, 11, 30));
    final far = MedicineStockSummary(
        quantity: 1, nearestExpiry: DateTime(2028, 1, 31));
    expect(soon.expiringSoon(now), isTrue);
    expect(soon.expired(now), isFalse);
    expect(past.expired(now), isTrue);
    expect(far.expiringSoon(now), isFalse);
  });
}
