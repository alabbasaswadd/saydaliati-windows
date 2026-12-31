import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/subscription/presentation/widgets/plan_welcome_dialog.dart';
import 'package:saydaliati/features/subscription/subscription_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// آخرُ نافذةٍ عُرضت لهذا المستخدم. لا تُمحى عند الخروج: من عاد بالحساب نفسه
/// لا يراها ثانيةً.
String planWelcomeSeenPref(String userId) => 'plan_welcome_seen_$userId';

/// قيمُ الباقة عند آخر سؤال: ما دامت على حالها فلا تفعيلَ جديداً، ولا نداءَ
/// للخادم عند كل فتح.
String planWelcomeCheckedPref(String userId) => 'plan_welcome_checked_$userId';

bool _busy = false;

/// يعرض مزايا الباقة عند أوّل فتحٍ بعد تفعيلها، مرّةً واحدة. وأيُّ تعثّرٍ (بلا
/// اتصال، خادمٌ أقدم) صامتٌ ويُعاد عند الفتح التالي.
Future<void> maybeShowPlanWelcome(
  BuildContext context,
  WidgetRef ref, {
  bool Function()? canInterrupt,
}) async {
  if (_busy) return;
  _busy = true;
  try {
    final me = await ref
        .read(currentUserProvider.future)
        .timeout(const Duration(seconds: 10));
    final features = me['features'];
    if (features == null || !context.mounted) return;

    final userId = '${me['userId']}';
    final signature = jsonEncode(features);
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(planWelcomeCheckedPref(userId)) == signature) return;
    if (!context.mounted || !(canInterrupt?.call() ?? true)) return;

    // قراءةٌ طازجة، بمستمعٍ يُبقي المزوّدَ حيّاً حتى يكتمل النداء.
    ref.invalidate(mySubscriptionProvider);
    final keep = ref.listenManual(mySubscriptionProvider, (_, _) {});
    try {
      final data = await ref
          .read(mySubscriptionProvider.future)
          .timeout(const Duration(seconds: 15));
      final id = data.current.welcomeId;

      if (id != null && prefs.getString(planWelcomeSeenPref(userId)) != id) {
        if (!context.mounted || !(canInterrupt?.call() ?? true)) return;
        // تُحفظ بعد الإغلاق لا قبله: `null` تعني أن مسارها أُزيل ولم يرَها أحد.
        if (await showPlanWelcome(context, data) != true) return;
        await prefs.setString(planWelcomeSeenPref(userId), id);
      }
      await prefs.setString(planWelcomeCheckedPref(userId), signature);
    } finally {
      keep.close();
    }
  } on Object catch (e) {
    debugPrint('plan welcome skipped: $e');
  } finally {
    _busy = false;
  }
}

/// يُستدعى في `build` القشرة: تغيّرت قيمُ الباقة والتطبيقُ مفتوح.
void listenPlanWelcome(
  BuildContext context,
  WidgetRef ref, {
  required bool Function() canInterrupt,
}) {
  ref.listen(
    currentUserProvider.select((me) => jsonEncode(me.value?['features'])),
    (previous, next) {
      if (previous == null || previous == 'null' || next == 'null') return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        unawaited(maybeShowPlanWelcome(
          context,
          ref,
          canInterrupt: () =>
              (ModalRoute.of(context)?.isCurrent ?? true) && canInterrupt(),
        ));
      });
    },
  );
}
