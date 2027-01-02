import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/features/catalog/data/catalog_item_dto.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';

void main() {
  group('PlanAccess.denies', () {
    test('قيمٌ لم تصل لا تحجب شيئاً', () {
      expect(PlanAccess.unknown.denies(PlanKeys.netPrices), isFalse);
      expect(PlanAccess.unknown.isKnown, isFalse);
    });

    test('مفتاحٌ غائب عن خادمٍ أقدم لا يحجب ما كان متاحاً', () {
      const access = PlanAccess({'accounts.max': 1});
      expect(access.denies(PlanKeys.netPrices), isFalse);
      expect(access.denies(PlanKeys.alternatives), isFalse);
    });

    test('المنعُ الصريح يحجب', () {
      const access = PlanAccess({
        'catalog.net-price': false,
        'client.windows': false,
        'medicines.alternatives': true,
      });
      expect(access.denies(PlanKeys.netPrices), isTrue);
      expect(access.denies(PlanKeys.windows), isTrue);
      expect(access.denies(PlanKeys.alternatives), isFalse);
    });

    test('القيمُ الفارغة اشتراكٌ انقضى فتحجب كلَّ شيء', () {
      const access = PlanAccess(<String, dynamic>{});
      expect(access.denies(PlanKeys.accountStatement), isTrue);
      expect(access.allows(PlanKeys.accounts), isFalse);
    });

    test('الحدُّ يُقرأ عدداً، وغيرُ العدد بلا حد', () {
      expect(const PlanAccess({'accounts.max': 3}).limit(PlanKeys.accounts), 3);
      expect(
          const PlanAccess({'accounts.max': null}).limit(PlanKeys.accounts),
          isNull);
    });
  });

  group('سعر النت في صنف الكاتلوغ', () {
    test('يُقرأ من سعر الصيدلاني', () {
      final item = CatalogItemDto.fromJson(
          {'id': '1', 'pricePharmacist': 9800, 'pricePublic': 12250});
      expect(item.netPrice, 9800);
      expect(item.netPriceLocked, isFalse);
      expect(item.netProfitPercent, closeTo(25, 0.001));
    });

    test('المحجوبُ صفرٌ معلَّم', () {
      final item = CatalogItemDto.fromJson(
          {'id': '1', 'pricePharmacist': 0, 'pharmacistPriceLocked': true});
      expect(item.hasNetPrice, isFalse);
      expect(item.netPriceLocked, isTrue);
      expect(item.netProfitPercent, isNull);
    });
  });

  group('المتبقّي من تجربة ويندوز', () {
    test('بالأيام ما دام يوماً فأكثر، مقرَّباً للأعلى', () {
      expect(SubscriptionStrings.trialLeft(const Duration(days: 7)),
          'يبقى 7 أيام');
      expect(SubscriptionStrings.trialLeft(const Duration(days: 6, hours: 2)),
          'يبقى 7 أيام');
      expect(SubscriptionStrings.trialLeft(const Duration(hours: 30)),
          'يبقى يومان');
      expect(SubscriptionStrings.trialLeft(const Duration(hours: 24)),
          'يبقى يوم واحد');
    });

    test('ثم بالساعات', () {
      expect(SubscriptionStrings.trialLeft(const Duration(hours: 5)),
          'تبقى 5 ساعات');
      expect(SubscriptionStrings.trialLeft(const Duration(minutes: 90)),
          'تبقى ساعتان');
      expect(SubscriptionStrings.trialLeft(const Duration(minutes: 20)),
          'تبقى أقل من ساعة');
    });
  });
}
