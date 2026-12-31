import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/accounts/domain/statement_words.dart';
import 'package:saydaliati/features/accounts/presentation/utils/account_statement_excel.dart';
import 'package:saydaliati/features/accounts/presentation/utils/account_statement_pdf.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/presentation/medicine_pdf.dart';
import 'package:saydaliati/features/reports/domain/entities/purchases_grid.dart';
import 'package:saydaliati/features/reports/presentation/utils/invoice_grid_pdf.dart';

/// التقاريرُ تُبنى بلا إنترنت، وباسم صيدليةٍ فيه أرقامٌ لاتينية وتشكيل —
/// وهو ما كان يُسقط مكتبة pdf.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const name = 'صيدليّة الشفاء 2';

  final statement = AccountStatement(
    accountId: 'a',
    accountCode: '1101',
    accountName: 'الصندوق 1',
    openingBalance: 100,
    closingBalance: 70,
    baseCurrencyCode: 'SYP',
    entries: [
      AccountStatementLine(
        journalEntryId: 'j',
        date: DateTime(2026, 12, 5, 10),
        description: 'دفعة للمورّد 15 (نقداً)',
        debit: 0,
        credit: 30,
        runningBalance: 70,
      ),
    ],
  );
  final words = StatementWords.of(const Account(
      id: 'a', code: '1101', name: 'الصندوق', accountType: AccountType.asset,
      isActive: true, currentBalance: 70, isSystem: true));

  test('كشف Excel: الاسم والفترة فوق، والرصيد بكلام الصيدلي', () {
    final sheet = accountStatementSheet(statement,
        words: words,
        pharmacyName: name,
        from: DateTime(2026, 12),
        to: DateTime(2027));
    expect(sheet.heading.first, name);
    expect(sheet.heading.last,
        'من 2026-12-01 إلى 2026-12-31 · المبالغ بعملة SYP');
    expect(sheet.headers, contains('دائن (خرج)'));
    expect(sheet.rows.first.last, 100);
    expect(sheet.rows[1], ['2026-12-05', 'دفعة للمورّد 15 (نقداً)', null, 30, 70]);
    expect(sheet.rows[2], [null, 'المجموع', 0, 30, 70]);
    expect(sheet.rows[3], [null, 'الموجود في الحساب', null, null, 70]);
  });

  test('ملفات PDF تُبنى بالاسم', () async {
    const item = CatalogItem(
        id: '1', sakoCode: 'S1', genericName: 'Paracetamol',
        brandName: 'Panadol 500mg', brandNameArabic: 'بنادول 500 ملغ',
        foreignName: 'Panadol', strength: 500, barcode: '900123', dosageForm: 1,
        manufacturerName: 'شركة GSK 2', description: '', note: 'علبة 24 قرص',
        usage: 'قرص كل 8 ساعات', dosage: '1-2 قرص', netPrice: 1.5,
        pricePublic: 3000, currency: 'SYP');
    final files = await Future.wait([
      buildAccountStatementPdf(statement, pharmacyName: name, words: words),
      buildMedicinePdf(item, const [item], pharmacyName: name),
      buildPurchaseInvoicePdf(
        PurchasesGridInvoice(
          purchaseId: 'p', invoiceNumber: 5, purchaseDate: DateTime(2026),
          supplierName: 'مستودع 3 (دمشق)', discountAmount: 0, totalAmount: 10,
          itemsCount: 1, bonusQuantity: 0,
          items: const [
            PurchasesGridItem(
              brandName: 'بنادول Extra 500 ملغ', unitName: 'علبة 24',
              quantity: 1, bonusQuantity: 0, unitPrice: 10, discount: 0,
              subTotal: 10,
            ),
          ],
        ),
        pharmacyName: name,
      ),
    ]);
    for (final f in files) {
      expect(f.length, greaterThan(5000));
    }
  });
}
