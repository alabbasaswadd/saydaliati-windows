import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:saydaliati/features/catalog/domain/catalog_price_change.dart';
import 'package:saydaliati/features/shortages/shortages_export.dart' show bidiSafe;
import 'package:saydaliati/shared/utils/pdf_rtl_table.dart';

/// موقعنا — رمز QR في تذييل الملف (كما في [medicine_pdf]).
const String _siteUrl = 'https://codetechsyria.com/saydaliati';
const PdfColor _brand = PdfColor.fromInt(0xFF096844);

/// ملف PDF بتغيّرات أسعار الكاتلوغ في فترةٍ ما: الدواء، الشركة، السعر قبل
/// وبعد، ونسبة التغيّر — ما تعرضه شاشة «تغيّرات الأسعار»، وثيقةً تُحفظ أو
/// تُرسَل. منقولة من تطبيق الموبايل ومكيَّفة لسجلّ التغيّرات المؤرَّخ.
Future<Uint8List> buildCatalogPriceChangesPdf(
  List<CatalogPriceChange> changes, {
  required String pharmacyName,
  required String periodLabel,
}) async {
  // خطوطٌ من أصول التطبيق: الملفُّ يُبنى بلا إنترنت.
  final regular =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Pdf-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Pdf-Bold.ttf'));
  final nf = NumberFormat('#,##0.##');
  String money(num? v, String symbol) =>
      v == null ? '—' : '${nf.format(v)} $symbol';
  String percent(double? p) =>
      p == null ? 'جديد' : '${p > 0 ? '+' : ''}${p.toStringAsFixed(1)}%';

  pw.MemoryImage? logo;
  try {
    final bytes = await rootBundle.load('assets/icon/app_icon.png');
    logo = pw.MemoryImage(bytes.buffer.asUint8List());
  } catch (_) {/* الشعار اختياري */}

  final moved = changes.where((c) => !c.isAdded).length;
  final added = changes.length - moved;

  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      textDirection: pw.TextDirection.rtl,
      pageFormat: PdfPageFormat.a4,
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      build: (context) => [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: const pw.BoxDecoration(
            color: _brand,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(12)),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logo != null)
                pw.Container(
                  width: 50,
                  height: 50,
                  padding: const pw.EdgeInsets.all(5),
                  decoration: const pw.BoxDecoration(
                    color: PdfColors.white,
                    shape: pw.BoxShape.circle,
                  ),
                  child: pw.Image(logo),
                ),
              if (logo != null) pw.SizedBox(width: 12),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.ConstrainedBox(
                    constraints: const pw.BoxConstraints(maxWidth: 300),
                    child: pw.Text(
                        bidiSafe(
                            pharmacyName.isEmpty ? 'صيدليتي' : pharmacyName),
                        style: pw.TextStyle(
                            font: bold, fontSize: 18, color: PdfColors.white)),
                  ),
                  pw.Text('تغيّرات أسعار الكاتلوغ العام',
                      style: pw.TextStyle(
                          font: regular,
                          fontSize: 11,
                          color: const PdfColor.fromInt(0xFFD9F0EA))),
                ],
              ),
              pw.Spacer(),
              pw.Text(DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
                  style: pw.TextStyle(
                      font: regular, fontSize: 10, color: PdfColors.white)),
            ],
          ),
        ),
        pw.SizedBox(height: 16),
        pw.Text(
          bidiSafe('$periodLabel · $moved تغيّر سعر'
              '${added > 0 ? ' · $added صنف جديد' : ''}'),
          style: pw.TextStyle(font: bold, fontSize: 14),
        ),
        pw.SizedBox(height: 10),
        pw.TableHelper.fromTextArray(
          headers: rtlRow(const [
            'الدواء',
            'الشركة',
            'السعر قبل',
            'السعر بعد',
            'التغيّر',
            'التاريخ',
          ]),
          data: [
            for (final c in changes)
              rtlRow([
                c.displayName,
                c.manufacturerName,
                money(c.oldPrice, c.currencySymbol),
                money(c.newPrice, c.currencySymbol),
                percent(c.changePercent),
                DateFormat('yyyy-MM-dd').format(c.changedOn),
              ]),
          ],
          headerStyle: pw.TextStyle(font: bold, color: PdfColors.white),
          headerDecoration: const pw.BoxDecoration(color: _brand),
          cellAlignment: pw.Alignment.centerRight,
          headerAlignment: pw.Alignment.centerRight,
          cellStyle: const pw.TextStyle(fontSize: 9),
          columnWidths: rtlWidths(const {
            0: pw.FlexColumnWidth(3),
            1: pw.FlexColumnWidth(2.2),
            2: pw.FlexColumnWidth(1.4),
            3: pw.FlexColumnWidth(1.4),
            4: pw.FlexColumnWidth(1),
            5: pw.FlexColumnWidth(1.3),
          }),
        ),
      ],
      footer: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 10),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: _siteUrl,
              width: 54,
              height: 54,
            ),
            pw.SizedBox(width: 10),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('صيدليتي — إدارة صيدلية ذكية',
                    style:
                        pw.TextStyle(font: bold, fontSize: 10, color: _brand)),
                pw.Text('امسح الرمز لزيارة موقعنا: codetechsyria.com/saydaliati',
                    style: const pw.TextStyle(
                        fontSize: 9, color: PdfColors.grey700)),
              ],
            ),
            pw.Spacer(),
            pw.Text('صفحة ${context.pageNumber}/${context.pagesCount}',
                style:
                    const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
          ],
        ),
      ),
    ),
  );
  return doc.save();
}

/// يبني الملف ويفتح نافذة الحفظ/المشاركة.
Future<void> shareCatalogPriceChangesPdf(
  List<CatalogPriceChange> changes, {
  required String pharmacyName,
  required String periodLabel,
}) async {
  final bytes = await buildCatalogPriceChangesPdf(changes,
      pharmacyName: pharmacyName, periodLabel: periodLabel);
  final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
  await Printing.sharePdf(
      bytes: bytes, filename: 'saydaliati-price-changes-$stamp.pdf');
}
