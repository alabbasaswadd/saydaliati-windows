import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// يبني ملف Excel (.xlsx) حقيقياً من رأسٍ وصفوف — بلا مكتبة excel.
///
/// مكتبة `excel` تُجبر على تخفيض `archive` و`xml` اللتين تعتمد عليهما مكتبات
/// PDF والطباعة؛ وملف xlsx ليس إلا حزمة zip بخمسة ملفات XML، فيُكتَب هنا
/// مباشرةً. الورقة **من اليمين لليسار**، والرأس عريض ومثبَّت، والأرقام خلايا
/// رقمية حقيقية (تُجمَع وتُفرَز في Excel) لا نصوصاً.
///
/// [heading] أسطرٌ عريضة فوق الجدول (اسم الصيدلية، عنوان التقرير، الفترة)؛
/// الفارغ منها يُسقَط، ويبقى رأس الأعمدة مثبَّتاً تحتها.
///
/// الخلية: `num` ← رقم، `DateTime` ← نص `yyyy-MM-dd`، وغير ذلك ← نص.
Uint8List buildXlsx({
  required String sheetName,
  List<String> heading = const [],
  required List<String> headers,
  required List<List<Object?>> rows,
}) {
  String esc(String s) => const HtmlEscape(HtmlEscapeMode.element)
      .convert(s)
      .replaceAll('"', '&quot;')
      // محارف التحكّم غير مسموحة في XML.
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

  String col(int i) {
    var n = i + 1;
    var s = '';
    while (n > 0) {
      final r = (n - 1) % 26;
      s = String.fromCharCode(65 + r) + s;
      n = (n - 1) ~/ 26;
    }
    return s;
  }

  final titles = [for (final t in heading) if (t.trim().isNotEmpty) t.trim()];
  final top = titles.length; // صفُّ رأس الأعمدة (من الصفر).

  String cell(Object? v, int r, int c, {bool header = false, int? styleId}) {
    final ref = '${col(c)}${r + 1}';
    final id = styleId ?? (header ? 1 : 0);
    final style = id > 0 ? ' s="$id"' : '';
    if (v is num && v.isFinite) {
      return '<c r="$ref"$style><v>$v</v></c>';
    }
    final text = v is DateTime
        ? '${v.year}-${v.month.toString().padLeft(2, '0')}-'
            '${v.day.toString().padLeft(2, '0')}'
        : (v?.toString() ?? '');
    return '<c r="$ref" t="inlineStr"$style><is><t xml:space="preserve">'
        '${esc(text)}</t></is></c>';
  }

  final sheet = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">')
    ..write('<sheetViews><sheetView rightToLeft="1" workbookViewId="0">')
    ..write('<pane ySplit="${top + 1}" topLeftCell="A${top + 2}" activePane="bottomLeft" state="frozen"/>')
    ..write('</sheetView></sheetViews>')
    ..write('<cols>');
  for (var c = 0; c < headers.length; c++) {
    // عرضٌ تقريبي من أطول نصٍّ في العمود، بين حدّين معقولين.
    var width = headers[c].length;
    for (final row in rows.take(500)) {
      if (c < row.length) {
        final len = (row[c]?.toString() ?? '').length;
        if (len > width) width = len;
      }
    }
    final w = (width + 3).clamp(8, 60);
    sheet.write('<col min="${c + 1}" max="${c + 1}" width="$w" customWidth="1"/>');
  }
  sheet
    ..write('</cols><sheetData>');
  for (var t = 0; t < top; t++) {
    sheet.write('<row r="${t + 1}">${cell(titles[t], t, 0, styleId: 2)}</row>');
  }
  sheet.write('<row r="${top + 1}">');
  for (var c = 0; c < headers.length; c++) {
    sheet.write(cell(headers[c], top, c, header: true));
  }
  sheet.write('</row>');
  for (var r = 0; r < rows.length; r++) {
    sheet.write('<row r="${top + r + 2}">');
    for (var c = 0; c < rows[r].length; c++) {
      sheet.write(cell(rows[r][c], top + r + 1, c));
    }
    sheet.write('</row>');
  }
  sheet.write('</sheetData></worksheet>');

  // اسم الورقة: بلا المحارف المحظورة في Excel، وبحدّ ٣١ محرفاً.
  final cleaned = sheetName.replaceAll(RegExp(r'[\\/?*\[\]:]'), ' ').trim();
  final safeName = esc(cleaned.isEmpty
      ? 'Sheet1'
      : cleaned.substring(0, cleaned.length.clamp(0, 31)));

  const contentTypes =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>';
  const rootRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';
  final workbook =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="$safeName" sheetId="1" r:id="rId1"/></sheets>'
      '</workbook>';
  const workbookRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';
  // الأنماط: 0 عادي، 1 رأسٌ عريض بخلفية رمادية، 2 سطرُ عنوانٍ عريض.
  const styles =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
      '<fills count="3"><fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFE2EFEC"/><bgColor indexed="64"/></patternFill></fill></fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>'
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs>'
      '</styleSheet>';

  final archive = Archive();
  void add(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('[Content_Types].xml', contentTypes);
  add('_rels/.rels', rootRels);
  add('xl/workbook.xml', workbook);
  add('xl/_rels/workbook.xml.rels', workbookRels);
  add('xl/styles.xml', styles);
  add('xl/worksheets/sheet1.xml', sheet.toString());
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

/// يكتب الملف في مجلد التنزيلات (أو المستندات) ويفتحه في Excel، ويعيد مساره.
///
/// على ويندوز لا «مشاركة ملف» حقيقية: الأنفع أن يُحفظ حيث يجده الصيدلي ثم
/// يُفتح مباشرة. واسم الملف يحمل التاريخ والوقت فلا يكتب تصديرٌ فوق سابقه.
Future<String> saveAndOpenXlsx({
  required String baseName,
  required String sheetName,
  List<String> heading = const [],
  required List<String> headers,
  required List<List<Object?>> rows,
}) async {
  final bytes = buildXlsx(
      sheetName: sheetName, heading: heading, headers: headers, rows: rows);
  final dir = await getDownloadsDirectory() ??
      await getApplicationDocumentsDirectory();
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final stamp = '${now.year}-${two(now.month)}-${two(now.day)}_'
      '${two(now.hour)}${two(now.minute)}';
  final file = File('${dir.path}${Platform.pathSeparator}$baseName-$stamp.xlsx');
  await file.writeAsBytes(bytes, flush: true);
  await launchUrl(Uri.file(file.path));
  return file.path;
}
