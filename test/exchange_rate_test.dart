import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:saydaliati/app/shell/widgets/exchange_rate_header.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/permissions/current_user_permissions.dart';
import 'package:saydaliati/core/permissions/permission_codes.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/result/result.dart';
import 'package:saydaliati/core/theme/app_theme.dart';
import 'package:saydaliati/features/auth/presentation/pages/register_page.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/presentation/ensure_catalog_rate.dart';
import 'package:saydaliati/features/currencies/currency_providers.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/domain/repositories/currency_repository.dart';
import 'package:saydaliati/features/currencies/presentation/pages/currencies_page.dart';
import 'package:saydaliati/features/currencies/presentation/widgets/currency_picker_field.dart';
import 'package:saydaliati/features/currencies/presentation/widgets/exchange_rate_dialog.dart';

const _syp = Currency(
    id: 'syp', code: 'SYP', name: 'ليرة سورية', symbol: 'ل.س',
    exchangeRate: 1, isBaseCurrency: true, isActive: true);
const _usd = Currency(
    id: 'usd', code: 'USD', name: 'دولار أمريكي', symbol: r'$',
    exchangeRate: 0, isBaseCurrency: false, isActive: true);

/// الخادمُ بعملتيه كما يزرعهما: الدولارُ بلا سعر إلى أن يُكتب.
class _Repo extends Mock implements CurrencyRepository {
  double usdRate = 0;
  final List<double> saved = [];

  @override
  Future<Result<List<Currency>>> getCurrencies() async => Success([
        _syp,
        Currency(
            id: _usd.id, code: _usd.code, name: _usd.name, symbol: _usd.symbol,
            exchangeRate: usdRate, isBaseCurrency: false, isActive: true),
      ]);

  @override
  Future<Result<void>> setExchangeRate(String id, double rate) async {
    saved.add(rate);
    usdRate = rate;
    return const Success(null);
  }
}

const _item = CatalogItem(
    id: 'i', sakoCode: '', genericName: '', brandName: 'X',
    brandNameArabic: 'س', foreignName: '', strength: 0, barcode: '',
    dosageForm: 1, manufacturerName: '', description: '', note: '', usage: '',
    dosage: '', netPrice: 0, pricePublic: 1.5, currency: 'USD');

void main() {
  late _Repo repo;
  setUp(() => repo = _Repo());

  Future<void> pump(WidgetTester tester, Widget home,
      {bool canManage = true}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currencyRepositoryProvider.overrideWithValue(repo),
        currentUserPermissionsProvider.overrideWithValue(CurrentUserPermissions(
            roleId: 'r',
            roleName: 'x',
            codes: {
              PermissionCodes.accountingView,
              if (canManage) PermissionCodes.accountingManage,
            })),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (_, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: home,
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> typeRate(WidgetTester tester, String text) async {
    await tester.enterText(
        find.descendant(
            of: find.byType(Dialog).last, matching: find.byType(TextFormField)),
        text);
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();
  }

  test('السعرُ يُكتب ويُقرأ بلغة الناس', () {
    expect(storedRateOf('125'), 0.008);
    for (final v in ['135', '1.5', '0.25', '1000', '100']) {
      expect(humanRateText(storedRateOf(v)!), v);
    }
    expect(humanRateText(0), '');
    expect(exchangeRateError('13500', 'SYP'), contains('الجديدة'));
  });

  testWidgets('الشريط العلوي يذكّر بالسعر الناقص ويحفظه', (tester) async {
    await pump(tester, const Scaffold(body: ExchangeRateHeader()));
    await tester.tap(find.text('حدّد سعر دولار أمريكي'));
    await tester.pumpAndSettle();
    expect(find.textContaining('السعر الحالي'), findsNothing);

    await typeRate(tester, '13500'); // بالليرة القديمة: يُرفض
    expect(repo.saved, isEmpty);
    await typeRate(tester, '125'); // أوّلُ سعر: بلا تأكيد
    expect(repo.saved, [0.008]);
    expect(find.text('1 USD = 125 SYP'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('بلا صلاحيةٍ لا تذكير', (tester) async {
    await pump(tester, const Scaffold(body: ExchangeRateHeader()),
        canManage: false);
    expect(find.textContaining('حدّد'), findsNothing);
  });

  testWidgets('منتقي العملة يسأل عن السعر ثم يختارها', (tester) async {
    Currency? picked;
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                picked = await showCurrencyPicker(context, const [_syp]),
            child: const Text('افتح'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('دولار أمريكي'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
    await typeRate(tester, '125');
    expect(picked?.exchangeRate, 0.008);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('صنفٌ بالدولار يسأل مرّة، ومن أجّل لا يُسأل ثانيةً',
      (tester) async {
    await pump(
      tester,
      Scaffold(
        body: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => ensureCatalogRate(context, ref, const [_item]),
            child: const Text('أضف'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('أضف'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.cancel));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أضف'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(repo.saved, isEmpty);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('صفحة العملات: زرُّ السعر الناقص، واقتراحُ ما لم يُضَف',
      (tester) async {
    await pump(tester, const CurrenciesPage());
    expect(find.text(AppStrings.setRate), findsOneWidget);
    await tester.tap(find.text('إضافة عملة'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ActionChip, 'دولار أمريكي'), findsNothing);
    await tester.tap(find.widgetWithText(ActionChip, 'ليرة تركية'));
    await tester.pumpAndSettle();
    expect(find.text('TRY'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('إنشاء الحساب لا يسأل عن سعر الدولار', (tester) async {
    await pump(tester, const RegisterPage());
    expect(find.text('سعر صرف الدولار'), findsNothing);
    expect(find.textContaining('جاهزان في حسابك'), findsOneWidget);
  });
}
