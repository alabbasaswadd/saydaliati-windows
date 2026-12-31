import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:saydaliati/features/sales/data/dtos/sale_dto.dart';
import 'package:saydaliati/features/sales/data/mappers/sale_mapper.dart';
import 'package:saydaliati/features/sales/presentation/utils/invoice_pdf.dart';

SaleInvoiceSource _line(
  String name, {
  double qty = 1,
  double price = 100,
  double discount = 0,
  String unit = 'علبة',
}) =>
    (
      name: name,
      unit: unit,
      quantity: qty,
      price: price,
      discount: discount,
      total: qty * price - discount,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('السطر المجّاني يصير بونصاً على سطره المدفوع', () {
    final lines = mergeFreeLines([
      _line('بانادول', qty: 10),
      _line('بانادول', qty: 2, price: 0),
      _line('بانادول', qty: 1, discount: 100),
    ]);
    expect(lines, hasLength(1));
    expect(lines.single.quantity, 10);
    expect(lines.single.bonus, 3);
    expect(lines.single.total, 1000);
  });

  test('مجّانيّ بلا سطرٍ مدفوع يبقى سطراً، والوحدةُ المختلفة لا تُدمَج', () {
    final lines = mergeFreeLines([
      _line('بانادول', qty: 5),
      _line('بانادول', qty: 1, price: 0, unit: 'ظرف'),
      _line('سيتامول', qty: 2, price: 0),
      _line('سيتامول', qty: 3, price: 0),
    ]);
    expect(lines.map((l) => (l.name, l.quantity, l.bonus)), [
      ('بانادول', 5.0, 0.0),
      ('بانادول', 0.0, 1.0),
      ('سيتامول', 0.0, 5.0),
    ]);
  });

  test('البونص لا يُكرَّر حين يتكرّر الدواء، والحسمُ الجزئيّ ليس بونصاً', () {
    final lines = mergeFreeLines([
      _line('أوغمنتين', qty: 2, discount: 50),
      _line('أوغمنتين', qty: 4),
      _line('أوغمنتين', qty: 1, price: 0),
    ]);
    expect(lines.map((l) => l.bonus), [1, 0]);
    expect(lines.first.discount, 50);
  });

  test('اسم الزبون يُقرأ من ردّ الخادم، والمبالغ بعملة الفاتورة', () {
    final sale = SaleDto.fromJson({
      'id': 's',
      'invoiceNumber': 7,
      'customer': {'firstName': 'أحمد', 'lastName': 'المحمد'},
      'totalAmount': 10,
      'items': [
        {
          'quantity': 2,
          'individual': 5,
          'subTotal': 10,
          'medicine': {'brandName': 'X'},
        },
      ],
    }).toEntity();
    final doc = saleInvoiceDoc(sale, currencyCode: 'USD', rate: 3);
    expect(doc.customerName, 'أحمد المحمد');
    expect(doc.total, 30);
    expect(doc.lines.single.price, 15);
    expect(
      SaleDto.fromJson(const {'id': 's'}).toEntity().customerName,
      isEmpty,
    );
  });

  test('الطابعة الحرارية: إيصالٌ بعرض الورقة، ولفّةٌ قصيرة تُكمل صفحةً ثانية',
      () async {
    final doc = SaleInvoiceDoc(
      invoiceNumber: 0,
      date: DateTime(2026, 12, 29, 14, 35),
      customerName: 'أحمد المحمد 2',
      paymentLabel: 'نقدي',
      currencyCode: 'SYP',
      discount: 5000,
      total: 245000.5,
      lines: mergeFreeLines([
        _line('بانادول إكسترا 500 ملغ شراب', qty: 10, price: 12500, discount: 500),
        _line('Augmentin 1g', qty: 3, price: 40500),
        _line('Augmentin 1g', qty: 1, price: 0),
      ]),
    );
    for (final width in [58.0, 80.0]) {
      final bytes = await buildSaleInvoicePdf(
        doc.numbered(width == 80 ? 1024 : 0),
        pharmacyName: 'صيدلية الشفاء',
        format: PdfPageFormat(
            width * PdfPageFormat.mm, 120 * PdfPageFormat.mm),
      );
      expect(bytes.length, greaterThan(3000));
      final out = Platform.environment['INVOICE_PDF_OUT'];
      if (out != null) File('$out/r${width.toInt()}.pdf').writeAsBytesSync(bytes);
    }
  });

  for (final (name, count) in [('short', 5), ('long', 70)]) {
    test('الفاتورة تُبنى: $count صنفاً', () async {
      final bytes = await buildSaleInvoicePdf(
        SaleInvoiceDoc(
          invoiceNumber: 1024,
          date: DateTime(2026, 12, 29, 14, 35),
          customerName: count > 10 ? '' : 'أحمدُ المحمّد 2',
          paymentLabel: 'نقدي',
          currencyCode: 'SYP',
          discount: count > 10 ? 0 : 5000,
          total: 245000.5,
          lines: mergeFreeLines([
            for (var i = 1; i <= count; i++)
              _line(
                i.isEven ? 'بانادول إكسترا 500 ملغ شراب $i' : 'Augmentin 1g #$i',
                qty: 10.0 + i,
                price: 12500,
                discount: count < 10 && i == 2 ? 1500 : 0,
              ),
            _line('Augmentin 1g #1', qty: 2, price: 0),
          ]),
        ),
        pharmacyName: 'صيدلية الشفاء',
      );
      expect(bytes.length, greaterThan(5000));

      // للمعاينة اليدوية: INVOICE_PDF_OUT=<folder> flutter test …
      final out = Platform.environment['INVOICE_PDF_OUT'];
      if (out != null) File('$out/$name.pdf').writeAsBytesSync(bytes);
    });
  }
}
