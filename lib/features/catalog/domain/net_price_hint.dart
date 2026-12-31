import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/data/catalog_local_data_source.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/currencies/domain/currency_conversion.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';

/// ما تقوله الباقةُ عن سعر النت لسطرٍ يُكتب فيه سعرُ شراء.
class NetPriceHint {
  const NetPriceHint({this.perBaseUnit, this.locked = false});

  static const none = NetPriceHint();

  /// سعرُ النت للوحدة الأساسية **بالعملة الأساسية**. `null` ⇒ لا سعرَ يُقترح.
  final double? perBaseUnit;

  /// للدواء سعرُ نتٍ لا تشمله الباقة.
  final bool locked;

  bool get isEmpty => perBaseUnit == null && !locked;

  /// سعرُ النت لوحدةٍ من الدواء. وما فاق سعرَ بيعها ليس سعرَها: دواءٌ وحدتُه
  /// الأساسية حبّة وسعرُ الكاتلوغ للعلبة، فلا يُقترح.
  double? forUnit(MedicineUnit? unit) {
    final net = perBaseUnit;
    if (net == null || unit == null) return net;
    final cost = net * unit.conversionFactor;
    return unit.salePrice > 0 && cost > unit.salePrice ? null : cost;
  }
}

NetPriceHint _hint({
  required double amount,
  required bool locked,
  required String currencyCode,
  required bool denied,
  required Currency? base,
  required List<Currency> currencies,
}) {
  if (denied) return NetPriceHint(locked: locked || amount > 0);
  if (amount <= 0 || base == null) return NetPriceHint.none;

  final code = currencyCode.trim().toUpperCase();
  final source = base.code.trim().toUpperCase() == code
      ? base
      : currencies
          .where((c) => c.code.trim().toUpperCase() == code)
          .firstOrNull;
  // بلا سعر صرفٍ لا اقتراح: رقمٌ بعملةٍ أخرى يدخل كلفةَ البضاعة صامتاً.
  if (source == null || source.exchangeRate <= 0 || base.exchangeRate <= 0) {
    return NetPriceHint.none;
  }
  return NetPriceHint(perBaseUnit: convertToBase(amount, base, source));
}

NetPriceHint netPriceHintOfItem(
  CatalogItem item, {
  required PlanAccess access,
  required Currency? base,
  required List<Currency> currencies,
}) =>
    _hint(
      amount: item.netPrice,
      locked: item.netPriceLocked,
      currencyCode: item.currency,
      denied: access.denies(PlanKeys.netPrices),
      base: base,
      currencies: currencies,
    );

/// من مرآة الكاتلوغ أوّلاً: سعرُ النت على الدواء نسخةٌ من يوم إضافته لا تتبع
/// الكاتلوغ، وقد لا يحملها دواءٌ أُضيف قبل أن يُعرف سعرُه.
Future<NetPriceHint> netPriceHintOfMedicine(
    WidgetRef ref, Medicine medicine) async {
  final access = ref.read(planAccessProvider);
  final base = ref.read(baseCurrencyProvider);
  final currencies = ref.read(currenciesProvider).value ?? const <Currency>[];

  CatalogItem? item;
  try {
    item = await ref.read(catalogLocalDataSourceProvider).matchMedicine(
          barcodes: medicine.barcode.split(','),
          name: medicine.brandName.trim().isNotEmpty
              ? medicine.brandName
              : medicine.displayName,
          manufacturer: medicine.manufacturerName,
        );
  } catch (_) {
    // المرآةُ لم تُحمَّل: يبقى ما على الدواء نفسه.
  }
  if (item != null) {
    final hint = netPriceHintOfItem(item,
        access: access, base: base, currencies: currencies);
    if (!hint.isEmpty) return hint;
  }

  // دواءٌ موسومٌ بالدولار وسعرُ نتِه «ليس بالدولار»: عملتُه مجهولة هنا.
  final unknownCurrency = !medicine.isNetPriceInUsd &&
      medicine.currency.trim().toUpperCase() == 'USD';
  return _hint(
    amount: medicine.netPrice,
    locked: medicine.netPriceLocked,
    currencyCode: unknownCurrency
        ? ''
        : (medicine.isNetPriceInUsd ? 'USD' : medicine.currency),
    denied: access.denies(PlanKeys.netPrices),
    base: base,
    currencies: currencies,
  );
}
