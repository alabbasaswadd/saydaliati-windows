import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/enums/dosage_form.dart';
import 'package:saydaliati/core/result/result.dart';
import 'package:saydaliati/core/localization/app_material_localizations.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/accounts/account_providers.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/data/catalog_item_dto.dart';
import 'package:saydaliati/features/catalog/data/catalog_local_data_source.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/presentation/widgets/net_price_hint_bar.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/purchases/domain/entities/create_purchase_input.dart';
import 'package:saydaliati/features/purchases/domain/repositories/purchase_repository.dart';
import 'package:saydaliati/features/purchases/presentation/pages/purchase_create_page.dart';
import 'package:saydaliati/features/purchases/presentation/pages/stocktake_entry_page.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';
import 'package:saydaliati/features/suppliers/supplier_providers.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trina_grid/trina_grid.dart';

/// سعر النت في خانة الشراء: مقترحٌ لمن تشمله باقتُه، وخانةٌ فارغة وتنويهٌ لغيره.

final _med = Medicine(
  id: 'm1',
  brandName: 'Panadol',
  brandNameArabic: 'بنادول',
  genericName: 'Paracetamol',
  barcode: '111',
  dosageForm: DosageForm.values.first,
  categoryId: 'c1',
  units: const [
    MedicineUnit(
        unitId: 'u1', unitName: 'علبة', salePrice: 1000, isDefault: true),
  ],
);

class _Medicines extends MedicineCatalog {
  @override
  Future<List<Medicine>> build() async => [_med];
}

class _Mirror extends CatalogLocalDataSource {
  _Mirror(this.item) : super(db: AppDatabase(NativeDatabase.memory()));
  final CatalogItem item;

  @override
  Future<CatalogItem?> byBarcode(String barcode) async =>
      barcode == item.barcode ? item : null;
}

class _Purchases implements PurchaseRepository {
  final saved = <CreatePurchaseInput>[];

  @override
  Future<Result<void>> create(CreatePurchaseInput input) async {
    saved.add(input);
    return const Success(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MySubscription _subscription(String code) {
  final json = jsonDecode(
    File('test/features/subscription/subscription_fixture.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  for (final p in json['plans'] as List) {
    (p as Map)['isCurrent'] = p['code'] == code;
  }
  return MySubscription.fromJson(json);
}

Future<_Purchases> _pump(
  WidgetTester tester, {
  required Widget page,
  required bool pro,
  num netPrice = 640,
}) async {
  tester.view.physicalSize = const Size(1700, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final purchases = _Purchases();
  final item = CatalogItemDto.fromJson({
    'id': 'c1',
    'barcode': '111',
    'brandName': 'بنادول',
    'currency': 'SYP',
    'netPrice': pro ? netPrice : 0,
    'netPriceLocked': !pro && netPrice > 0,
  });
  await tester.pumpWidget(ProviderScope(
    overrides: [
      medicineCatalogProvider.overrideWith(_Medicines.new),
      catalogLocalDataSourceProvider.overrideWithValue(_Mirror(item)),
      currenciesProvider.overrideWith((ref) async => const [
            Currency(
                id: 'syp',
                code: 'SYP',
                name: 'ليرة',
                symbol: 'ل.س',
                exchangeRate: 1,
                isBaseCurrency: true,
                isActive: true),
          ]),
      defaultWarehouseIdProvider.overrideWith((ref) async => 'w1'),
      accountsListProvider.overrideWith((ref) async => const []),
      suppliersProvider.overrideWith((ref) async => const []),
      purchaseRepositoryProvider.overrideWithValue(purchases),
      currentUserProvider.overrideWith((ref) async => {
            'features': {'catalog.net-price': pro},
          }),
      mySubscriptionProvider
          .overrideWith((ref) async => _subscription(pro ? 'pro' : 'basic')),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        AppMaterialLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      // تُفتح الشاشةُ في التطبيق والأدويةُ والمستودعُ محمَّلان.
      home: Consumer(builder: (_, ref, _) {
        final ready = ref.watch(medicineCatalogProvider).hasValue &
            ref.watch(defaultWarehouseIdProvider).hasValue;
        return ready ? page : const SizedBox.shrink();
      }),
    ),
  ));
  await tester.pumpAndSettle();
  return purchases;
}

Future<void> _pickInPurchase(WidgetTester tester) async {
  // تخطيطُ الشبكة يبتلع النقرةَ المحاكاة، فيُستدعى الزرُّ مباشرةً.
  tester
      .widget<TextButton>(find.ancestor(
        of: find.text('اختر مادة…'),
        matching: find.bySubtype<TextButton>(),
      ))
      .onPressed!();
  await tester.pumpAndSettle();
  await tester.tap(find.text('بنادول').last);
  await tester.pumpAndSettle();
}

Future<void> _countInStocktake(WidgetTester tester) async {
  await tester.tap(find.text('اضغط Enter للبحث عن صنف…'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('بنادول').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('بلا تاريخ'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(1), '4');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle(const Duration(seconds: 1));
}

/// قيمةُ خانة الكلفة في سطر الفاتورة الأوّل.
Object? _cost(WidgetTester tester) => tester
    .widget<AppGrid>(find.byType(AppGrid))
    .rows
    .first
    .cells['cost']!
    .value;

const _banner = 'سعر النت لأصناف في هذه الفاتورة متاح في باقة البرو';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('فاتورة الشراء', () {
    testWidgets('pro: the net price is suggested and quantity stays editable',
        (tester) async {
      await _pump(tester, page: const PurchaseCreatePage(), pro: true);
      await _pickInPurchase(tester);

      expect(_cost(tester), 640);
      expect(find.byIcon(Icons.sell_rounded), findsOneWidget);
      expect(find.text(_banner), findsNothing);
      final manager =
          tester.state<TrinaGridState>(find.byType(TrinaGrid)).stateManager;
      expect(manager.currentCell?.column.field, 'qty');
      expect(manager.isEditing, isTrue);
    });

    testWidgets('pro: without a net price the percentage stays',
        (tester) async {
      await _pump(tester,
          page: const PurchaseCreatePage(), pro: true, netPrice: 0);
      await _pickInPurchase(tester);
      expect(_cost(tester), 820);
      expect(find.byType(NetPriceMark), findsNothing);
    });

    testWidgets('pro: a net price above the sale price is not suggested',
        (tester) async {
      await _pump(tester,
          page: const PurchaseCreatePage(), pro: true, netPrice: 5000);
      await _pickInPurchase(tester);
      expect(_cost(tester), 820);
    });

    testWidgets('basic: blank price, one notice, and a forgotten one is caught',
        (tester) async {
      final purchases = await _pump(tester,
          page: const PurchaseCreatePage(isOpeningBalance: true), pro: false);
      await _pickInPurchase(tester);

      expect(_cost(tester), '');
      expect(find.text(_banner), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      expect(find.text('اكتب السعر'), findsOneWidget);

      await tester.tap(find.text('حفظ').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('اكتب سعر شراء «بنادول» أولاً'), findsOneWidget);
      expect(purchases.saved, isEmpty);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('basic: no notice when the medicine has no net price',
        (tester) async {
      await _pump(tester,
          page: const PurchaseCreatePage(), pro: false, netPrice: 0);
      await _pickInPurchase(tester);
      expect(_cost(tester), '');
      expect(find.text(_banner), findsNothing);
    });
  });

  group('الجرد', () {
    testWidgets('pro: suggested, and restored after an edit', (tester) async {
      await _pump(tester, page: const StocktakeEntryPage(), pro: true);
      await _countInStocktake(tester);

      final cost = find.widgetWithText(TextField, '640');
      expect(cost, findsOneWidget);
      await tester.enterText(cost, '700');
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.restart_alt_rounded));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.widgetWithText(TextField, '640'), findsOneWidget);
    });

    testWidgets('basic: blank until typed, then it saves', (tester) async {
      final purchases =
          await _pump(tester, page: const StocktakeEntryPage(), pro: false);
      await _countInStocktake(tester);

      expect(find.text(_banner), findsOneWidget);
      await tester.tap(find.text('حفظ الجرد (Ctrl+S)'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('اكتب سعر شراء «بنادول» أولاً'), findsOneWidget);
      expect(purchases.saved, isEmpty);
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await tester.enterText(find.byType(TextField).last, '700');
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ الجرد (Ctrl+S)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(purchases.saved.single.lines.single.unitPrice, 700);
    });
  });
}
