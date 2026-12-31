import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';

/// هل يُقفل البرنامجُ لأنّ الباقة لا تشمل نسخة ويندوز؟ نسخةُ الويب من هذا
/// المشروع لا تُقفل.
final windowsLockedProvider = Provider<bool>((ref) =>
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.windows &&
    ref.watch(planAccessProvider).denies(PlanKeys.windows));
