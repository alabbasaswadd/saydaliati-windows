import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/offline/cache/cache_freshness.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/accounts/domain/bank_account.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/debts/debt_providers.dart';
import 'package:saydaliati/features/debts/domain/party_debt.dart';
import 'package:saydaliati/features/debts/presentation/pages/debts_page.dart';

Account _account(String id, String code, {String? parentId, String? currencyId}) =>
    Account(
      id: id,
      name: id,
      code: code,
      parentId: parentId,
      accountType: AccountType.asset,
      isActive: true,
      currentBalance: 0,
      isSystem: true,
      currencyId: currencyId,
    );

void main() {
  for (final supplier in [true, false]) {
    testWidgets(
        'جدول ديون ${supplier ? 'الموردين' : 'العملاء'} يعرض الرصيد الجديد بلا خروج من الصفحة',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      var balance = 9000.0;
      Future<List<PartyDebt>> load(Ref ref) async =>
          [PartyDebt(partyId: 'p', partyName: 'طرف', balance: balance)];

      await tester.pumpWidget(ProviderScope(
        overrides: [
          customerDebtsProvider.overrideWith(load),
          supplierDebtsProvider.overrideWith(load),
          currenciesProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: supplier
                ? const SupplierDebtsPage()
                : const CustomerDebtsPage(),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      // مرّتان في الشريط (المجموع والأكبر) ومرّةً في الجدول.
      expect(find.text('9,000'), findsNWidgets(3));

      balance = 2500;
      ProviderScope.containerOf(tester.element(find.byType(Scaffold)))
        ..invalidate(customerDebtsProvider)
        ..invalidate(supplierDebtsProvider);
      await tester.pumpAndSettle();

      expect(find.text('9,000'), findsNothing);
      expect(find.text('2,500'), findsNWidgets(3));
    });
  }

  test('التسديد والبيع يُسقطان حداثةَ أرصدة الحسابات', () {
    expect(cacheTypesTouchedByWrite('/pharmacy-api/Ledger/settle'),
        contains('accounts'));
    expect(cacheTypesTouchedByWrite('/pharmacy-api/Sale'),
        containsAll(['stocks', 'accounts']));
  });

  group('bankAccountFor', () {
    test('لا بنك ⇒ null', () {
      expect(bankAccountFor([_account('cash', '1101')], 'syp'), isNull);
    });
    test('بنكٌ ورقيّ بلا عملة يُقبل', () {
      expect(bankAccountFor([_account('bank', '1102')], 'syp')?.id, 'bank');
    });
    test('بنكٌ أب ⇒ فرعُ العملة، ولا يُعاد فرعُ عملةٍ أخرى', () {
      final accounts = [
        _account('bank', '1102'),
        _account('usd', '1120', parentId: 'bank', currencyId: 'usd'),
      ];
      expect(bankAccountFor(accounts, 'usd')?.id, 'usd');
      expect(bankAccountFor(accounts, 'syp'), isNull);
    });
  });
}
