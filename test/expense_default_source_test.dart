import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/accounts/account_providers.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/expenses/presentation/pages/expense_form_dialog.dart';

Account _account(String id, String name, String code,
        {String? parentId, String? currencyId}) =>
    Account(
      id: id,
      name: name,
      code: code,
      parentId: parentId,
      accountType: AccountType.asset,
      isActive: true,
      currentBalance: 0,
      isSystem: true,
      currencyId: currencyId,
    );

Currency _currency(String id, String code, {bool base = false}) => Currency(
      id: id,
      code: code,
      name: code,
      symbol: code,
      exchangeRate: 1,
      isBaseCurrency: base,
      isActive: true,
    );

void main() {
  Future<void> open(WidgetTester tester, List<Currency> currencies) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currenciesProvider.overrideWith((ref) async => currencies),
        accountsListProvider.overrideWith((ref) async => [
              _account('p', 'الصندوق', '1101'),
              _account('b', 'بنك الليرة', '1102', currencyId: 'syp'),
              _account('u', 'صندوق الدولار', '1105',
                  parentId: 'p', currencyId: 'usd'),
              _account('s', 'صندوق الليرة السورية', '1106',
                  parentId: 'p', currencyId: 'syp'),
            ]),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    showExpenseFormDialog(context, categories: const []),
                child: const Text('فتح'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();
  }

  testWidgets('مصروف جديد: صندوق الليرة وعملتها ولو كانت الأساسية الدولار',
      (tester) async {
    await open(tester,
        [_currency('usd', 'USD', base: true), _currency('syp', 'SYP')]);
    expect(find.text('صندوق الليرة السورية'), findsOneWidget);
    expect(find.text('SYP'), findsOneWidget);
    expect(find.text('صندوق الدولار'), findsNothing);
  });

  testWidgets('بلا ليرة: صندوق العملة الأساسية', (tester) async {
    await open(tester, [_currency('usd', 'USD', base: true)]);
    expect(find.text('صندوق الدولار'), findsOneWidget);
  });
}
