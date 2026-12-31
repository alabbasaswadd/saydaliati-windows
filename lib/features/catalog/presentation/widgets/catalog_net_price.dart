import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// سعرُ النت لصنفٍ في الكاتلوغ، أو قفلٌ يشرح لمن لا تشمله باقتُه.
///
/// الباقةُ تحكم لا الرقم: نسخةٌ محلية سُحبت قبل انتهاء الاشتراك تحمله بعد.
class CatalogNetPrice extends ConsumerWidget {
  const CatalogNetPrice({required this.item, super.key});

  final CatalogItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (item.netPrice <= 0 && !item.netPriceLocked) {
      return const SizedBox.shrink();
    }
    if (ref.watch(planAccessProvider).denies(PlanKeys.netPrices)) {
      final unlocks = ref.watch(unlockingPlanProvider(PlanKeys.netPrices));
      return Tooltip(
        message: SubscriptionStrings.netForThisMedicine(unlocks?.plan.name),
        child: InkWell(
          borderRadius: AppRadius.brXs,
          onTap: () =>
              unawaited(showPlanNotice(context, featureKey: PlanKeys.netPrices)),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Icon(Icons.lock_outline_rounded,
                size: 15, color: Theme.of(context).colorScheme.primary),
          ),
        ),
      );
    }
    if (item.netPrice <= 0) return const SizedBox.shrink();
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(
        '${Formatters.number(item.netPrice)} ${item.currencySymbol}',
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}
