import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/domain/catalog_pricing.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/currencies/presentation/widgets/exchange_rate_dialog.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';

/// عملاتٌ سُئل عنها في هذه الجلسة فأُجّلت — لا يُعاد السؤال مع كلّ صنف.
final _postponedRatesProvider = Provider<Set<String>>((_) => {});

/// يسأل عن سعر الصرف حين يُحتاج إليه: صنفٌ من الكاتلوغ مسعّرٌ بالدولار ولا سعرَ
/// للدولار بعد. من أجّل يُكمل عمله، وسعرُ الصنف يبقى فارغاً ليكتبه بنفسه.
Future<void> ensureCatalogRate(
  BuildContext context,
  WidgetRef ref,
  Iterable<CatalogItem> items,
) async {
  if (!items.any((i) => i.pricePublic > 0 || i.netPrice > 0)) return;
  var currencies = ref.read(currenciesProvider).value;
  if (currencies == null) {
    // مهلةٌ قصيرة: بلا اتصال لا تصل القائمة، والإضافةُ لا تتوقّف عليها.
    try {
      currencies = await ref
          .read(currenciesProvider.future)
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      return;
    }
  }
  final base = currencies.where((c) => c.isBaseCurrency).firstOrNull;
  final missing = currencyMissingRate(items, base, currencies);
  if (missing == null || !context.mounted) return;

  final postponed = ref.read(_postponedRatesProvider);
  if (!postponed.contains(missing.id) &&
      canSetExchangeRate(ref)) {
    final saved = await showExchangeRateDialog(
      context,
      missing,
      base!,
      reason: 'هذا الصنف مسعّر بـ${missing.name}. اكتب سعر الصرف مرّة واحدة '
          'لنحسب سعره بعملتك.',
    );
    if (saved) return;
    postponed.add(missing.id);
  }
  if (!context.mounted) return;
  AppSnackbar.info(
    context,
    'لا يوجد سعر صرف لـ${missing.name} — اكتب سعر الصنف بنفسك.',
  );
}
