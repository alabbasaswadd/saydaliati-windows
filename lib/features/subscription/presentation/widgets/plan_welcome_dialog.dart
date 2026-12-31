import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/presentation/widgets/plan_hero_card.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';

/// يعود `true` حين يُغلقها المستخدم، و`null` إن أُزيل مسارُها قبل ذلك.
Future<bool?> showPlanWelcome(BuildContext context, MySubscription data) =>
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PlanWelcomeDialog(data: data),
    );

/// «هذه مزايا باقتك»: ترحيبٌ، ثم المزايا ثلاثاً ثلاثاً بشرحها، ثم البقية. ما
/// تزيده الباقةُ على الأساسية أوّلاً — فهو الجديدُ على الصيدلي.
class PlanWelcomeDialog extends StatefulWidget {
  const PlanWelcomeDialog({required this.data, super.key});

  final MySubscription data;

  static const int perPage = 3;

  @override
  State<PlanWelcomeDialog> createState() => _PlanWelcomeDialogState();
}

class _PlanWelcomeDialogState extends State<PlanWelcomeDialog> {
  final _pages = PageController();
  int _index = 0;

  late final CurrentPlan _plan = widget.data.current;
  late final List<List<PlanFeature>> _groups;
  late final List<PlanFeature> _also;
  late final List<PlanFeature> _soon;

  @override
  void initState() {
    super.initState();
    final included = _plan.features.where((f) => f.included);
    final ready = included.where((f) => !f.comingSoon).toList();
    final base = widget.data.plans.firstOrNull;

    bool isNew(PlanFeature f) {
      final b = base?.feature(f.key);
      return b == null || !b.included || b.valueText != f.valueText;
    }

    final added = ready.where(isNew).toList();
    _groups = [
      for (var i = 0; i < added.length; i += PlanWelcomeDialog.perPage)
        added.sublist(i, math.min(i + PlanWelcomeDialog.perPage, added.length)),
    ];
    _also = ready.where((f) => !isNew(f)).toList();
    _soon = included.where((f) => f.comingSoon).toList();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop(true);

  void _go(int page) => _pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );

  @override
  Widget build(BuildContext context) {
    final look = PlanLook.of(widget.data.currentIndex);
    final size = MediaQuery.sizeOf(context);
    final pages = [
      _Intro(plan: _plan, look: look),
      for (final group in _groups)
        _FeaturesPage(plan: _plan, features: group, look: look),
      if (_also.isNotEmpty || _soon.isNotEmpty) _RestPage(also: _also, soon: _soon),
    ];
    final last = _index == pages.length - 1;

    // زرُّ الرجوع إغلاقٌ مقصود كزرّ التخطّي.
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Dialog(
        insetPadding: const EdgeInsets.all(AppSpacing.lg),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 480,
          height: math.min(600, size.height * .86),
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: pages,
                ),
              ),
              _Dots(count: pages.length, index: _index),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // مرنان: خطٌّ مكبَّر على شاشةٍ ضيّقة يلتفّ ولا يفيض.
                    Flexible(
                      child: TextButton(
                        onPressed: _index == 0 ? _close : () => _go(_index - 1),
                        child: Text(_index == 0
                            ? SubscriptionStrings.welcomeSkip
                            : SubscriptionStrings.welcomeBack),
                      ),
                    ),
                    Flexible(
                      child: FilledButton(
                      onPressed: last ? _close : () => _go(_index + 1),
                      style:
                          FilledButton.styleFrom(minimumSize: const Size(140, 46)),
                      child: Text(last
                          ? SubscriptionStrings.welcomeDone
                          : _index == 0
                              ? SubscriptionStrings.welcomeStart
                              : SubscriptionStrings.welcomeNext),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.plan, required this.look});

  final CurrentPlan plan;
  final PlanLook look;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ends = plan.endsOn;
    final facts = [
      if (plan.isGift) SubscriptionStrings.gift,
      if (ends != null) SubscriptionStrings.endsOn(ends),
    ].join(' · ');

    return DecoratedBox(
      decoration: BoxDecoration(gradient: look.gradient),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Icon(look.icon, color: Colors.white, size: 52),
              ),
              AppSpacing.vXl,
              Text(
                SubscriptionStrings.welcomeTitle(plan.name),
                textAlign: TextAlign.center,
                style: text.headlineSmall?.copyWith(
                    color: Colors.white, fontWeight: FontWeight.w800),
              ),
              if (facts.isNotEmpty) ...[
                AppSpacing.vSm,
                Text(
                  facts,
                  textAlign: TextAlign.center,
                  style: text.titleSmall?.copyWith(color: Colors.white),
                ),
              ],
              AppSpacing.vLg,
              Text(
                SubscriptionStrings.welcomeIntro,
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(
                    color: Colors.white.withValues(alpha: .9), height: 1.7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturesPage extends StatelessWidget {
  const _FeaturesPage({
    required this.plan,
    required this.features,
    required this.look,
  });

  final CurrentPlan plan;
  final List<PlanFeature> features;
  final PlanLook look;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          _Heading(SubscriptionStrings.welcomeFeatures(plan.name)),
          for (final f in features) ...[
            AppSpacing.vLg,
            _FeatureCard(feature: f, look: look),
          ],
        ],
      );
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.feature, required this.look});

  final PlanFeature feature;
  final PlanLook look;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final s = context.semantic;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: s.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: look.gradient,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(_iconOf(feature.key), color: Colors.white, size: 26),
          ),
          AppSpacing.hMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(feature.name,
                    style:
                        text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                if (feature.valueText.isNotEmpty)
                  Text(
                    feature.valueText,
                    style: text.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700),
                  ),
                if (feature.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    feature.description,
                    style: text.bodyMedium
                        ?.copyWith(color: s.textSecondary, height: 1.6),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RestPage extends StatelessWidget {
  const _RestPage({required this.also, required this.soon});

  final List<PlanFeature> also;
  final List<PlanFeature> soon;

  @override
  Widget build(BuildContext context) {
    final s = context.semantic;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        if (also.isNotEmpty) ...[
          const _Heading(SubscriptionStrings.welcomeAlsoTitle),
          for (final f in also)
            _Line(
              icon: Icons.check_circle_rounded,
              color: Theme.of(context).colorScheme.primary,
              feature: f,
            ),
        ],
        if (soon.isNotEmpty) ...[
          if (also.isNotEmpty) AppSpacing.vXl,
          const _Heading(SubscriptionStrings.welcomeSoonTitle),
          for (final f in soon)
            _Line(
              icon: Icons.schedule_rounded,
              color: s.textSecondary,
              feature: f,
            ),
        ],
        AppSpacing.vXl,
        Text(
          SubscriptionStrings.welcomeWhere,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: s.textSecondary),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.color, required this.feature});

  final IconData icon;
  final Color color;
  final PlanFeature feature;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          AppSpacing.hMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(feature.name,
                    style:
                        text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                if (feature.description.isNotEmpty)
                  Text(
                    feature.description,
                    style: text.bodySmall?.copyWith(
                        color: context.semantic.textSecondary, height: 1.6),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
        label,
        style: Theme.of(context)
            .textTheme
            .titleLarge
            ?.copyWith(fontWeight: FontWeight.w800),
      );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == index ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == index ? color : color.withValues(alpha: .25),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
        ],
      ),
    );
  }
}

/// ميزةٌ تُضاف من اللوحة لا يعرفها التطبيقُ تأخذ أيقونةً عامّة.
IconData _iconOf(String key) => switch (key) {
      PlanKeys.windows => Icons.desktop_windows_rounded,
      PlanKeys.accounts => Icons.group_rounded,
      PlanKeys.export => Icons.picture_as_pdf_rounded,
      PlanKeys.netPrices => Icons.sell_rounded,
      PlanKeys.accountStatement => Icons.receipt_long_rounded,
      PlanKeys.salesAlerts => Icons.notifications_active_rounded,
      PlanKeys.advisorChat => Icons.forum_rounded,
      PlanKeys.analyzers => Icons.inventory_2_rounded,
      'ai.accounting' => Icons.query_stats_rounded,
      'sync.live' => Icons.sync_rounded,
      'reports.archive.months' => Icons.history_rounded,
      'support.tier' => Icons.support_agent_rounded,
      _ => Icons.star_rounded,
    };
