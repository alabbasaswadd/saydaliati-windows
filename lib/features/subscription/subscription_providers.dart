import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/errors/failure_mapper.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';
import 'package:saydaliati/core/providers/core_providers.dart';
import 'package:saydaliati/features/subscription/subscription_models.dart';

/// باقةُ الصيدلية واستهلاكُها والباقاتُ المعروضة — `GET /Subscription`.
///
/// بلا إعادة محاولةٍ تلقائية: الشاشةُ تعرض الخطأ ومعه زرُّ الإعادة، وخادمٌ لا
/// يعرف المسار بعد لا يفيده التكرار.
final mySubscriptionProvider = FutureProvider.autoDispose<MySubscription>(
  (ref) async {
    try {
      final data = await ref.watch(apiClientProvider).get(ApiEndpoints.subscription);
      return MySubscription.fromJson((data as Map).cast<String, dynamic>());
    } on Object catch (e) {
      throw mapExceptionToFailure(e);
    }
  },
  retry: (_, _) => null,
);

/// أدنى باقةٍ أعلى من الحالية تشمل الميزة، ومرتبتُها بين الباقات. `null` بلا
/// اتصالٍ أو حين لا تشملها باقةٌ معروضة.
final unlockingPlanProvider = Provider.autoDispose
    .family<({Plan plan, int rank})?, String>((ref, key) {
  final data = ref.watch(mySubscriptionProvider).value;
  if (data == null) return null;
  final plan = data.plans
      .where((p) => data.isUpgrade(p) && (p.feature(key)?.included ?? false))
      .firstOrNull;
  return plan == null ? null : (plan: plan, rank: data.plans.indexOf(plan));
});
