import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';

/// ما استُهلك من سقوف الباقة.
class PlanUsageCard extends StatelessWidget {
  const PlanUsageCard({required this.usage, super.key});

  final List<PlanUsage> usage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.semantic;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: s.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(SubscriptionStrings.usage,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          for (final u in usage) ...[
            AppSpacing.vLg,
            Row(
              children: [
                Expanded(child: Text(u.name, style: theme.textTheme.bodyMedium)),
                Text(
                  u.limit == null
                      ? '${u.used} · ${SubscriptionStrings.unlimited}'
                      : SubscriptionStrings.usedOf(u.used, u.limit!),
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            if (u.limit != null) ...[
              AppSpacing.vSm,
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: u.ratio,
                  minHeight: 8,
                  color: u.isFull ? s.warning : theme.colorScheme.primary,
                  backgroundColor: s.border,
                ),
              ),
            ],
            if (u.resetsOn != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(SubscriptionStrings.resets(u.resetsOn!),
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: s.textSecondary)),
            ],
          ],
        ],
      ),
    );
  }
}
