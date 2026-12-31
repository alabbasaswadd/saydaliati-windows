import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/domain/net_price_hint.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/presentation/widgets/plan_hero_card.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';

/// في خانة سعر الشراء داخل الجدول: السعرُ المكتوب هو سعرُ النت، أو زرٌّ يعيده
/// بعد أن غيّره الصيدلي، أو قفلٌ لمن لا تشمله باقتُه.
class NetPriceMark extends ConsumerWidget {
  const NetPriceMark({
    required this.hint,
    required this.applied,
    required this.amountLabel,
    required this.onApply,
    super.key,
  });

  final NetPriceHint hint;
  final bool applied;

  /// سعرُ النت بعملة الخانة ووحدتها. `null` ⇒ لا يُعرف لهذه الوحدة.
  final String? amountLabel;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    if (hint.locked) {
      final unlocks = ref.watch(unlockingPlanProvider(PlanKeys.netPrices));
      return _icon(
        icon: Icons.lock_rounded,
        color: PlanLook.of(unlocks?.rank ?? 1).accent,
        tooltip: SubscriptionStrings.netForThisMedicine(unlocks?.plan.name),
        onTap: () =>
            unawaited(showPlanNotice(context, featureKey: PlanKeys.netPrices)),
      );
    }
    final amount = amountLabel;
    if (amount == null) return const SizedBox.shrink();
    return applied
        ? _icon(
            icon: Icons.sell_rounded,
            color: scheme.primary,
            tooltip: SubscriptionStrings.netSuggested,
          )
        : _icon(
            icon: Icons.restart_alt_rounded,
            color: context.semantic.textSecondary,
            tooltip:
                '${SubscriptionStrings.netIs(amount)} · ${SubscriptionStrings.netUse}',
            onTap: onApply,
          );
  }

  Widget _icon({
    required IconData icon,
    required Color color,
    required String tooltip,
    VoidCallback? onTap,
  }) =>
      Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.brXs,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Icon(icon, size: 15, color: color),
          ),
        ),
      );
}

/// تنويهٌ واحد فوق جدول الفاتورة: أسعارُ النت لأصنافها في باقةٍ أعلى.
class NetPriceUpsell extends ConsumerWidget {
  const NetPriceUpsell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final unlocks = ref.watch(unlockingPlanProvider(PlanKeys.netPrices));
    final look = PlanLook.of(unlocks?.rank ?? 1);

    return Material(
      color: look.accent.withValues(alpha: .08),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.brMd,
        side: BorderSide(color: look.accent.withValues(alpha: .35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            unawaited(showPlanNotice(context, featureKey: PlanKeys.netPrices)),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: look.gradient,
                  borderRadius: AppRadius.brSm,
                ),
                child: Icon(look.icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      SubscriptionStrings.netForInvoice(unlocks?.plan.name),
                      style: text.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      SubscriptionStrings.netUpsellBody,
                      style: text.bodySmall
                          ?.copyWith(color: context.semantic.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  size: 20, color: context.semantic.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
