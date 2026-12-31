import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/shared/utils/xlsx_export.dart';

void main() {
  test('builds a valid RTL workbook with numeric and text cells', () {
    final bytes = buildXlsx(
      sheetName: 'المخزون: تجربة/1',
      headers: const ['الدواء', 'الكمية', 'الانتهاء'],
      rows: [
        ['بنادول <500>', 12.5, DateTime(2027, 5, 31)],
        ['A & B', 3, null],
      ],
    );
    final zip = ZipDecoder().decodeBytes(bytes);
    final names = zip.files.map((f) => f.name).toSet();
    expect(names, containsAll(<String>[
      '[Content_Types].xml',
      '_rels/.rels',
      'xl/workbook.xml',
      'xl/_rels/workbook.xml.rels',
      'xl/styles.xml',
      'xl/worksheets/sheet1.xml',
    ]));

    String read(String n) =>
        utf8.decode(zip.files.firstWhere((f) => f.name == n).content);
    final sheet = read('xl/worksheets/sheet1.xml');
    expect(sheet, contains('rightToLeft="1"'));
    expect(sheet, contains('<c r="B2"><v>12.5</v></c>'));
    expect(sheet, contains('<c r="B3"><v>3</v></c>'));
    expect(sheet, contains('2027-05-31'));
    expect(sheet, contains('بنادول &lt;500&gt;'));
    expect(sheet, contains('A &amp; B'));
    // اسم الورقة بلا المحارف المحظورة.
    expect(read('xl/workbook.xml'), contains('name="المخزون  تجربة 1"'));
  });

  test('اسمُ الصيدلية وعنوانُ التقرير فوق الجدول، والفارغُ يُسقَط', () {
    final zip = ZipDecoder().decodeBytes(buildXlsx(
      sheetName: 's',
      heading: const ['صيدلية الشفاء', '', 'كشف حساب'],
      headers: const ['أ', 'ب'],
      rows: const [
        ['س', 7]
      ],
    ));
    final sheet = utf8.decode(zip.files
        .firstWhere((f) => f.name == 'xl/worksheets/sheet1.xml')
        .content);
    expect(sheet, contains('ySplit="3" topLeftCell="A4"'));
    expect(sheet, matches(RegExp('<c r="A1"[^>]*s="2">.*صيدلية الشفاء')));
    expect(sheet, matches(RegExp('<c r="A2"[^>]*s="2">.*كشف حساب')));
    expect(sheet, matches(RegExp('<c r="A3"[^>]*s="1">')));
    expect(sheet, contains('<c r="B4"><v>7</v></c>'));
  });
}
