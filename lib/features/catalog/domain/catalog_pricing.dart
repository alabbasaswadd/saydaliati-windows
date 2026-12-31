import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/currencies/domain/currency_conversion.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';

/// سعر بيع صنف الكاتلوغ بالعملة الأساسية للصيدلية.
///
/// الكاتلوغ يقتبس بعملته هو (ليرة سورية، أو تركية لصيادلة إدلب، أو دولاراً
/// لصنف مستورد)، والصيدلية تمسك دفاترها بعملة واحدة. الخادم يُسعّر الكاتلوغ
/// بعملة الصيدلية أصلاً، فلا تحويل إلا حين تختلف عملة الصنف عن الأساسية فعلاً.
///
/// دالةٌ واحدة لكل من يقرأ سعراً من الكاتلوغ — شاشة الفاتورة بالمسح، وإضافة
/// الصنف إلى المخزون، وأول المدة. ثلاث نسخ من القاعدة نفسها تعني ثلاثة أماكن
/// تنحرف إحداها عن البقية عند أول تعديل، ورقمين مختلفين لنفس العلبة.
///
/// **صفرٌ حين لا سعرَ صرفٍ لعملة الصنف**: دولارٌ ونصف ليس ليرةً ونصفاً، والخانةُ
/// الفارغة تُملأ أمّا الرقمُ الخاطئ فيُباع به. ويسبقها سؤالُ السعر —
/// `ensureCatalogRate`.
double catalogSalePriceInBase(
  CatalogItem item,
  Currency? base,
  List<Currency> currencies,
) {
  if (item.pricePublic <= 0 || item.currency.isEmpty) return item.pricePublic;
  final itemCurrency =
      currencies.where((c) => c.code == item.currency).firstOrNull;
  if (base == null || base.code == item.currency) return item.pricePublic;
  if (itemCurrency == null || itemCurrency.exchangeRate <= 0) return 0;
  return convertToBase(item.pricePublic, base, itemCurrency);
}

/// عملةٌ يُسعَّر بها أحدُ [items] ولم يُحدَّد سعرُ صرفها، أو `null`.
Currency? currencyMissingRate(
  Iterable<CatalogItem> items,
  Currency? base,
  List<Currency> currencies,
) {
  if (base == null) return null;
  for (final item in items) {
    if (item.pricePublic <= 0 && item.netPrice <= 0) continue;
    if (item.currency.isEmpty || item.currency == base.code) continue;
    final c = currencies.where((c) => c.code == item.currency).firstOrNull;
    if (c != null && c.exchangeRate <= 0) return c;
  }
  return null;
}
