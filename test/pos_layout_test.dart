import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/enums/dosage_form.dart';
import 'package:saydaliati/core/offline/connectivity/connectivity_service.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/customers/customer_providers.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/manufacturers/domain/entities/manufacturer.dart';
import 'package:saydaliati/features/manufacturers/manufacturer_providers.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/pos/presentation/pages/pos_page.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _meds = [
  for (var i = 0; i < 12; i++)
    Medicine(
      id: 'm$i',
      brandName: 'Augmentin Extra Long Brand Name $i',
      brandNameArabic: 'أوغمنتين ١٠٠٠ ملغ أقراص مغلّفة طويلة الاسم $i',
      genericName: 'Amoxicillin',
      barcode: '62${i}0000000',
      dosageForm: DosageForm.values.first,
      categoryId: 'c',
      manufacturerId: 'f${i % 3}',
      manufacturerName: 'شركة الأدوية العربية المتحدة $i',
      units: const [
        MedicineUnit(
          unitId: 'u',
          unitName: 'علبة',
          salePrice: 125000,
          isDefault: true,
        ),
      ],
    ),
];

class _Catalog extends MedicineCatalog {
  @override
  Future<List<Medicine>> build() async => _meds;
}

Future<void> _pumpAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        medicineCatalogProvider.overrideWith(_Catalog.new),
        currenciesProvider.overrideWith(
          (ref) async => const [
            Currency(
              id: 'syp',
              code: 'SYP',
              name: 'ليرة',
              symbol: 'ل.س',
              exchangeRate: 1,
              isBaseCurrency: true,
              isActive: true,
            ),
          ],
        ),
        manufacturersProvider.overrideWith(
          (ref) async => [
            for (var i = 0; i < 3; i++)
              Manufacturer(
                id: 'f$i',
                name: 'شركة الأدوية العربية المتحدة $i',
                location: '',
              ),
          ],
        ),
        stockListProvider.overrideWith((ref) async => const []),
        customersProvider.overrideWith((ref) async => const []),
        dashboardProvider.overrideWith((ref) => Completer<Never>().future),
        onlineStatusProvider.overrideWith((ref) => Stream.value(true)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: PosPage()),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // من شاشةٍ عريضة إلى نافذةٍ مصغَّرة (المحتوى بعد الشريط الجانبي).
  for (final size in const [
    Size(1600, 900),
    Size(1200, 760),
    Size(1000, 640),
    Size(820, 560),
    // أصغر مساحةٍ ممكنة فعلاً: نافذة 1024×640 (الحدّ الأدنى في main.dart)
    // ناقص الشريط الجانبي الموسَّع (240) وشريط العنوان (40). كان هنا
    // 640×480 — أصغر مما يسمح به البرنامج أصلاً، فيفشل على حالٍ لا تقع.
    Size(784, 600),
  ]) {
    testWidgets(
      'POS lays out without overflow at ${size.width}x${size.height}',
      (tester) async {
        final errors = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (d) {
          errors.add(d.exceptionAsString());
          if (errors.length <= 2) debugPrint(d.toString());
        };
        addTearDown(() => FlutterError.onError = old);
        await _pumpAt(tester, size);
        FlutterError.onError = old;
        expect(errors, isEmpty, reason: errors.take(3).join('\n---\n'));
      },
    );
  }

  for (final size in const [
    Size(1600, 900),
    Size(1000, 640),
    Size(820, 560),
    // أصغر مساحةٍ ممكنة فعلاً: نافذة 1024×640 (الحدّ الأدنى في main.dart)
    // ناقص الشريط الجانبي الموسَّع (240) وشريط العنوان (40). كان هنا
    // 640×480 — أصغر مما يسمح به البرنامج أصلاً، فيفشل على حالٍ لا تقع.
    Size(784, 600),
  ]) {
    testWidgets('POS with invoice lines fits at ${size.width}x${size.height}', (
      tester,
    ) async {
      final errors = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        errors.add(d.exceptionAsString());
        if (errors.length <= 2) debugPrint(d.toString());
      };
      addTearDown(() => FlutterError.onError = old);
      await _pumpAt(tester, size);
      for (var i = 0; i < 3; i++) {
        final card = find.textContaining('أوغمنتين').at(i);
        await tester.ensureVisible(card);
        await tester.tap(card, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.pump(const Duration(milliseconds: 300));
      FlutterError.onError = old;
      expect(errors, isEmpty, reason: errors.take(3).join('\n---\n'));
    });
  }
}
