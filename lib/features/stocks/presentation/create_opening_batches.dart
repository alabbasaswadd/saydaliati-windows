import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/features/catalog/domain/net_price_hint.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/purchases/domain/entities/create_purchase_input.dart';
import 'package:saydaliati/features/purchases/domain/opening_balance_pricing.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';

/// يُقيّد دفعاتٍ وُجدت على الرفّ ولا سجلَّ لها — **فاتورةَ أول مدّة**.
///
/// التسويةُ تضبط كميةَ دفعةٍ قائمة؛ وما ليس له سجلٌّ أصلاً لا يُضبَط بل
/// يدخل المخزونَ بقيده المحاسبيّ كما يدخل أيُّ شراء. وهو المسارُ نفسُه الذي
/// تسلكه «إضافة من الكاتلوغ بكمية أول المدّة».
///
/// يُرجع رسالةَ الخطأ، أو `null` عند النجاح.
Future<String?> createOpeningBatches({
  required WidgetRef ref,
  required Medicine medicine,
  required String warehouseId,
  required List<({DateTime? expiry, double quantity})> batches,
}) async {
  final base = ref.read(baseCurrencyProvider);
  if (base == null) return 'لا عملة أساسية — لم تُقيَّد الكميات';

  final units = medicine.units;
  if (units.isEmpty) return 'الدواء بلا وحدة مسعَّرة — لم تُقيَّد الكميات';

  // الكمية تُعدّ بالوحدة الأساسية (العلبة كما على الرفّ).
  final unit = units.firstWhere(
    (u) => u.conversionFactor == 1,
    orElse: () => units.firstWhere(
      (u) => u.isDefault,
      orElse: () => units.first,
    ),
  );
  final cost = (await netPriceHintOfMedicine(ref, medicine)).forUnit(unit) ??
      OpeningBalancePricing.suggestedCost(unit.salePrice, '');
  final total = batches.fold<double>(0, (t, b) => t + b.quantity * cost);

  final result = await ref.read(purchaseRepositoryProvider).create(
        CreatePurchaseInput(
          currencyId: base.id,
          warehouseId: warehouseId,
          purchaseDate: DateTime.now(),
          totalAmount: total,
          paymentMethod: PaymentMethod.cash,
          isOpeningBalance: true,
          note: 'دفعات وُجدت عند الجرد',
          // سطرٌ لكل دفعة: الخادم يجمع المخزون بمفتاح
          // (مستودع + دواء + صلاحية + وحدة)، فالتواريخُ المختلفة دفعاتٌ
          // مستقلّة — وهو المقصود.
          lines: [
            for (final b in batches)
              CreatePurchaseLineInput(
                medicineId: medicine.id,
                unitId: unit.unitId,
                unitPrice: cost,
                quantity: b.quantity,
                expiryDate: b.expiry,
              ),
          ],
        ),
      );

  return result.fold((_) => null, failureMessageOf);
}
