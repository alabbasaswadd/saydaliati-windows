import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/presentation/widgets/plan_hero_card.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/buttons/app_button.dart';

/// بطاقةُ باقةٍ معروضة: سعرُها وما تزيده على التي قبلها.
class PlanCard extends StatelessWidget {
  const PlanCard({
    required this.plan,
    required this.rank,
    required this.yearly,
    this.previous,
    this.highlighted = false,
    this.onRequest,
    this.fill = false,
    super.key,
  });

  final Plan plan;
  final int rank;
  final bool yearly;

  /// الباقةُ الأدنى مباشرةً — يُذكر الفرقُ عنها لا القائمةُ كلُّها ثانيةً.
  final Plan? previous;

  /// الخطوةُ التالية للصيدلية: إطارٌ بلون الباقة وزرٌّ ممتلئ.
  final bool highlighted;

  /// `null` = لا زرّ (باقتُه الحالية أو أدنى منها).
  final VoidCallback? onRequest;

  /// يملأ الارتفاعَ المتاح والزرُّ في القاع — للبطاقات المتجاورة.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final s = context.semantic;
    final look = PlanLook.of(rank);

    final base = previous;
    final builds = base != null && plan.includesAllOf(base);
    final features = builds
        ? plan.addedOver(base)
        : plan.features.where((f) => f.included).toList();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg + 2),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: highlighted || plan.isCurrent
              ? theme.colorScheme.primary
              : s.border,
          width: highlighted || plan.isCurrent ? 1.6 : 1,
        ),
        boxShadow: highlighted
            ? [
                BoxShadow(
                  color: theme.colorScheme.primary.withValues(alpha: .14),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: look.gradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(look.icon, color: Colors.white, size: AppSizes.iconMd),
              ),
              AppSpacing.hMd,
              Expanded(
                child: Text(plan.name,
                    style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              ),
              if (plan.isCurrent) const _CurrentBadge(),
            ],
          ),
          AppSpacing.vMd,
          _price(context),
          if (plan.tagline.isNotEmpty) ...[
            AppSpacing.vSm,
            Text(plan.tagline,
                style: text.bodySmall
                    ?.copyWith(color: s.textSecondary, height: 1.6)),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Divider(height: 1, color: s.border),
          ),
          if (builds) ...[
            Text(SubscriptionStrings.everythingIn(base.name),
                style: text.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
            AppSpacing.vSm,
          ],
          for (final f in features) _FeatureLine(feature: f),
          if (fill) const Spacer(),
          if (onRequest != null) ...[
            AppSpacing.vMd,
            if (highlighted)
              AppButton.primary(
                label: SubscriptionStrings.request(plan.name),
                icon: Icons.chat_rounded,
                onPressed: onRequest,
              )
            else
              AppButton.outline(
                label: SubscriptionStrings.request(plan.name),
                icon: Icons.chat_outlined,
                onPressed: onRequest,
              ),
          ],
        ],
      ),
    );
  }

  Widget _price(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted =
        text.bodySmall?.copyWith(color: context.semantic.textSecondary);

    final amount = plan.isFree
        ? SubscriptionStrings.free
        : Formatters.money(
            yearly ? plan.priceYearly : plan.priceMonthly, plan.currencyLabel);
    final period = plan.isFree
        ? SubscriptionStrings.freeForever
        : yearly
            ? SubscriptionStrings.perYear
            : SubscriptionStrings.perMonth;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            Text(amount,
                style:
                    text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text(period, style: muted),
          ],
        ),
        // المجانيةُ سطرُها فارغٌ بين الأعمدة وحدَها: لتبقى الأعمدةُ متحاذية.
        if (!plan.isFree || fill)
          Text(
            plan.isFree
                ? ''
                : yearly
                    ? SubscriptionStrings.equalsMonthly(Formatters.money(
                        (plan.priceYearly / 12).round(), plan.currencyLabel))
                    : SubscriptionStrings.orYearly(Formatters.money(
                        plan.priceYearly, plan.currencyLabel)),
            style: muted,
          ),
      ],
    );
  }
}

class _CurrentBadge extends StatelessWidget {
  const _CurrentBadge();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        SubscriptionStrings.currentPlan,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _FeatureLine extends StatelessWidget {
  const _FeatureLine({required this.feature});

  final PlanFeature feature;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.semantic;
    final soon = feature.comingSoon;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              soon ? Icons.schedule_rounded : Icons.check_circle_rounded,
              size: AppSizes.iconSm,
              color: soon ? s.textSecondary : theme.colorScheme.primary,
            ),
          ),
          AppSpacing.hSm,
          Expanded(
            child: Text(
              feature.name,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: soon ? s.textSecondary : null),
            ),
          ),
          if (soon)
            const SoonTag()
          else if (feature.valueText.isNotEmpty) ...[
            AppSpacing.hSm,
            Expanded(
              child: Text(
                feature.valueText,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w700, height: 1.7),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// «قريباً» — ميزةٌ معلَنة لم تُبنَ بعد؛ لا تُعرض كأنها تعمل.
class SoonTag extends StatelessWidget {
  const SoonTag({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.semantic;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: s.border,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(SubscriptionStrings.soon,
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: s.textSecondary)),
    );
  }
}
