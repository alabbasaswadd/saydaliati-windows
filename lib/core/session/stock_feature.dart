import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مفتاح آخر قيمة معلومة لعلم المخزون (stockEnabled) في SharedPreferences —
/// تُقرأ قبل وصول `/Auth/me` في الإقلاع كي لا يومض الشريط الجانبي كاملاً
/// ثم يُقلَّم أمام العين، وتُمحى عند تسجيل الخروج.
const String kStockEnabledPref = 'stock_enabled';

final _storedStockEnabledProvider = FutureProvider<bool>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(kStockEnabledPref) ?? true;
});

/// مصدر الحقيقة الوحيد لعلم المخزون/المبيعات (stockEnabled) في الديسكتوب.
///
/// عندما يكون false يصبح التطبيق «مرجع أدوية»: البحث والأسعار والبدائل
/// والكاتلوج تبقى، وكل ما هو مالي/مخزوني (بيع، شراء، كميات، ذمم، تقارير…)
/// يُخفى — والخادم يرفضه أصلاً بـ 403. مُشتقّ من [currentUserProvider]
/// (`/Auth/me` يحمل العلم) فيتبدّل حيّاً مع كل تحديث للهوية؛ وقبل وصوله
/// يُقرأ آخرُ ما حُفظ، وإلا فمفعّل — شاشات الدخول لا تُحجب.
final stockFeatureEnabledProvider = Provider<bool>((ref) {
  final v =
      ref.watch(currentUserProvider.select((a) => a.value?['stockEnabled']));
  if (v is bool) {
    // آخر قيمة من الخادم تُحفظ للإقلاع التالي — خارج دورة البناء.
    Future.microtask(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kStockEnabledPref, v);
    });
    return v;
  }
  return ref.watch(_storedStockEnabledProvider).value ?? true;
});
