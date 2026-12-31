import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// آخرُ قيمٍ معلومة للباقة، للعمل بلا اتصال. تُمحى عند تسجيل الخروج.
const String kPlanFeaturesPref = 'plan_features';

/// مفاتيحُ المزايا كما في الخادم (`FeatureKeys`). يُسأل عن المفتاح لا عن اسم
/// الباقة: الباقاتُ تُعدَّل من لوحة الإدارة بلا تحديثٍ للتطبيق.
abstract final class PlanKeys {
  const PlanKeys._();

  static const String accounts = 'accounts.max';
  static const String export = 'export.files';
  static const String salesAlerts = 'notify.push.sales';
  static const String advisorChat = 'ai.ask.weekly';
  static const String analyzers = 'ai.inventory';
  static const String accounting = 'ai.accounting';
  static const String windows = 'client.windows';
  static const String netPrices = 'catalog.net-price';
  static const String eventLog = 'events.log';
  static const String accountStatement = 'accounts.statement';
}

/// ما تسمح به باقةُ الصيدلية. لا يُخفي شيئاً من الواجهة: يقرّر متى يُعرض
/// تنويهُ الباقة بدل تنفيذ الفعل.
class PlanAccess {
  const PlanAccess(this._values);

  /// لم تصل القيمُ بعد، أو خادمٌ لا يرسلها: لا يُقفل شيءٌ عن مشترك، والخادمُ
  /// يرفض ما ليس في الباقة على أي حال.
  static const PlanAccess unknown = PlanAccess(null);

  final Map<String, dynamic>? _values;

  bool get isKnown => _values != null;

  bool allows(String key) {
    final values = _values;
    if (values == null) return true;
    return switch (values[key]) {
      final bool on => on,
      final num limit => limit > 0,
      // `null` صريحة = بلا حد؛ والمفتاحُ الغائب ليس في الباقة.
      null => values.containsKey(key),
      _ => true,
    };
  }

  /// منعٌ صريح لميزةٍ كانت للجميع ثم دخلت الباقات. بخلاف [allows]: خادمٌ لا
  /// يعرف المفتاحَ بعد لا يُقفل ما كان متاحاً. والقيمُ الفارغة اشتراكٌ انقضى.
  bool denies(String key) {
    final values = _values;
    return values != null && (values.isEmpty || values[key] == false);
  }

  /// `null` = بلا حد أو غير معلوم.
  int? limit(String key) => switch (_values?[key]) {
        final num limit => limit.toInt(),
        _ => null,
      };
}

/// تُبطَل عند الخروج كي لا يرث الحسابُ التالي باقةَ سابقه.
final storedPlanFeaturesProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final raw = (await SharedPreferences.getInstance()).getString(kPlanFeaturesPref);
  return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
});

final planAccessProvider = Provider<PlanAccess>((ref) {
  final me = ref.watch(currentUserProvider).value;
  if (me == null) return PlanAccess(ref.watch(storedPlanFeaturesProvider).value);
  if (me['features'] case final Map<dynamic, dynamic> features) {
    final values = features.cast<String, dynamic>();
    Future.microtask(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kPlanFeaturesPref, jsonEncode(values));
    });
    return PlanAccess(values);
  }
  return PlanAccess.unknown;
});
