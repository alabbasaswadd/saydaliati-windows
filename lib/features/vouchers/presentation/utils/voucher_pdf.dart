import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:saydaliati/features/vouchers/domain/entities/voucher.dart';
import 'package:saydaliati/features/shortages/shortages_export.dart' show bidiSafe;

/// الهوية البصرية لصيدليتي على مستندات الـPDF: الأخضر الزمرّدي الأساسي.
const PdfColor _brand = PdfColor.fromInt(0xFF096844);
const PdfColor _brandDark = PdfColor.fromInt(0xFF064D32);

/// يبني سند قيد كـ PDF (A4، عربي RTL) بترويسة تحمل شعار صيدليتي واسم الصيدلية،
/// وجدول القيد (الحساب / مدين / دائن) والإجمالي. خطّ Cairo من
/// أصول التطبيق فيُبنى بلا إنترنت.
Future<Uint8List> buildVoucherPdf(Voucher v, {required String pharmacyName}) async {
  // خطوطٌ من أصول التطبيق: الملفُّ يُبنى بلا إنترنت.
  final regular =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Pdf-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Pdf-Bold.ttf'));

  // الشعار من أصول التطبيق (أيقونة صيدليتي) — يُتجاوَز بهدوء إن تعذّر.
  pw.MemoryImage? logo;
  try {
    final bytes = await rootBundle.load('assets/icon/app_icon.png');
    logo = pw.MemoryImage(bytes.buffer.asUint8List());
  } catch (_) {
    logo = null;
  }

  final nf = NumberFormat('#,##0.##');
  final df = DateFormat('yyyy-MM-dd  HH:mm');
  final code = v.currencyCode ?? '';
  String money(double n) => n == 0 ? '—' : '${nf.format(n)} $code'.trim();

  final doc = pw.Document();
  doc.addPage(
    pw.Page(
      textDirection: pw.TextDirection.rtl,
      pageFormat: PdfPageFormat.a4,
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _header(logo, bold, regular, pharmacyName),
          pw.SizedBox(height: 18),
          // شريط المعلومات: نوع السند + التاريخ + الرقم المرجعي إن وُجد.
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('التاريخ: ${df.format(v.date)}'),
              pw.Text(v.originNumber != null ? 'مرجع #${v.originNumber}' : '',
                  style: pw.TextStyle(font: regular, color: PdfColors.grey600)),
            ],
          ),
          pw.SizedBox(height: 8),
          if (v.description.isNotEmpty) ...[
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(bidiSafe('البيان: ${v.description}')),
            ),
            pw.SizedBox(height: 14),
          ],
          // جدول القيد.
          pw.TableHelper.fromTextArray(
            headers: ['الحساب', 'مدين', 'دائن'],
            data: [
              for (final l in v.lines)
                [bidiSafe(l.accountName), money(l.debit), money(l.credit)],
            ],
            headerStyle: pw.TextStyle(font: bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: _brand),
            cellAlignment: pw.Alignment.center,
            cellAlignments: const {0: pw.Alignment.centerRight},
            headerAlignment: pw.Alignment.center,
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(1.6),
              2: pw.FlexColumnWidth(1.6),
            },
          ),
          pw.SizedBox(height: 12),
          // الإجمالي.
          pw.Align(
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
                  pw.Text('الإجمالي',
                      style: pw.TextStyle(font: bold, fontSize: 13)),
                  pw.Text('${nf.format(v.totalDebit)} $code'.trim(),
                      style: pw.TextStyle(
                          font: bold, fontSize: 13, color: _brandDark)),
                ],
              ),
            ),
          ),
          pw.Spacer(),
          // تواقيع + تذييل الهوية.
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _signature('المحاسب'),
              _signature('المستلِم'),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Divider(color: PdfColors.grey300),
          pw.Center(
            child: pw.Text('صيدليتي — نظام إدارة الصيدليات',
                style: pw.TextStyle(
                    font: regular, fontSize: 9, color: PdfColors.grey500)),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

pw.Widget _header(
    pw.MemoryImage? logo, pw.Font bold, pw.Font regular, String pharmacyName) {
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
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (logo != null)
              pw.Container(
                width: 42,
                height: 42,
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                padding: const pw.EdgeInsets.all(3),
                child: pw.Image(logo),
              ),
            if (logo != null) pw.SizedBox(width: 10),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // اسمُ الصيدلية هو العنوان؛ واسمُ التطبيق في التذييل.
                pw.ConstrainedBox(
                  constraints: const pw.BoxConstraints(maxWidth: 260),
                  child: pw.Text(
                      bidiSafe(pharmacyName.isEmpty ? 'صيدليتي' : pharmacyName),
                      style: pw.TextStyle(
                          font: bold, fontSize: 18, color: PdfColors.white)),
                ),
              ],
            ),
          ],
        ),
        pw.Text('سند قيد',
            style: pw.TextStyle(font: bold, fontSize: 18, color: PdfColors.white)),
      ],
    ),
  );
}

pw.Widget _signature(String label) {
  return pw.Column(
    children: [
      pw.SizedBox(width: 160, child: pw.Divider(color: PdfColors.grey400)),
      pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
    ],
  );
}

/// يبني السند ويفتح ورقة المشاركة (حفظ/إرسال/طباعة) كـ PDF.
Future<void> shareVoucherPdf(Voucher v, {required String pharmacyName}) async {
  final bytes = await buildVoucherPdf(v, pharmacyName: pharmacyName);
  final name = v.originNumber != null ? 'voucher-${v.originNumber}' : 'voucher';
  await Printing.sharePdf(bytes: bytes, filename: '$name.pdf');
}
