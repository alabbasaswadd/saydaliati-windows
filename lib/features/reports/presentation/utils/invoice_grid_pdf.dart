import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:saydaliati/features/purchases/domain/entities/purchase.dart';
import 'package:saydaliati/features/reports/domain/entities/purchases_grid.dart';
import 'package:saydaliati/features/reports/domain/entities/sales_grid.dart';
import 'package:saydaliati/features/sales/presentation/utils/invoice_pdf.dart';
import 'package:saydaliati/features/shortages/shortages_export.dart' show bidiSafe;

const PdfColor _brand = PdfColor.fromInt(0xFF096844);
const PdfColor _brandDark = PdfColor.fromInt(0xFF064D32);

const _payLabels = {
  1: 'نقدي',
  2: 'بطاقة ائتمان',
  3: 'بطاقة خصم',
  4: 'تحويل بنكي',
  5: 'محفظة إلكترونية',
  6: 'آجل',
};

Future<pw.MemoryImage?> _logo() async {
  try {
    final bytes = await rootBundle.load('assets/icon/app_icon.png');
    return pw.MemoryImage(bytes.buffer.asUint8List());
  } catch (_) {
    return null;
  }
}

pw.Widget _header(pw.MemoryImage? logo, pw.Font bold, pw.Font regular,
    String pharmacyName, String docTitle, String docSub) {
  return pw.Container(
    padding: const pw.EdgeInsets.all(14),
    decoration: const pw.BoxDecoration(
      color: _brand,
      borderRadius: pw.BorderRadius.all(pw.Radius.circular(10)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Row(children: [
          if (logo != null)
            pw.Container(
              width: 42,
              height: 42,
              decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(8)),
              padding: const pw.EdgeInsets.all(3),
              child: pw.Image(logo),
            ),
          if (logo != null) pw.SizedBox(width: 10),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            // اسمُ الصيدلية هو العنوان؛ واسمُ التطبيق في التذييل.
            pw.ConstrainedBox(
              constraints: const pw.BoxConstraints(maxWidth: 260),
              child: pw.Text(
                  bidiSafe(pharmacyName.isEmpty ? 'صيدليتي' : pharmacyName),
                  style: pw.TextStyle(
                      font: bold, fontSize: 18, color: PdfColors.white)),
            ),
          ]),
        ]),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Text(docTitle,
              style: pw.TextStyle(
                  font: bold, fontSize: 18, color: PdfColors.white)),
          pw.Text(docSub,
              style: pw.TextStyle(
                  font: regular, fontSize: 11, color: PdfColors.white)),
        ]),
      ],
    ),
  );
}

pw.Widget _totalChip(String label, String value, pw.Font bold) {
  return pw.Align(
    alignment: pw.Alignment.centerLeft,
    child: pw.Container(
      width: 260,
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _brand, width: 1),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(font: bold, fontSize: 13)),
          pw.Text(value,
              style: pw.TextStyle(font: bold, fontSize: 13, color: _brandDark)),
        ],
      ),
    ),
  );
}

pw.Widget _footer(pw.Font regular) => pw.Column(children: [
      pw.Divider(color: PdfColors.grey300),
      pw.Center(
        child: pw.Text('صيدليتي — نظام إدارة الصيدليات',
            style:
                pw.TextStyle(font: regular, fontSize: 9, color: PdfColors.grey500)),
      ),
    ]);

/// فاتورة المبيعات من صفّ التقرير — المستند نفسه الذي يخرج من صفحة الفواتير.
SaleInvoiceDoc salesGridInvoiceDoc(SalesGridInvoice inv) => SaleInvoiceDoc(
      invoiceNumber: inv.invoiceNumber,
      date: inv.saleDate,
      customerName: inv.customerName,
      paymentLabel: _payLabels[inv.paymentMethod] ?? '—',
      currencyCode: inv.currencyCode,
      discount: inv.discountAmount,
      total: inv.totalAmount,
      lines: mergeFreeLines([
        for (final it in inv.items)
          (
            name: it.brandName,
            unit: it.unitName,
            quantity: it.quantity,
            price: it.unitPrice,
            discount: it.discount,
            total: it.subTotal,
          ),
      ]),
    );

Future<void> shareSalesInvoicePdf(SalesGridInvoice inv,
        {required String pharmacyName}) =>
    shareSaleInvoiceDoc(salesGridInvoiceDoc(inv), pharmacyName: pharmacyName);

/// فاتورة مشتريات كـ PDF بهوية صيدليتي.
Future<Uint8List> buildPurchaseInvoicePdf(PurchasesGridInvoice inv,
    {required String pharmacyName}) async {
  // خطوطٌ من أصول التطبيق: الملفُّ يُبنى بلا إنترنت.
  final regular =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Pdf-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Pdf-Bold.ttf'));
  final logo = await _logo();
  final nf = NumberFormat('#,##0.##');
  final df = DateFormat('yyyy-MM-dd  HH:mm');
  final code = inv.currencyCode;

  final doc = pw.Document();
  doc.addPage(pw.Page(
    textDirection: pw.TextDirection.rtl,
    pageFormat: PdfPageFormat.a4,
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
    build: (context) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _header(logo, bold, regular, pharmacyName, 'فاتورة مشتريات',
            '#${inv.invoiceNumber}'),
        pw.SizedBox(height: 14),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('التاريخ: ${df.format(inv.purchaseDate)}'),
            pw.Text('الدفع: ${_payLabels[inv.paymentMethod] ?? '—'}'),
          ],
        ),
        if (inv.supplierName.isNotEmpty) ...[
          pw.SizedBox(height: 4),
          pw.Text(bidiSafe('المورّد: ${inv.supplierName}')),
        ],
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: ['الصنف', 'الوحدة', 'الكمية', 'بونص', 'السعر', 'الإجمالي'],
          headerStyle: pw.TextStyle(font: bold, color: PdfColors.white),
          headerDecoration: const pw.BoxDecoration(color: _brand),
          cellAlignment: pw.Alignment.center,
          cellAlignments: const {0: pw.Alignment.centerRight},
          columnWidths: const {
            0: pw.FlexColumnWidth(3),
            1: pw.FlexColumnWidth(1.5),
            2: pw.FlexColumnWidth(1.1),
            3: pw.FlexColumnWidth(1.1),
            4: pw.FlexColumnWidth(1.5),
            5: pw.FlexColumnWidth(1.7),
          },
          data: [
            for (final it in inv.items)
              [
                bidiSafe(it.brandName),
                bidiSafe(it.unitName),
                nf.format(it.quantity),
                it.bonusQuantity > 0 ? nf.format(it.bonusQuantity) : '—',
                nf.format(it.unitPrice),
                nf.format(it.subTotal),
              ],
          ],
        ),
        pw.SizedBox(height: 12),
        if (inv.discountAmount > 0) ...[
          _totalChip('الخصم', nf.format(inv.discountAmount), bold),
          pw.SizedBox(height: 6),
        ],
        _totalChip('الإجمالي', '${nf.format(inv.totalAmount)} $code'.trim(), bold),
        pw.Spacer(),
        _footer(regular),
      ],
    ),
  ));
  return doc.save();
}

/// فاتورة شراءٍ محفوظة ([Purchase]) بالشكل الذي يرسمه [buildPurchaseInvoicePdf]
/// — لزرّ PDF في تفاصيل الفاتورة، فيخرج المستند نفسه الذي يخرج من التقرير.
PurchasesGridInvoice purchaseToGridInvoice(Purchase p) => PurchasesGridInvoice(
      purchaseId: p.id,
      invoiceNumber: p.invoiceNumber,
      purchaseDate: p.purchaseDate,
      supplierName: p.isOpeningBalance ? 'أول المدة' : p.supplierName,
      discountAmount: p.discountAmount,
      totalAmount: p.totalAmount,
      itemsCount: p.items.length,
      bonusQuantity: p.items.fold(0, (s, l) => s + l.bonusQuantity),
      items: [
        for (final l in p.items)
          PurchasesGridItem(
            brandName: l.medicineName,
            unitName: l.unitName,
            quantity: l.quantity,
            bonusQuantity: l.bonusQuantity,
            unitPrice: l.unitPrice,
            discount: l.discount,
            subTotal: l.subTotal,
            expiryDate: l.expiryDate,
          ),
      ],
    );

Future<void> sharePurchaseInvoicePdf(PurchasesGridInvoice inv,
    {required String pharmacyName}) async {
  final bytes = await buildPurchaseInvoicePdf(inv, pharmacyName: pharmacyName);
  await Printing.sharePdf(
      bytes: bytes, filename: 'purchase-${inv.invoiceNumber}.pdf');
}
