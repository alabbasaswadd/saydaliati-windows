import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/accounts/presentation/utils/account_statement_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('كشف الحساب يُبنى بنصٍّ مختلط ومشكول وعبر عدّة صفحات', () async {
    final bytes = await buildAccountStatementPdf(
      AccountStatement(
        accountId: 'a',
        accountCode: '110301',
        accountName: 'أحمد المحمّد',
        openingBalance: -1500,
        closingBalance: 42000.5,
        baseCurrencyCode: 'SYP',
        entries: [
          for (var i = 1; i <= 60; i++)
            AccountStatementLine(
              journalEntryId: '$i',
              date: DateTime(2026, 12, 1 + i % 28),
              description: i.isEven
                  ? 'تسديدُ دفعةٍ من العميل'
                  : 'فاتورة مبيعات رقم INV-$i آجلة',
              debit: i.isOdd ? 12500 : 0,
              credit: i.isEven ? 4000.25 : 0,
              runningBalance: i * 700.0 - 5000,
            ),
        ],
      ),
      pharmacyName: 'صيدلية الشفاء 2',
      from: DateTime(2026, 12),
      to: DateTime(2027),
    );
    expect(bytes.length, greaterThan(5000));

    // للمعاينة اليدوية: STATEMENT_PDF_OUT=<path> flutter test …
    final out = Platform.environment['STATEMENT_PDF_OUT'];
    if (out != null) File(out).writeAsBytesSync(bytes);
  });
}
