import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/features/sales/data/dtos/sale_dto.dart';
import 'package:saydaliati/features/sales/domain/entities/sale.dart';

extension SaleDtoMapper on SaleDto {
  Sale toEntity() => Sale(
        id: id ?? '',
        invoiceNumber: invoiceNumber ?? 0,
        customerId: customerId ?? '',
        customerName: [customer?.firstName, customer?.lastName]
            .map((n) => (n ?? '').trim())
            .where((n) => n.isNotEmpty)
            .join(' '),
        saleDate: saleDate ?? DateTime.now(),
        totalAmount: (totalAmount ?? 0).toDouble(),
        discountAmount: (discountAmount ?? 0).toDouble(),
        paymentMethod: PaymentMethod.fromWire(paymentMethod),
        currencyCode: currency?.code ?? '',
        originalCurrencyId: originalCurrencyId ?? '',
        exchangeRate: (exchangeRate ?? 1).toDouble(),
        isPrescription: isPrescription ?? false,
        paymentAccountId: paymentAccountId ?? '',
        warehouseId: warehouseId ?? '',
        items: (items ?? const []).map((i) => i.toEntity()).toList(),
      );
}

extension SaleItemDtoMapper on SaleItemDto {
  SaleLine toEntity() {
    final qty = (quantity ?? 0).toDouble();
    final price = (individual ?? 0).toDouble();
    final disc = (discount ?? 0).toDouble();
    return SaleLine(
      medicineId: medicineId ?? '',
      unitId: unitId ?? '',
      stockId: stockId ?? '',
      medicineName: medicine?.brandName ?? medicine?.genericName ?? '',
      unitName: unit?.name ?? '',
      individual: price,
      quantity: qty,
      discount: disc,
      subTotal: (subTotal ?? (qty * price - disc)).toDouble(),
      unitCost: (unitCost ?? 0).toDouble(),
    );
  }
}
