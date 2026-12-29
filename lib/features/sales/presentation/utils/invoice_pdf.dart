import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/sales/domain/entities/sale.dart';
import 'package:saydaliati/features/shortages/shortages_export.dart' show bidiSafe;
import 'package:saydaliati/shared/utils/pdf_rtl_table.dart';
import 'package:url_launcher/url_launcher.dart';

const PdfColor _brand = PdfColor.fromInt(0xFF0FA06A);
const PdfColor _brandDark = PdfColor.fromInt(0xFF0B7A50);
const PdfColor _brandSoft = PdfColor.fromInt(0xFFE8F5EE);
const PdfColor _stripe = PdfColor.fromInt(0xFFF7F9F8);
const PdfColor _hairline = PdfColor.fromInt(0xFFDDE5E1);
const PdfColor _muted = PdfColor.fromInt(0xFF6B7772);

/// سطرُ بيعٍ خامّ كما خُزّن في الفاتورة.
typedef SaleInvoiceSource = ({
  String name,
  String unit,
  double quantity,
  double price,
  double discount,
  double total,
});

/// سطرٌ كما يُطبع: المدفوعُ في [quantity] والمجّانيّ في [bonus].
class SaleInvoiceLine {
  const SaleInvoiceLine({
    required this.name,
    required this.quantity,
    required this.bonus,
    required this.price,
    required this.discount,
    required this.total,
  });

  final String name;
  final double quantity;
  final double bonus;
  final double price;
  final double discount;
  final double total;
}

/// محتوى فاتورة المبيعات المطبوعة — تبنيه صفحةُ الفاتورة والتقريرُ معاً،
/// فيخرج منهما مستندٌ واحد.
class SaleInvoiceDoc {
  const SaleInvoiceDoc({
    required this.invoiceNumber,
    required this.date,
    required this.customerName,
    required this.paymentLabel,
    required this.currencyCode,
    required this.discount,
    required this.total,
    required this.lines,
  });

  final int invoiceNumber;
  final DateTime date;
  final String customerName;
  final String paymentLabel;
  final String currencyCode;

  /// حسمُ الفاتورة كلّها، فوق حسوم الأسطر.
  final double discount;
  final double total;
  final List<SaleInvoiceLine> lines;
}

/// يُخرج البونص من أسطر البيع.
///
/// الخادم لا يخزّن بونصاً للبيع (هو في الشراء وحده)، فالمجّانيّ يُسجَّل سطراً
/// صافيه صفر: سعرُه صفر، أو حسمُه يساوي قيمتَه. كميةُ هذا السطر بونص، وتُضمّ
/// إلى السطر المدفوع من الدواء والوحدة نفسيهما إن وُجد.
List<SaleInvoiceLine> mergeFreeLines(List<SaleInvoiceSource> source) {
  bool isFree(SaleInvoiceSource l) => l.quantity > 0 && l.total.abs() < 0.005;
  (String, String) keyOf(SaleInvoiceSource l) => (l.name, l.unit);

  final paidKeys = {
    for (final l in source)
      if (!isFree(l)) keyOf(l),
  };
  final bonus = <(String, String), double>{};
  for (final l in source.where(isFree)) {
    bonus.update(keyOf(l), (q) => q + l.quantity, ifAbsent: () => l.quantity);
  }

  final out = <SaleInvoiceLine>[];
  for (final l in source) {
    final free = isFree(l);
    if (free && paidKeys.contains(keyOf(l))) continue;
    out.add(SaleInvoiceLine(
      name: l.name,
      quantity: free ? 0 : l.quantity,
      // `remove`: يُكتب مرّةً واحدة وإن تكرّر الدواء في أكثر من سطر.
      bonus: bonus.remove(keyOf(l)) ?? 0,
      price: l.price,
      discount: free ? 0 : l.discount,
      total: l.total,
    ));
  }
  // سطرٌ مجّانيّ ثانٍ لدواءٍ جُمع بونصُه في الأول: لا شيء فيه يُطبع.
  return out.where((l) => l.quantity != 0 || l.bonus > 0).toList();
}

/// فاتورةٌ محفوظة بعملتها الأصلية: المبالغ مخزَّنة بعملة الأساس فتُضرب بـ[rate].
SaleInvoiceDoc saleInvoiceDoc(
  Sale sale, {
  required String currencyCode,
  double rate = 1,
}) =>
    SaleInvoiceDoc(
      invoiceNumber: sale.invoiceNumber,
      date: sale.saleDate,
      customerName: sale.customerName,
      paymentLabel: sale.paymentMethod.label,
      currencyCode: currencyCode,
      discount: sale.discountAmount * rate,
      total: sale.totalAmount * rate,
      lines: mergeFreeLines([
        for (final l in sale.items)
          (
            name: l.medicineName,
            unit: l.unitName,
            quantity: l.quantity,
            price: l.individual * rate,
            discount: l.discount * rate,
            total: l.subTotal * rate,
          ),
      ]),
    );

/// فاتورة المبيعات كـ PDF (A4، من اليمين إلى اليسار) بهوية صيدليتي.
Future<Uint8List> buildSaleInvoicePdf(
  SaleInvoiceDoc inv, {
  required String pharmacyName,
}) async {
  // خطوطٌ ثابتة من أصول التطبيق: الفاتورة تُطبع بلا إنترنت.
  final regular =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Pdf-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Pdf-Bold.ttf'));
  pw.MemoryImage? logo;
  try {
    final bytes = await rootBundle.load('assets/icon/app_icon.png');
    logo = pw.MemoryImage(bytes.buffer.asUint8List());
  } catch (_) {
    logo = null;
  }

  final nf = NumberFormat('#,##0.##', 'en');
  String orDash(double v) => v > 0 ? nf.format(v) : '—';
  // حسمُ السطر عمودٌ لا يظهر إلا حين يوجد، وإلا بدا السعر × الكمية مخالفاً
  // للإجمالي بلا تفسير.
  final hasLineDiscount = inv.lines.any((l) => l.discount > 0);

  final headers = [
    '#',
    'الصنف',
    'الكمية',
    'البونص',
    'السعر',
    if (hasLineDiscount) 'الحسم',
    'الإجمالي',
  ];
  final widths = <int, pw.TableColumnWidth>{
    for (final (i, w) in [
      0.5,
      3.8,
      1.0,
      1.0,
      1.5,
      if (hasLineDiscount) 1.2,
      1.7,
    ].indexed)
      i: pw.FlexColumnWidth(w),
  };

  final doc = pw.Document(title: 'فاتورة مبيعات ${inv.invoiceNumber}');
  doc.addPage(
    pw.MultiPage(
      textDirection: pw.TextDirection.rtl,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      footer: (ctx) => _footer(ctx),
      build: (_) => [
        _header(logo, bold, pharmacyName, inv.invoiceNumber),
        pw.SizedBox(height: 12),
        _infoBar(bold, [
          (
            'العميل',
            inv.customerName.trim().isEmpty ? 'زبون عام' : inv.customerName,
          ),
          ('التاريخ', AppDate.ymdHm(inv.date)),
          ('طريقة الدفع', inv.paymentLabel),
        ]),
        pw.SizedBox(height: 14),
        pw.Table(
          border: const pw.TableBorder(
            bottom: pw.BorderSide(color: _hairline, width: 0.7),
            horizontalInside: pw.BorderSide(color: _hairline, width: 0.7),
          ),
          columnWidths: rtlWidths(widths),
          defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
          children: [
            pw.TableRow(
              repeat: true, // الترويسة تتكرّر على كل صفحة.
              decoration: const pw.BoxDecoration(color: _brand),
              children: rtlRow([
                for (final (i, h) in headers.indexed)
                  _cell(h, font: bold, color: PdfColors.white, start: i == 1),
              ]),
            ),
            for (final (i, l) in inv.lines.indexed)
              pw.TableRow(
                decoration:
                    i.isOdd ? const pw.BoxDecoration(color: _stripe) : null,
                children: rtlRow([
                  _cell('${i + 1}', color: _muted),
                  _cell(l.name, start: true),
                  _cell(orDash(l.quantity)),
                  _cell(orDash(l.bonus),
                      font: l.bonus > 0 ? bold : null,
                      color: l.bonus > 0 ? _brandDark : _muted),
                  _cell(nf.format(l.price)),
                  if (hasLineDiscount) _cell(orDash(l.discount)),
                  _cell(nf.format(l.total), font: bold),
                ]),
              ),
          ],
        ),
        pw.SizedBox(height: 14),
        _totals(inv, bold, nf),
      ],
    ),
  );
  return doc.save();
}

pw.Widget _header(
  pw.MemoryImage? logo,
  pw.Font bold,
  String pharmacyName,
  int invoiceNumber,
) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: const pw.BoxDecoration(
      color: _brand,
      borderRadius: pw.BorderRadius.all(pw.Radius.circular(10)),
    ),
    child: pw.Row(
      children: [
        if (logo != null) ...[
          pw.Container(
            width: 44,
            height: 44,
            padding: const pw.EdgeInsets.all(3),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Image(logo),
          ),
          pw.SizedBox(width: 12),
        ],
        pw.Expanded(
          child: pw.Text(
            bidiSafe(pharmacyName.trim().isEmpty ? 'صيدليتي' : pharmacyName),
            style: pw.TextStyle(
                font: bold, fontSize: 19, color: PdfColors.white),
          ),
        ),
        pw.SizedBox(width: 12),
        pw.Column(
          children: [
            pw.Text('فاتورة مبيعات',
                style: pw.TextStyle(
                    font: bold, fontSize: 15, color: PdfColors.white)),
            pw.Text('#$invoiceNumber',
                textDirection: pw.TextDirection.ltr,
                style:
                    const pw.TextStyle(fontSize: 12, color: PdfColors.white)),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _infoBar(pw.Font bold, List<(String, String)> fields) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    decoration: const pw.BoxDecoration(
      color: _brandSoft,
      borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final (i, f) in fields.indexed)
          pw.Expanded(
            // العميل أوسعُها: اسمُه أطول ما في الشريط.
            flex: i == 0 ? 5 : 3,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(f.$1,
                    style: const pw.TextStyle(fontSize: 9, color: _muted)),
                pw.Text(bidiSafe(f.$2),
                    style: pw.TextStyle(font: bold, fontSize: 11.5)),
              ],
            ),
          ),
      ],
    ),
  );
}

pw.Widget _totals(SaleInvoiceDoc inv, pw.Font bold, NumberFormat nf) {
  pw.Widget row(String label, double value, {bool strong = false}) {
    final color = strong ? PdfColors.white : PdfColors.black;
    final font = strong ? bold : null;
    final size = strong ? 13.0 : 10.5;
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: strong
          ? const pw.BoxDecoration(
              color: _brand,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
            )
          : null,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label,
              style: pw.TextStyle(font: font, fontSize: size, color: color)),
          pw.Text('${nf.format(value)} ${inv.currencyCode}'.trim(),
              textDirection: pw.TextDirection.ltr,
              style: pw.TextStyle(font: font, fontSize: size, color: color)),
        ],
      ),
    );
  }

  return pw.Align(
    alignment: pw.Alignment.centerLeft,
    child: pw.SizedBox(
      width: 230,
      child: pw.Column(
        children: [
          if (inv.discount > 0) ...[
            row('المجموع', inv.lines.fold(0, (s, l) => s + l.total)),
            row('حسم الفاتورة', inv.discount),
          ],
          row('الإجمالي', inv.total, strong: true),
        ],
      ),
    ),
  );
}

pw.Widget _footer(pw.Context ctx) {
  const style = pw.TextStyle(fontSize: 9, color: _muted);
  return pw.Container(
    margin: const pw.EdgeInsets.only(top: 10),
    padding: const pw.EdgeInsets.only(top: 6),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: _hairline, width: 0.7)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text('صيدليتي — نظام إدارة الصيدليات', style: style),
        if (ctx.pagesCount > 1)
          pw.Text(bidiSafe('صفحة ${ctx.pageNumber} من ${ctx.pagesCount}'),
              style: style),
      ],
    ),
  );
}

pw.Widget _cell(
  String text, {
  pw.Font? font,
  PdfColor color = PdfColors.black,
  bool start = false,
}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    child: pw.Text(
      bidiSafe(text),
      style: pw.TextStyle(font: font, fontSize: 10.5, color: color),
      textAlign: start ? pw.TextAlign.right : pw.TextAlign.center,
    ),
  );
}

/// يحفظ الفاتورة في التنزيلات ويفتحها بعارض النظام (ومنه تُطبع أو تُرسَل) —
/// كما في كشف الحساب: `Printing.sharePdf` يفشل على ويندوز بصمت.
Future<void> shareSaleInvoiceDoc(
  SaleInvoiceDoc inv, {
  required String pharmacyName,
}) async {
  final bytes = await buildSaleInvoicePdf(inv, pharmacyName: pharmacyName);
  final dir =
      await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  // الختمُ بالثواني: نسخةٌ سابقة مفتوحةٌ في العارض تقفل ملفَّها فلا يُكتب فوقه.
  final stamp = DateFormat('yyyyMMdd-HHmmss', 'en').format(DateTime.now());
  final file = File('${dir.path}${Platform.pathSeparator}'
      'invoice-${inv.invoiceNumber}-$stamp.pdf');
  await file.writeAsBytes(bytes, flush: true);
  await launchUrl(Uri.file(file.path));
}
