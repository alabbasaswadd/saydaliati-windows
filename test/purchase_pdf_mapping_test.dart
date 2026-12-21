import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/features/purchases/domain/entities/purchase.dart';
import 'package:saydaliati/features/reports/presentation/utils/invoice_grid_pdf.dart';

void main() {
  test('a saved purchase maps to the report invoice the PDF draws', () {
    final p = Purchase(
      id: 'p1',
      purchaseDate: DateTime(2026, 12, 1),
      supplierName: 'مستودع الشفاء',
      totalAmount: 5000,
      discountAmount: 200,
      invoiceNumber: 31,
      items: [
        PurchaseLine(
          medicineName: 'بنادول',
          unitName: 'علبة',
          unitPrice: 1000,
          quantity: 5,
          bonusQuantity: 1,
          subTotal: 5000,
          expiryDate: DateTime(2027, 5, 31),
        ),
      ],
    );
    final g = purchaseToGridInvoice(p);
    expect(g.purchaseId, 'p1');
    expect(g.invoiceNumber, 31);
    expect(g.supplierName, 'مستودع الشفاء');
    expect(g.itemsCount, 1);
    expect(g.bonusQuantity, 1);
    expect(g.items.single.brandName, 'بنادول');
    expect(g.items.single.expiryDate, DateTime(2027, 5, 31));

    final opening = purchaseToGridInvoice(p.copyWith(isOpeningBalance: true));
    expect(opening.supplierName, 'أول المدة');
  });
}
