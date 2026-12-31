import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/accounts/domain/statement_words.dart';
import 'package:saydaliati/features/shortages/shortages_export.dart' show bidiSafe;
import 'package:saydaliati/shared/utils/pdf_rtl_table.dart';
import 'package:url_launcher/url_launcher.dart';

const PdfColor _brand = PdfColor.fromInt(0xFF096844);
const PdfColor _debitBg = PdfColor.fromInt(0xFFE8F5EE); // أخضر فاتح للمدين
const PdfColor _creditBg = PdfColor.fromInt(0xFFFDEAEA); // أحمر فاتح للدائن

/// كشف حساب كـ PDF (A4، عربي RTL) بهوية صيدليتي: ترويسة خضراء + شعار، جدول
/// حركات ملوَّن (المدين بخلفية خضراء فاتحة، الدائن بحمراء فاتحة)، مع الرصيد
/// الافتتاحي والختامي.
Future<Uint8List> buildAccountStatementPdf(
  AccountStatement s, {
  required String pharmacyName,
  DateTime? from,
  DateTime? to,
  StatementWords? words,
}) async {
  // خطٌّ ثابت من أصول التطبيق: يعمل بلا إنترنت، والخطّ المتغيّر يكسر مكتبة
  // pdf في الجداول الكبيرة.
  final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Cairo-Pdf-Regular.ttf'));
  final bold = regular;

  pw.MemoryImage? logo;
  try {
    final bytes = await rootBundle.load('assets/icon/app_icon.png');
    logo = pw.MemoryImage(bytes.buffer.asUint8List());
  } catch (_) {
    logo = null;
  }

  final nf = NumberFormat('#,##0.##', 'en');
  final unit = s.baseCurrencyCode ?? '';
  String m(double v) => v == 0 ? '' : nf.format(v);

  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      textDirection: pw.TextDirection.rtl,
      pageFormat: PdfPageFormat.a4,
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      header: (ctx) => ctx.pageNumber == 1
          ? pw.SizedBox()
          : pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Text(bidiSafe(s.accountName),
                  style: pw.TextStyle(font: bold, color: _brand))),
      build: (context) => [
        _header(logo, bold, regular, pharmacyName, s,
            statementPeriodText(from, to)),
        pw.SizedBox(height: 14),
        _balanceBar('الرصيد قبل الفترة', '${nf.format(s.openingBalance)} $unit',
            bold, regular),
        pw.SizedBox(height: 8),
        // جدول يدويّ بدل TableHelper: لتلوين كل صفّ حسب مدين/دائن بأمان (دون
        // الاعتماد على فهرسة cellDecoration التي تَعُدّ الترويسة فتتجاوز الحدود).
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          // `pw.Table` يرسم أعمدته من اليسار مهما كان اتجاه الصفحة، فتُعكَس
          // ليبدأ الجدول بالتاريخ من اليمين.
          columnWidths: rtlWidths(const {
            0: pw.FlexColumnWidth(1.6),
            1: pw.FlexColumnWidth(3.2),
            2: pw.FlexColumnWidth(1.4),
            3: pw.FlexColumnWidth(1.4),
            4: pw.FlexColumnWidth(1.6),
          }),
          children: [
            pw.TableRow(
              // الترويسة تتكرّر على كل صفحة.
              repeat: true,
              decoration: const pw.BoxDecoration(color: _brand),
              children: rtlRow([
                for (final h in [
                  'التاريخ',
                  'البيان',
                  words?.debitTitle ?? 'مدين',
                  words?.creditTitle ?? 'دائن',
                  'الرصيد',
                ])
                  _cell(h, bold, color: PdfColors.white, center: true),
              ]),
            ),
            for (final e in s.entries)
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: e.debit > 0
                      ? _debitBg
                      : (e.credit > 0 ? _creditBg : null),
                ),
                children: rtlRow([
                  _cell(AppDate.ymd(e.date), regular, center: true),
                  _cell(e.description, regular),
                  _cell(m(e.debit), regular, center: true),
                  _cell(m(e.credit), regular, center: true),
                  _cell(nf.format(e.runningBalance), bold, center: true),
                ]),
              ),
          ],
        ),
        pw.SizedBox(height: 10),
        _balanceBar('الرصيد الختامي', '${nf.format(s.closingBalance)} $unit',
            bold, regular,
            emphasize: true),
        if (words != null) ...[
          pw.SizedBox(height: 6),
          pw.Text(
              bidiSafe(s.closingBalance == 0
                  ? words.meaningOf(0)
                  : '${words.meaningOf(s.closingBalance)}: '
                      '${nf.format(s.closingBalance.abs())} $unit'),
              style: pw.TextStyle(font: bold, fontSize: 11, color: _brand)),
        ],
        pw.SizedBox(height: 18),
        pw.Divider(color: PdfColors.grey300),
        pw.Center(
          child: pw.Text('صيدليتي — نظام إدارة الصيدليات',
              style: pw.TextStyle(
                  font: regular, fontSize: 9, color: PdfColors.grey500)),
        ),
      ],
    ),
  );
  return doc.save();
}

pw.Widget _header(pw.MemoryImage? logo, pw.Font bold, pw.Font regular,
    String pharmacyName, AccountStatement s, String? period) {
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
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text('كشف حساب',
                style:
                    pw.TextStyle(font: bold, fontSize: 18, color: PdfColors.white)),
            pw.Text(bidiSafe('${s.accountCode}  ${s.accountName}'.trim()),
                style: pw.TextStyle(
                    font: regular, fontSize: 11, color: PdfColors.white)),
            if (period != null)
              pw.Text(bidiSafe(period),
                  style: pw.TextStyle(
                      font: regular, fontSize: 10, color: PdfColors.white)),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _balanceBar(String label, String value, pw.Font bold, pw.Font regular,
    {bool emphasize = false}) {
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: pw.BoxDecoration(
      color: emphasize ? _brand : PdfColors.grey100,
      borderRadius: pw.BorderRadius.circular(6),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label,
            style: pw.TextStyle(
                font: bold,
                color: emphasize ? PdfColors.white : PdfColors.black)),
        pw.Text(value,
            textDirection: pw.TextDirection.ltr,
            style: pw.TextStyle(
                font: bold,
                color: emphasize ? PdfColors.white : PdfColors.black)),
      ],
    ),
  );
}

pw.Widget _cell(String text, pw.Font font,
    {PdfColor color = PdfColors.black, bool center = false}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
    child: pw.Text(
      bidiSafe(text),
      style: pw.TextStyle(font: font, fontSize: 9, color: color),
      textAlign: center ? pw.TextAlign.center : pw.TextAlign.right,
    ),
  );
}

/// «من … إلى …»؛ [to] حدٌّ حصريّ فيُعرَض اليوم الذي قبله.
String? statementPeriodText(DateTime? from, DateTime? to) {
  if (from == null || to == null) return null;
  final last = to.subtract(const Duration(days: 1));
  return 'من ${AppDate.ymd(from)} إلى ${AppDate.ymd(last)}';
}

/// يبني الكشف ويحفظه في التنزيلات ثم يفتحه بعارض النظام (ومنه يُطبَع أو
/// يُرسَل) — ويندوز بلا «مشاركة ملف» حقيقية، و`Printing.sharePdf` يفشل فيه
/// بصمت.
Future<void> shareAccountStatementPdf(
  AccountStatement s, {
  required String pharmacyName,
  DateTime? from,
  DateTime? to,
  StatementWords? words,
}) async {
  final bytes = await buildAccountStatementPdf(
    s,
    pharmacyName: pharmacyName,
    from: from,
    to: to,
    words: words,
  );
  final dir =
      await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  final stamp = AppDate.ymdHm(DateTime.now())
      .replaceAll(' ', '_')
      .replaceAll(':', '');
  final file = File('${dir.path}${Platform.pathSeparator}'
      // كشفُ العميل والمورّد بلا رمز حساب.
      'statement-${s.accountCode.isEmpty ? '' : '${s.accountCode}-'}$stamp.pdf');
  await file.writeAsBytes(bytes, flush: true);
  await launchUrl(Uri.file(file.path));
}
