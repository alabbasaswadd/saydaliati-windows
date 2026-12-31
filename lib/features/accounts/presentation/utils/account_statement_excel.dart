import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/accounts/domain/statement_words.dart';
import 'package:saydaliati/features/accounts/presentation/utils/account_statement_pdf.dart'
    show statementPeriodText;
import 'package:saydaliati/shared/utils/xlsx_export.dart';

/// كشفُ الحساب صفوفاً لملف Excel: يبدأ برصيد ما قبل الفترة ليُقرأ الرصيدُ
/// بعد كل حركة من سياقه، وينتهي بالمجاميع ومعنى الرصيد بكلام الصيدلي.
({List<String> heading, List<String> headers, List<List<Object?>> rows})
    accountStatementSheet(
  AccountStatement s, {
  required StatementWords words,
  required String pharmacyName,
  DateTime? from,
  DateTime? to,
}) {
  final base = s.baseCurrencyCode ?? '';
  final own = s.accountCurrencyCode == null || s.accountCurrencyCode == base
      ? null
      : s.accountCurrencyCode;
  num? amount(double v) => v == 0 ? null : v;

  return (
    heading: [
      pharmacyName,
      'كشف حساب ${s.accountName}',
      [
        statementPeriodText(from, to) ?? 'كل الفترات',
        if (base.isNotEmpty) 'المبالغ بعملة $base',
      ].join(' · '),
    ],
    headers: [
      'التاريخ',
      'البيان',
      words.debitTitle,
      words.creditTitle,
      'الرصيد',
      if (own != null) ...['${words.debit} ($own)', '${words.credit} ($own)'],
    ],
    rows: [
      [null, 'الرصيد قبل الفترة', null, null, s.openingBalance],
      for (final e in s.entries)
        [
          AppDate.ymd(e.date.toLocal()),
          e.description,
          amount(e.debit),
          amount(e.credit),
          e.runningBalance,
          if (own != null) ...[
            amount(e.originalDebit),
            amount(e.originalCredit),
          ],
        ],
      [
        null,
        'المجموع',
        s.entries.fold<double>(0, (sum, e) => sum + e.debit),
        s.entries.fold<double>(0, (sum, e) => sum + e.credit),
        s.closingBalance,
      ],
      [
        null,
        words.meaningOf(s.closingBalance),
        null,
        null,
        if (s.closingBalance != 0) s.closingBalance.abs(),
      ],
    ],
  );
}

/// يحفظ الكشف ملفَّ Excel ويفتحه، ويعيد مساره.
Future<String> exportAccountStatementExcel(
  AccountStatement s, {
  required StatementWords words,
  required String pharmacyName,
  DateTime? from,
  DateTime? to,
}) {
  final sheet = accountStatementSheet(s,
      words: words, pharmacyName: pharmacyName, from: from, to: to);
  return saveAndOpenXlsx(
    baseName:
        s.accountCode.isEmpty ? 'statement' : 'statement-${s.accountCode}',
    sheetName: 'كشف حساب',
    heading: sheet.heading,
    headers: sheet.headers,
    rows: sheet.rows,
  );
}
