import 'package:freezed_annotation/freezed_annotation.dart';

part 'purchase.freezed.dart';

/// A purchase invoice (read side).
@freezed
abstract class Purchase with _$Purchase {
  const factory Purchase({
    required String id,
    required DateTime purchaseDate,
    @Default('') String supplierName,
    @Default('') String supplierId,

    /// طريقة الدفع (رقم السلك — راجع PaymentMethod.fromWire).
    @Default(1) int paymentMethod,
    required double totalAmount,
    @Default(0) double discountAmount,
    @Default(0) int invoiceNumber,
    @Default('') String paymentAccountId,

    /// مستودعُ الفاتورة — يُعيد التعديلُ أثرَها إليه لا إلى مستودع الجهاز.
    /// فارغٌ إن لم يُعِده الخادم.
    @Default('') String warehouseId,

    @Default(<PurchaseLine>[]) List<PurchaseLine> items,

    /// فاتورة أول المدة — مخزون افتتاحي بلا مورّد، مقيَّدة مقابل رأس المال.
    @Default(false) bool isOpeningBalance,
  }) = _Purchase;
}

@freezed
abstract class PurchaseLine with _$PurchaseLine {
  const factory PurchaseLine({
    required String medicineName,
    required String unitName,
    required double unitPrice,
    required double quantity,

    /// كمية البونص المُستلَمة مجّاناً — بلا ثمن وبكلفة صفر، فبيعها ربح صافٍ.
    @Default(0) double bonusQuantity,

    @Default(0) double discount,
    required double subTotal,
    @Default('') String medicineId,
    @Default('') String unitId,
    DateTime? expiryDate,
  }) = _PurchaseLine;
}
