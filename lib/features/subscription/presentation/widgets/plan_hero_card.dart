import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';

/// هويةُ الباقة البصرية: تدرّجٌ وأيقونة بحسب مرتبتها بين الباقات لا باسمها —
/// فباقةٌ تُضاف من اللوحة تأخذ مكانها بلا تعديل.
class PlanLook {
  const PlanLook._(this.icon, this.colors, this.accent);

  factory PlanLook.of(int index) => switch (index) {
        <= 0 => PlanLook._(
            Icons.storefront_rounded,
            [AppColors.primaryDark, Color.lerp(AppColors.primaryDark, AppColors.primary, .7)!],
            AppColors.primary,
          ),
        1 => PlanLook._(
            Icons.workspace_premium_rounded,
            [AppColors.primaryDark, Color.lerp(AppColors.primaryDark, AppColors.secondary, .75)!],
            AppColors.secondary,
          ),
        _ => PlanLook._(
            Icons.auto_awesome_rounded,
            [
              Color.lerp(AppColors.primaryDark, Colors.black, .62)!,
              Color.lerp(AppColors.primaryDark, Colors.black, .15)!,
            ],
            AppColors.warning,
          ),
      };

  final IconData icon;
  final List<Color> colors;
  final Color accent;

  Gradient get gradient => LinearGradient(
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional.bottomEnd,
        colors: colors,
      );
}

/// بطاقةُ «باقتك الحالية»: الاسمُ والحالةُ وتاريخُ النهاية بلمحةٍ واحدة.
class PlanHeroCard extends StatelessWidget {
  const PlanHeroCard({
    required this.plan,
    required this.rank,
    required this.now,
    this.onRenew,
    super.key,
  });

  final CurrentPlan plan;

  /// مرتبةُ الباقة بين المعروضات — تختار مظهرها.
  final int rank;
  final DateTime now;
  final VoidCallback? onRenew;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final look = PlanLook.of(rank);
    const fg = AppColors.onPrimary;
    final soft = fg.withValues(alpha: .86);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: look.gradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: look.colors.first.withValues(alpha: .28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // دائرتان خافتتان تكسران سطحَ التدرّج، وأيقونةُ الباقة فوقهما.
            PositionedDirectional(end: -48, top: -56, child: _disc(fg, 190, .08)),
            PositionedDirectional(end: 34, bottom: -70, child: _disc(fg, 130, .06)),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(SubscriptionStrings.currentPlan,
                                style: text.labelLarge?.copyWith(color: soft)),
                            Text(
                              plan.name,
                              style: text.headlineMedium?.copyWith(
                                color: fg,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppSpacing.hMd,
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: fg.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(look.icon, color: fg, size: 28),
                      ),
                    ],
                  ),
                  if (plan.tagline.isNotEmpty) ...[
                    AppSpacing.vSm,
                    Text(plan.tagline,
                        style: text.bodyMedium?.copyWith(color: soft, height: 1.6)),
                  ],
                  AppSpacing.vLg,
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final (icon, label) in _facts())
                        _GlassPill(icon: icon, label: label),
                    ],
                  ),
                  if (onRenew != null) ...[
                    AppSpacing.vLg,
                    FilledButton.icon(
                      onPressed: onRenew,
                      style: FilledButton.styleFrom(
                        backgroundColor: fg,
                        foregroundColor: look.colors.first,
                        minimumSize: const Size(0, 44),
                      ),
                      icon: const Icon(Icons.autorenew_rounded, size: AppSizes.iconSm),
                      label: const Text(SubscriptionStrings.renew),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<(IconData, String)> _facts() {
    final ends = plan.endsOn;
    final grace = plan.graceEndsOn;

    switch (plan.status) {
      case PlanStatus.expired:
        return [
          (
            Icons.event_busy_rounded,
            SubscriptionStrings.expiredOn(plan.expiredPlanName ?? '', ends),
          ),
        ];
      case PlanStatus.pastDue:
        return [
          (Icons.error_outline_rounded, SubscriptionStrings.pastDue),
          if (grace != null)
            (Icons.hourglass_bottom_rounded, SubscriptionStrings.graceUntil(grace)),
        ];
      case PlanStatus.trialing || PlanStatus.active || PlanStatus.other:
        return [
          if (plan.isGift)
            (Icons.card_giftcard_rounded, SubscriptionStrings.gift)
          else if (plan.status != PlanStatus.other)
            (
              Icons.check_circle_rounded,
              plan.status == PlanStatus.trialing
                  ? SubscriptionStrings.trialing
                  : SubscriptionStrings.active,
            ),
          if (ends == null)
            (Icons.all_inclusive_rounded, SubscriptionStrings.noEnd)
          else ...[
            (Icons.event_rounded, SubscriptionStrings.endsOn(ends)),
            (Icons.schedule_rounded, SubscriptionStrings.daysLeft(plan.daysLeft(now)!)),
          ],
        ];
    }
  }

  static Widget _disc(Color color, double size, double alpha) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: alpha),
          ),
        ),
      );
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    const fg = AppColors.onPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: fg, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
