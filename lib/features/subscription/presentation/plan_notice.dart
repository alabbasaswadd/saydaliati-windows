import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/errors/exceptions.dart';
import 'package:saydaliati/core/errors/failure.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/pages/subscription_page.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/presentation/widgets/plan_hero_card.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';
import 'package:saydaliati/shared/widgets/buttons/app_button.dart';

/// يُستدعى أوّلَ كلِّ فعلٍ تحكمه الباقة. الزرُّ ظاهرٌ دائماً؛ وإن لم تشمله
/// الباقة عُرض التنويهُ وعاد `false`.
bool planAllows(BuildContext context, String key) {
  final access =
      ProviderScope.containerOf(context, listen: false).read(planAccessProvider);
  if (access.allows(key)) return true;
  unawaited(showPlanNotice(context, featureKey: key));
  return false;
}

/// كـ[planAllows] لإضافة مستخدم: يُنبَّه قبل ملء النموذج لا بعد رفضه.
bool planHasRoomForUser(BuildContext context, int activeUsers) {
  final access =
      ProviderScope.containerOf(context, listen: false).read(planAccessProvider);
  // اشتراكٌ انقضى (قيمٌ فارغة) لا حدَّ فيه يُقرأ — وليس «بلا حد».
  if (!access.allows(PlanKeys.accounts)) {
    unawaited(showPlanNotice(context, featureKey: PlanKeys.accounts));
    return false;
  }
  final limit = access.limit(PlanKeys.accounts);
  if (limit == null || activeUsers < limit) return true;
  unawaited(showPlanNotice(
    context,
    featureKey: PlanKeys.accounts,
    message: SubscriptionStrings.accountsFull(limit),
  ));
  return false;
}

/// رسالةُ الخادم إن كان الرفضُ لحدٍّ في الباقة، وإلّا `null`.
String? planRefusalOf(Object? error) => switch (error) {
      // بوجود المفتاح لا بترتيبه: `code` أوّلُ مفاتيح الردّ، والخادمُ قد
      // يقدّم EntitlementFeature عليه.
      BusinessFailure(:final code, :final errors, :final message)
          when code == 'Entitlement' || errors.containsKey('Entitlement') =>
        errors['Entitlement']?.firstOrNull ??
            message ??
            SubscriptionStrings.notInPlan,
      BusinessException(:final code, :final errors, :final message)
          when code == 'Entitlement' || errors.containsKey('Entitlement') =>
        errors['Entitlement']?.firstOrNull ??
            message ??
            SubscriptionStrings.notInPlan,
      _ => null,
    };

/// الميزةُ التي رفضها الخادم، ليُسمّيها التنويهُ وباقتَها. `null` من خادمٍ أقدم.
String? refusedFeatureOf(Object? error) => switch (error) {
      BusinessFailure(:final errors) ||
      BusinessException(:final errors) =>
        errors['EntitlementFeature']?.firstOrNull,
      _ => null,
    };

Future<void> showPlanNotice(
  BuildContext context, {
  String? featureKey,
  String? message,
}) =>
    showDialog<void>(
      context: context,
      builder: (dialog) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            child: PlanNotice(
              featureKey: featureKey,
              message: message,
              onLater: () => Navigator.of(dialog).pop(),
              onPlans: () {
                Navigator.of(dialog).pop();
                openPlans(context);
              },
            ),
          ),
        ),
      ),
    );

/// فوق الشاشة الحالية: الرجوعُ يعيد المستخدمَ إلى ما كان يفعله.
void openPlans(BuildContext context) {
  if (!context.mounted) return;
  unawaited(Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const SubscriptionPage()),
  ));
}

/// التنويهُ نفسه: في نافذةٍ عند الضغط، أو مكانَ محتوى شاشةٍ لا تشملها الباقة.
class PlanNotice extends ConsumerWidget {
  const PlanNotice({
    this.featureKey,
    this.message,
    this.onPlans,
    this.onLater,
    super.key,
  });

  final String? featureKey;

  /// يغلب النصَّ المكتوب للميزة — لرسالةٍ جاءت من الخادم.
  final String? message;
  final VoidCallback? onPlans;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final key = featureKey;
    final data = ref.watch(mySubscriptionProvider).value;
    final unlocks = key == null
        ? null
        : data?.plans
            .where((p) =>
                data.isUpgrade(p) && (p.feature(key)?.included ?? false))
            .firstOrNull;
    final look = PlanLook.of(unlocks == null ? 1 : data!.plans.indexOf(unlocks));

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: look.gradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.lock_outline_rounded,
                color: Colors.white, size: 30),
          ),
          AppSpacing.vLg,
          Text(
            SubscriptionStrings.featureTitle(key),
            textAlign: TextAlign.center,
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          AppSpacing.vSm,
          Text(
            message ?? SubscriptionStrings.featureMessage(key),
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(
                color: context.semantic.textSecondary, height: 1.7),
          ),
          if (unlocks != null) ...[
            AppSpacing.vMd,
            Text(
              SubscriptionStrings.unlockedBy(unlocks.name),
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
          AppSpacing.vLg,
          AppButton.primary(
            label: SubscriptionStrings.seePlans,
            icon: Icons.workspace_premium_outlined,
            onPressed: onPlans ?? () => openPlans(context),
          ),
          if (onLater != null) ...[
            AppSpacing.vSm,
            TextButton(
              onPressed: onLater,
              child: const Text(SubscriptionStrings.later),
            ),
          ],
        ],
      ),
    );
  }
}

/// [PlanNotice] في وسط شاشة.
class PlanNoticeView extends StatelessWidget {
  const PlanNoticeView({this.featureKey, this.message, super.key});

  final String? featureKey;
  final String? message;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: PlanNotice(featureKey: featureKey, message: message),
          ),
        ),
      );
}
