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
Future<String?> exportShortagesExcel(List<Shortage> items,
    {required String pharmacyName}) async {
  if (items.isEmpty) return null;
  return saveAndOpenXlsx(
    baseName: 'shortages',
    sheetName: 'النواقص',
    heading: [pharmacyName, 'النواقص — ${AppDate.ymd(DateTime.now())}'],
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

final RegExp _arabicRe = RegExp(r'[\u0600-\u06FF]');
final RegExp _westDigitRe = RegExp(r'[0-9]');

/// يلتفّ على علّة bidi في مكتبة pdf (RangeError في logicalToVisual على
/// النصوص المختلطة عربية/أرقاماً لاتينية — قائمة حتى 3.14): حين يجتمع
/// حرفٌ عربي ورقمٌ لاتيني في نصٍّ واحد تُوحَّد أرقامُه هنديةً (٠-٩)
/// فيصير سطراً أحاديَّ الاتجاه لا يدخل المسارَ المعطوب أصلاً.
String bidiSafe(String text) {
  // الحركاتُ (التشكيل) تُفجّر bidi المكتبةَ أيضاً (ثبت بالاختبار على
  // «أُصدرت») — تُجرَّد قبل الرسم: زينةٌ في مطبوعة موردٍ لا معنى.
  text = text.replaceAll(RegExp(r'[ً-ٰٟ]'), '');
  if (!_arabicRe.hasMatch(text) || !_westDigitRe.hasMatch(text)) return text;
  const west = '0123456789';
  const east = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final r in text.runes) {
    final i = west.indexOf(String.fromCharCode(r));
    b.write(i >= 0 ? east[i] : String.fromCharCode(r));
  }
  return b.toString();
}

const PdfColor _brand = PdfColor.fromInt(0xFF096844); // زيتيُّ التطبيق

/// قائمةُ نواقصَ تُرسَل للمورّد: ترويسةُ العلامة، جدولٌ واضح، وتذييلٌ
/// بالتاريخ والعدد — نفسُ أسلوب بقية مطبوعات التطبيق (Cairo، RTL).
Future<String> shareShortagesPdf(
  List<Shortage> items, {
  required String pharmacyName,
}) async {
  final bytes = await buildShortagesPdfBytes(items, pharmacyName: pharmacyName);
  // على ويندوز لا «مشاركة ملف» حقيقية: يُحفظ في التنزيلات ويُفتح بعارض
  // النظام — نفسُ نمط تصدير Excel حرفاً بحرف.
  final dir =
      await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final stamp =
      '${now.year}-${two(now.month)}-${two(now.day)}_'
      '${two(now.hour)}${two(now.minute)}';
  final file = File('${dir.path}${Platform.pathSeparator}shortages-$stamp.pdf');
  await file.writeAsBytes(bytes, flush: true);
  await launchUrl(Uri.file(file.path));
  return file.path;
}

/// بناءُ بايتات الملف وحده — معزولاً عن القرص والإطلاق ليُختبر وحدةً.
Future<Uint8List> buildShortagesPdfBytes(
  List<Shortage> items, {
  required String pharmacyName,
}) async {
  // الخطُّ من أصول التطبيق لا من الشبكة — و**الثابتُ لا المتغيّر**:
  // مكتبة pdf تنكسر على جداول الخط المتغيّر (RangeError 0..22: 23) حين
  // يكبر الجدول، وCairo-Pdf-Regular نسخةٌ ثابتة مضمَّنة لهذا الغرض.
  final fontData = await rootBundle.load('assets/fonts/Cairo-Pdf-Regular.ttf');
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
      // كلُّ نصٍّ أحاديُّ الاتجاه: خلطُ عربيةٍ وأرقامٍ لاتينية في Text
      // واحد يفجّر خوارزمية bidi في مكتبة pdf (RangeError في
      // logicalToVisual) — فالأرقامُ في عناصرها الخاصة باتجاهٍ صريح.
      footer: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Row(
              children: [
                pw.Text('صفحة ', style: const pw.TextStyle(fontSize: 9)),
                pw.Directionality(
                  textDirection: pw.TextDirection.ltr,
                  child: pw.Text(
                    '${context.pageNumber} / ${context.pagesCount}',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ),
              ],
            ),
            pw.Row(
              children: [
                pw.Text('بتاريخ ', style: const pw.TextStyle(fontSize: 9)),
                pw.Directionality(
                  textDirection: pw.TextDirection.ltr,
                  child: pw.Text(
                    AppDate.ymdHm(now),
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ),
              ],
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
                      bidiSafe(pharmacyName),
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              pw.Row(
                children: [
                  pw.Directionality(
                    textDirection: pw.TextDirection.ltr,
                    child: pw.Text(
                      '${items.length}',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  pw.Text(
                    ' صنف',
                    style: const pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 11,
                    ),
                  ),
                ],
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
                bidiSafe(items[i].medicineName),
                Formatters.qty(items[i].quantity),
                bidiSafe(items[i].note),
                AppDate.ymd(items[i].createdOn),
              ],
          ],
        ),
      ],
    ),
  );

  return doc.save();
}
