import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';
import 'package:saydaliati/core/network/server_capabilities.dart';
import 'package:saydaliati/core/permissions/current_user_permissions.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/providers/core_providers.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/accounts/account_providers.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/reports/domain/report_period.dart';
import 'package:saydaliati/features/reports/presentation/pages/adjustments_report_page.dart';
import 'package:saydaliati/features/vouchers/presentation/pages/vouchers_list_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// خادمٌ وهميّ يسجّل ما كُتب إليه.
class _Api implements ApiClient {
  _Api(this.reads);

  final Map<String, dynamic> reads;
  final writes = <(String, String, Object?)>[];

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? queryParameters}) async =>
      reads[path] ?? const <dynamic>[];
  @override
  Future<dynamic> put(String path, {Object? data}) async =>
      writes.add(('PUT', path, data));
  @override
  Future<dynamic> delete(String path, {Object? data}) async =>
      writes.add(('DELETE', path, data));
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Map<String, dynamic> _entry(
  String id,
  String description, {
  String? originType,
  int? number,
  double amount = 100000,
}) =>
    {
      'id': id,
      'date': '2026-12-20T09:30:00Z',
      'description': description,
      'totalDepit': amount,
      'totalCredit': amount,
      'exchangeRate': 1,
      'hasOrigin': originType != null,
      'originType': originType,
      'originId': originType == null ? null : 'o-$id',
      'originNumber': number,
      'journalEntryDetails': [
        {'accountId': 'cash', 'debit': amount, 'credit': 0, 'account': {'name': 'الصندوق'}},
        {'accountId': 'capital', 'debit': 0, 'credit': amount, 'account': {'name': 'رأس المال'}},
      ],
    };

Map<String, dynamic> _adjustment(String id, {bool canEdit = true}) => {
      'id': id,
      'canEdit': canEdit,
      'date': DateTime.now().toUtc().toIso8601String(),
      'medicineName': 'بانادول $id',
      'isIncrease': false,
      'quantity': 6,
      'value': 15,
      'note': 'جرد',
    };

Account _account(String id, String name) => Account(
      id: id,
      name: name,
      code: id,
      accountType: AccountType.asset,
      isActive: true,
      currentBalance: 0,
      isSystem: true,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<_Api> open(WidgetTester tester, Widget page, Map<String, dynamic> reads,
      {String view = 'cards'}) async {
    SharedPreferences.setMockInitialValues({'reports.view': view});
    tester.view.physicalSize = const Size(1500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Api(reads);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        currentUserPermissionsProvider.overrideWithValue(
          const CurrentUserPermissions(
              roleId: 'r', roleName: 'Admin', codes: {'inventory.adjust', 'accounting.manage'}, known: true),
        ),
        serverCapabilitiesProvider.overrideWith((ref) async =>
            const ServerCapabilities(amountsInOriginalCurrency: true)),
        currenciesProvider.overrideWith((ref) async => const [
              Currency(
                  id: 'syp', code: 'SYP', name: 'ليرة', symbol: 'ل.س',
                  exchangeRate: 1, isBaseCurrency: true, isActive: true),
            ]),
        accountsListProvider.overrideWith((ref) async =>
            [_account('cash', 'الصندوق'), _account('capital', 'رأس المال')]),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Directionality(textDirection: TextDirection.rtl, child: page),
      ),
    ));
    await tester.pumpAndSettle();
    return api;
  }

  group('السندات', () {
    testWidgets('اليدوي يُعدَّل بمبلغه، والمولّد من فاتورة للعرض فقط',
        (tester) async {
      final api = await open(tester, const VouchersListPage(), {
        ApiEndpoints.journalEntries: [
          _entry('m', 'من رأس المال إلى الصندوق'),
          _entry('s', 'قيد فاتورة مبيعات رقم 12', originType: 'Sale', number: 12),
          _entry('k', 'قيد استلام مخزون', originType: 'Stock'),
        ],
      });

      // عرضٌ للثلاثة، وتعديلٌ وحذفٌ لليدوي وحده، ومصدرٌ لما له شاشة.
      expect(find.byIcon(Icons.visibility_outlined), findsNWidgets(3));
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsOneWidget);
      expect(find.byIcon(Icons.open_in_new), findsOneWidget);

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextFormField, '100000'), '10000');
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();

      final (method, path, data) = api.writes.single;
      expect((method, path), ('PUT', ApiEndpoints.journalEntryById('m')));
      final lines = (data! as Map)['journalEntryDetails'] as List;
      expect(lines.map((l) => (l['accountId'], l['debit'], l['credit'])),
          [('cash', 10000, 0), ('capital', 0, 10000)]);
    });

    testWidgets('عرضُ سند الفاتورة يقول من أين جاء ولماذا لا يُعدَّل',
        (tester) async {
      await open(tester, const VouchersListPage(), {
        ApiEndpoints.journalEntries: [
          _entry('s', 'قيد فاتورة مبيعات رقم 12', originType: 'Sale', number: 12),
        ],
      });
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pumpAndSettle();

      expect(find.textContaining('مولّد تلقائياً من فاتورة بيع #12'), findsOneWidget);
      expect(find.text('فتح المصدر'), findsOneWidget);
      expect(find.text('حفظ'), findsNothing);
    });
  });

  group('فواتير التسوية', () {
    final page = AdjustmentsReportPage(initialPeriod: ReportPeriod.month());

    for (final view in ['cards', 'table']) {
      testWidgets('تُعدَّل كميتُها ($view)', (tester) async {
        final api = await open(tester, page, {
          ApiEndpoints.stockAdjustmentsReport: [
            _adjustment('1'),
            _adjustment('2', canEdit: false),
          ],
        }, view: view);

        expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();
        await tester.enterText(find.widgetWithText(TextFormField, '6'), '4');
        await tester.tap(find.text('حفظ'));
        await tester.pumpAndSettle();

        final (method, path, data) = api.writes.single;
        expect((method, path), ('PUT', ApiEndpoints.stockAdjustmentById('1')));
        expect(data, {'quantity': 4.0, 'note': 'جرد'});
      });
    }

    testWidgets('حذفُها يُؤكَّد أولاً ويقول ما سيعود', (tester) async {
      final api = await open(tester, page, {
        ApiEndpoints.stockAdjustmentsReport: [_adjustment('1')],
      });
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(find.textContaining('ستعود إلى المخزون الكمية المُخرَجة (6)'),
          findsOneWidget);
      expect(api.writes, isEmpty);

      await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
      await tester.pumpAndSettle();
      expect(api.writes.single.$1, 'DELETE');
      expect(api.writes.single.$2, ApiEndpoints.stockAdjustmentById('1'));
    });
  });
}
