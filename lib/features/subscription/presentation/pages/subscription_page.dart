import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/errors/failure.dart';
import 'package:saydaliati/core/theme/app_breakpoints.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/subscription/presentation/request_plan.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/presentation/widgets/plan_card.dart';
import 'package:saydaliati/features/subscription/presentation/widgets/plan_hero_card.dart';
import 'package:saydaliati/features/subscription/presentation/widgets/plan_usage_card.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';
import 'package:saydaliati/shared/widgets/buttons/app_refresh_button.dart';
import 'package:saydaliati/shared/widgets/buttons/app_segmented_pill.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

/// «باقتي» على سطح المكتب: الباقةُ واستهلاكُها جنباً إلى جنب، ثمّ الباقاتُ
/// أعمدةً متجاورة، ثمّ جدولُ مقارنةٍ كامل — العرضُ متاحٌ فلا يُطوى شيء.
class SubscriptionPage extends ConsumerWidget {
  const SubscriptionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(mySubscriptionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(SubscriptionStrings.title),
        actions: [
          AppRefreshButton(
            onRefresh: () => ref.refresh(mySubscriptionProvider.future),
          ),
        ],
      ),
      body: async.when(
        skipLoadingOnRefresh: true,
        loading: () => const LoadingState(),
        error: (e, _) => e is NotFoundFailure
            ? EmptyState(
                icon: Icons.workspace_premium_outlined,
                message: SubscriptionStrings.unavailable,
                actionLabel: 'إعادة المحاولة',
                onAction: () => ref.invalidate(mySubscriptionProvider),
              )
            : ErrorState.fromError(e,
                onRetry: () => ref.invalidate(mySubscriptionProvider)),
        data: (data) => _Body(data: data),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.data});

  final MySubscription data;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  bool _yearly = false;

  void _request(String planName) => requestPlan(
        context,
        planName: planName,
        yearly: _yearly,
        pharmacyName:
            ref.read(currentUserProvider).value?['pharmacyName']?.toString() ??
                '',
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = widget.data;
    final current = data.current;
    final now = DateTime.now();
    final paid = data.plans.where((p) => !p.isFree);
    final saved = paid.isEmpty
        ? 0
        : paid.map((p) => p.monthsSaved).reduce((a, b) => a < b ? a : b);
    final next = data.plans.where(data.isUpgrade).firstOrNull;
    final heading =
        theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800);

    final hero = PlanHeroCard(
      plan: current,
      rank: data.currentIndex,
      now: now,
      onRenew: current.needsRenewal(now)
          ? () => _request(current.expiredPlanName ?? current.name)
          : null,
    );

    return LayoutBuilder(builder: (context, box) {
      // عمودٌ لكل باقة ما دام للعمود 270 بكسلاً، وإلّا تتراصّ.
      final sideBySide = box.maxWidth >= 270 * data.plans.length + 80;

      Widget card(int i, {required bool fill}) => PlanCard(
            plan: data.plans[i],
            rank: i,
            yearly: _yearly,
            previous: i == 0 ? null : data.plans[i - 1],
            highlighted: identical(data.plans[i], next),
            fill: fill,
            onRequest: data.isUpgrade(data.plans[i])
                ? () => _request(data.plans[i].name)
                : null,
          );

      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (sideBySide && data.usage.isNotEmpty)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 5, child: hero),
                      AppSpacing.hLg,
                      Expanded(flex: 3, child: PlanUsageCard(usage: data.usage)),
                    ],
                  ),
                )
              else ...[
                hero,
                if (data.usage.isNotEmpty) ...[
                  AppSpacing.vLg,
                  PlanUsageCard(usage: data.usage),
                ],
              ],
              const SizedBox(height: AppSpacing.xxl),
              Row(
                children: [
                  Expanded(child: Text(SubscriptionStrings.allPlans, style: heading)),
                  AppSegmentedPill<bool>(
                    selected: _yearly,
                    onChanged: (v) => setState(() => _yearly = v),
                    options: [
                      const AppSegmentedOption(
                          value: false, label: SubscriptionStrings.monthly),
                      AppSegmentedOption(
                        value: true,
                        label: saved > 0
                            ? '${SubscriptionStrings.yearly} · ${SubscriptionStrings.save(saved)}'
                            : SubscriptionStrings.yearly,
                      ),
                    ],
                  ),
                ],
              ),
              AppSpacing.vLg,
              if (sideBySide)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < data.plans.length; i++) ...[
                        if (i > 0) AppSpacing.hLg,
                        Expanded(child: card(i, fill: true)),
                      ],
                    ],
                  ),
                )
              else
                for (var i = 0; i < data.plans.length; i++) ...[
                  if (i > 0) AppSpacing.vLg,
                  card(i, fill: false),
                ],
              const SizedBox(height: AppSpacing.xxl),
              Text(SubscriptionStrings.compare, style: heading),
              AppSpacing.vLg,
              _CompareTable(plans: data.plans),
            ],
          ),
        ),
      );
    });
  }
}

/// كلُّ ميزةٍ في سطرٍ وكلُّ باقةٍ في عمود.
class _CompareTable extends StatelessWidget {
  const _CompareTable({required this.plans});

  final List<Plan> plans;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.semantic;
    final rows = plans.isEmpty ? const <PlanFeature>[] : plans.first.features;
    const pad =
        EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md);

    TableRow header() => TableRow(
          decoration:
              BoxDecoration(color: theme.colorScheme.primary.withValues(alpha: .06)),
          children: [
            const SizedBox.shrink(),
            for (final p in plans)
              Padding(
                padding: pad,
                child: Text(
                  p.name,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: p.isCurrent ? theme.colorScheme.primary : null,
                  ),
                ),
              ),
          ],
        );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: s.border),
      ),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.6)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder(horizontalInside: BorderSide(color: s.border)),
        children: [
          header(),
          for (final row in rows)
            TableRow(children: [
              Padding(
                padding: pad,
                child: Text(row.name, style: theme.textTheme.bodyMedium),
              ),
              for (final p in plans)
                Padding(
                  padding: pad,
                  child: Center(child: _cell(context, p.feature(row.key))),
                ),
            ]),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, PlanFeature? f) {
    final theme = Theme.of(context);
    if (f == null || !f.included) {
      return Icon(Icons.remove_rounded,
          size: AppSizes.iconSm,
          color: context.semantic.textSecondary.withValues(alpha: .6),
          semanticLabel: SubscriptionStrings.notIncluded);
    }
    if (f.comingSoon) return const SoonTag();
    if (f.valueText.isNotEmpty) {
      return Text(f.valueText,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w700));
    }
    return Icon(Icons.check_circle_rounded,
        size: AppSizes.iconSm + 2,
        color: theme.colorScheme.primary,
        semanticLabel: SubscriptionStrings.included);
  }
}
