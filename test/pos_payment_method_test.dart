import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/enums/dosage_form.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/network/server_capabilities.dart';
import 'package:saydaliati/core/result/result.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/accounts/account_providers.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/accounts/domain/repositories/account_repository.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/customers/customer_providers.dart';
import 'package:saydaliati/features/customers/domain/entities/customer.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_invoice_pane.dart';
import 'package:saydaliati/features/sales/data/repositories/batch_repository_impl.dart';
import 'package:saydaliati/features/sales/domain/entities/create_sale_input.dart';
import 'package:saydaliati/features/sales/data/dtos/sale_dto.dart';
import 'package:saydaliati/features/sales/data/mappers/sale_mapper.dart';
import 'package:saydaliati/features/sales/domain/entities/medicine_batch.dart';
import 'package:saydaliati/features/sales/domain/entities/sale.dart';
import 'package:saydaliati/features/sales/domain/repositories/sale_repository.dart';
import 'package:saydaliati/features/sales/presentation/providers/sale_invoice_printer.dart';
import 'package:saydaliati/features/sales/presentation/utils/invoice_pdf.dart';
import 'package:saydaliati/features/sales/sale_providers.dart';
import 'package:saydaliati/features/settings/report_pharmacy_name.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';

class _Sales extends Fake implements SaleRepository {
  final sent = <CreateSaleInput>[];

  @override
  Future<Result<String>> createSale(CreateSaleInput input) async {
    sent.add(input);
    return Result.success(offline ? '' : 's1');
  }

  bool offline = false;

  @override
  Future<Result<Sale>> getSale(String id) async =>
      Result.success(SaleDto.fromJson({'id': id, 'invoiceNumber': 42}).toEntity());
}

class _Batches extends Fake implements BatchRepository {
  @override
  Future<List<MedicineBatch>> forMedicine(
          String medicineId, String warehouseId) async =>
      const [];
}

class _Accounts extends Fake implements AccountRepository {
  @override
  Future<Result<List<Account>>> getAll() async => const Result.success([
        Account(
          id: 'bank',
          name: 'البنك',
          code: '1102',
          accountType: AccountType.asset,
          isActive: true,
          currentBalance: 0,
          isSystem: true,
        ),
      ]);
}

void main() {
  late _Sales sales;
  late List<SaleInvoiceDoc> printed;

  Future<void> pump(WidgetTester tester) async {
    sales = _Sales();
    printed = [];
    final key = GlobalKey<PosInvoicePaneState>();
    final quantities = ValueNotifier<Map<String, double>>(const {});
    addTearDown(quantities.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currenciesProvider.overrideWith((ref) async => const [
              Currency(
                id: 'syp',
                code: 'SYP',
                name: 'ليرة',
                symbol: 'ل.س',
                exchangeRate: 1,
                isBaseCurrency: true,
                isActive: true,
              ),
            ]),
        customersProvider.overrideWith((ref) async => const [
              Customer(
                id: 'c1',
                firstName: 'سامر',
                lastName: '',
                phone: '',
                address: '',
              ),
            ]),
        stockListProvider.overrideWith((ref) async => const []),
        dashboardProvider.overrideWith((ref) => Completer<Never>().future),
        serverCapabilitiesProvider.overrideWith((ref) => Completer<Never>().future),
        defaultWarehouseIdProvider.overrideWith((ref) async => 'w'),
        batchRepositoryProvider.overrideWithValue(_Batches()),
        saleRepositoryProvider.overrideWithValue(sales),
        reportPharmacyNameProvider.overrideWithValue(() async => 'صيدلية'),
        saleInvoicePrinterProvider.overrideWithValue(
            (doc, {required pharmacyName}) async => printed.add(doc)),
        accountRepositoryProvider.overrideWithValue(_Accounts()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SizedBox(
              width: 520,
              height: 700,
              child: PosInvoicePane(key: key, lineQuantities: quantities),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    key.currentState!.addMedicine(Medicine(
      id: 'm',
      brandName: 'Augmentin',
      brandNameArabic: 'أوغمنتين',
      genericName: 'Amoxicillin',
      barcode: '1',
      dosageForm: DosageForm.values.first,
      categoryId: 'c',
      manufacturerId: 'f',
      manufacturerName: 'ش',
      units: const [
        MedicineUnit(
            unitId: 'u', unitName: 'علبة', salePrice: 100, isDefault: true),
      ],
    ));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, PaymentMethod method) async {
    await tester.tap(find.text(PaymentMethod.cash.label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(method.label).last);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('حفظ الفاتورة'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('«حفظ وطباعة» تطبع ما حُفظ برقمه وطريقة دفعه', (tester) async {
    await pump(tester);
    await choose(tester, PaymentMethod.bankTransfer);
    await tester.tap(find.text('حفظ وطباعة'));
    await tester.pumpAndSettle();
    expect(sales.sent, hasLength(1));
    final doc = printed.single;
    expect(
      (doc.invoiceNumber, doc.total, doc.paymentLabel, doc.lines.single.quantity),
      (42, 100.0, PaymentMethod.bankTransfer.label, 1.0),
    );
  });

  testWidgets('«حفظ الفاتورة» لا تطبع، وبلا اتصالٍ تُطبع بلا رقم',
      (tester) async {
    await pump(tester);
    await save(tester);
    expect(printed, isEmpty);
    await pump(tester);
    sales.offline = true;
    await tester.tap(find.text('حفظ وطباعة'));
    await tester.pumpAndSettle();
    expect(printed.single.invoiceNumber, 0);
  });

  testWidgets('الافتراضي نقدي، والصندوق يختاره الخادم', (tester) async {
    await pump(tester);
    await save(tester);
    expect(sales.sent.single.paymentMethod, PaymentMethod.cash);
    expect(sales.sent.single.paymentAccountId, isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('آجل بلا عميل لا يُرسَل، ومع العميل يُرسَل ثم يعود النقدي',
      (tester) async {
    await pump(tester);
    await choose(tester, PaymentMethod.credit);
    await save(tester);
    expect(sales.sent, isEmpty);
    expect(find.text(AppStrings.creditSaleNeedsCustomer), findsOneWidget);
    await tester.pumpAndSettle();

    await tester.tap(find.text(AppStrings.noCustomer));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سامر'));
    await tester.pumpAndSettle();
    await save(tester);
    expect(sales.sent.single.paymentMethod, PaymentMethod.credit);
    expect(sales.sent.single.customerId, 'c1');
    expect(sales.sent.single.paymentAccountId, isNull);
    await tester.pumpAndSettle();
    expect(find.text(PaymentMethod.cash.label), findsOneWidget);
  });

  testWidgets('التحويل البنكي يُقيَّد على البنك لا على الصندوق', (tester) async {
    await pump(tester);
    await choose(tester, PaymentMethod.bankTransfer);
    await save(tester);
    expect(sales.sent.single.paymentAccountId, 'bank');
    await tester.pumpAndSettle();
  });
}
