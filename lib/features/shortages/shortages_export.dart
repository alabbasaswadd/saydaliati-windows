import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/shortages/shortages.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/utils/xlsx_export.dart';
import 'package:url_launcher/url_launcher.dart';

/// تصدير النواقص إلى Excel — الأعمدةُ نفسُها التي يقرؤها المورّد.
Future<String?> exportShortagesExcel(List<Shortage> items) async {
  if (items.isEmpty) return null;
  return saveAndOpenXlsx(
    baseName: 'shortages',
    sheetName: 'النواقص',
    headers: const [
      'الصنف',
      'الكمية المطلوبة',
      'ملاحظة',
      'تاريخ التدوين',
      'دوّنه',
    ],
    rows: [
      for (final s in items)
        [
          s.medicineName,
          s.quantity,
          s.note,
          AppDate.ymdHm(s.createdOn),
          s.createdBy,
        ],
    ],
  );
}

const PdfColor _brand = PdfColor.fromInt(0xFF0E7C66); // صيدليتي teal-green

/// قائمةُ نواقصَ تُرسَل للمورّد: ترويسةُ العلامة، جدولٌ واضح، وتذييلٌ
/// بالتاريخ والعدد — نفسُ أسلوب بقية مطبوعات التطبيق (Cairo، RTL).
Future<String> shareShortagesPdf(
  List<Shortage> items, {
  required String pharmacyName,
}) async {
  // الخطُّ من أصول التطبيق لا من الشبكة: PdfGoogleFonts يحمّل كلَّ مرة
  // من الإنترنت ويفشل بصمتٍ حين تتعثّر — وCairo مضمَّنٌ أصلاً في pubspec.
  final fontData = await rootBundle.load('assets/fonts/Cairo-Variable.ttf');
  final regular = pw.Font.ttf(fontData);
  final bold = regular;

  pw.MemoryImage? logo;
  try {
    final bytes = await rootBundle.load('assets/icon/app_icon.png');
    logo = pw.MemoryImage(bytes.buffer.asUint8List());
  } catch (_) {
    /* logo optional */
  }

  final now = DateTime.now();
  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      textDirection: pw.TextDirection.rtl,
      pageFormat: PdfPageFormat.a4,
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      footer: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'صفحة ${context.pageNumber} من ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.Text(
              'أُصدرت ${AppDate.ymdHm(now)}',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
      ),
      build: (context) => [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const pw.BoxDecoration(
            color: _brand,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(10)),
          ),
          child: pw.Row(
            children: [
              if (logo != null)
                pw.Container(
                  width: 40,
                  height: 40,
                  padding: const pw.EdgeInsets.all(4),
                  decoration: const pw.BoxDecoration(
                    color: PdfColors.white,
                    shape: pw.BoxShape.circle,
                  ),
                  child: pw.Image(logo),
                ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'قائمة النواقص',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 16,
                      ),
                    ),
                    pw.Text(
                      pharmacyName,
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              pw.Text(
                '${items.length} صنفاً',
                style: const pw.TextStyle(color: PdfColors.white, fontSize: 11),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: const ['#', 'الصنف', 'الكمية', 'ملاحظة', 'التاريخ'],
          headerStyle: const pw.TextStyle(color: PdfColors.white),
          headerDecoration: const pw.BoxDecoration(color: _brand),
          cellAlignment: pw.Alignment.centerRight,
          cellAlignments: const {
            0: pw.Alignment.center,
            2: pw.Alignment.center,
          },
          cellStyle: const pw.TextStyle(fontSize: 10),
          columnWidths: const {
            0: pw.FixedColumnWidth(24),
            1: pw.FlexColumnWidth(3),
            2: pw.FixedColumnWidth(55),
            3: pw.FlexColumnWidth(2),
            4: pw.FixedColumnWidth(80),
          },
          oddRowDecoration: const pw.BoxDecoration(
            color: PdfColor.fromInt(0xFFF2F7F5),
          ),
          data: [
            for (var i = 0; i < items.length; i++)
              [
                '${i + 1}',
                items[i].medicineName,
                Formatters.qty(items[i].quantity),
                items[i].note,
                AppDate.ymd(items[i].createdOn),
              ],
          ],
        ),
      ],
    ),
  );

  // على ويندوز لا «مشاركة ملف» حقيقية (sharePdf يفشل بلا رسالة): يُحفظ
  // في التنزيلات ويُفتح بعارض النظام — نفسُ نمط تصدير Excel حرفاً بحرف.
  final Uint8List bytes = await doc.save();
  final dir =
      await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  final now2 = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final stamp = '${now2.year}-${two(now2.month)}-${two(now2.day)}_'
      '${two(now2.hour)}${two(now2.minute)}';
  final file = File('${dir.path}${Platform.pathSeparator}shortages-$stamp.pdf');
  await file.writeAsBytes(bytes, flush: true);
  await launchUrl(Uri.file(file.path));
  return file.path;
}
