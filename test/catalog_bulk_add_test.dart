import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/enums/dosage_form.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/domain/catalog_pricing.dart';
import 'package:saydaliati/features/catalog/presentation/catalog_bulk_add_dialog.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';

CatalogItem _item({
  String barcode = '',
  String brand = 'Panadol',
  String company = 'GSK',
  double price = 10,
  String currency = 'USD',
}) =>
    CatalogItem(
      id: 'c1',
      sakoCode: 's',
      genericName: 'Paracetamol',
      brandName: brand,
      brandNameArabic: '',
      foreignName: '',
      strength: 0,
      barcode: barcode,
      dosageForm: 0,
      manufacturerName: company,
      description: '',
      note: '',
      usage: '',
      dosage: '',
      pricePublic: price,
      currency: currency,
    );

Medicine _med(String id, {String barcode = '', String brand = 'Other'}) =>
    Medicine(
      id: id,
      brandName: brand,
      genericName: 'x',
      barcode: barcode,
      dosageForm: DosageForm.values.first,
      categoryId: 'c',
      manufacturerName: 'GSK',
    );

void main() {
  test('owned match: any barcode token, else name + company', () {
    final owned = [_med('a', barcode: '111,222'), _med('b', brand: 'Panadol')];
    expect(matchOwnedMedicine(_item(barcode: '999, 222'), owned)?.id, 'a');
    expect(matchOwnedMedicine(_item(), owned)?.id, 'b');
    expect(
        matchOwnedMedicine(_item(brand: 'Panadol', company: 'Other'), owned),
        isNull);
  });

  test('catalog price converts to base currency', () {
    const syp = Currency(
        id: 'syp',
        code: 'SYP',
        name: 'ليرة',
        symbol: 'ل.س',
        exchangeRate: 1,
        isBaseCurrency: true,
        isActive: true);
    const usd = Currency(
        id: 'usd',
        code: 'USD',
        name: 'دولار',
        symbol: r'$',
        exchangeRate: 1 / 13000, // دولار لكل ليرة
        isBaseCurrency: false,
        isActive: true);
    final p = catalogSalePriceInBase(_item(), syp, [syp, usd]);
    expect(p, closeTo(130000, 0.001)); // ١٠ دولارات ← ١٣٠ ألف ليرة
    expect(catalogSalePriceInBase(_item(currency: 'SYP', price: 500), syp,
            [syp, usd]),
        500);
    expect(catalogSalePriceInBase(_item(price: 0), syp, const [syp]), 0);
    // بلا سعر صرف: صفرٌ يُملأ، لا عشرُ دولاراتٍ تُقرأ عشرَ ليرات.
    expect(
        catalogSalePriceInBase(
            _item(), syp, [syp, usd.copyWith(exchangeRate: 0)]),
        0);
  });

  test('same generic + company is NOT the same medicine', () {
    // كلاهما Paracetamol من GSK لكن باسمين تجاريين مختلفين.
    final owned = [_med('a', brand: 'Panadol Extra')];
    expect(matchOwnedMedicine(_item(brand: 'Panadol Night'), owned), isNull);
  });
}
