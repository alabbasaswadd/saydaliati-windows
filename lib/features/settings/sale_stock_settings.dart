import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_constants.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';

/// إعدادا البيع والمخزون المنقولان عن الموبايل (كانا من فجوات التكافؤ):
/// مزوّدان يدويان (لا codegen) فوق نفس مستودع الإعدادات — القيمتان على
/// الخادم فيسري تغييرُهما على كل الأجهزة.

/// الحدّ الافتراضي حين لا إعداد أو تعذّرت القراءة — نفس افتراض الموبايل،
/// وقيمةُ POS المثبَّتة يدوياً سابقاً.
const int kDefaultLowStockThreshold = 10;

/// حدُّ المخزون المنخفض: عنده أو دونه يُعلَّم الدواء «منخفضاً» في الكروت
/// والقوائم. كان الديسكتوب يثبّته 10 يدوياً (pos_theme) بلا إعدادٍ ولا شارة.
final lowStockThresholdProvider = FutureProvider<int>((ref) async {
  final result = await ref
      .watch(settingsRepositoryProvider)
      .getValue(AppConstants.lowStockThresholdKey);
  return result.fold(
    (value) =>
        int.tryParse(value?.trim() ?? '') ?? kDefaultLowStockThreshold,
    (_) => kDefaultLowStockThreshold,
  );
});

/// تنبيهات مبيعات مساعد الصيدلي — مُطفأة افتراضياً وعند تعذّر القراءة:
/// إشعارٌ لم يُطلَب أسوأ من إشعارٍ تأخّر، فالصامت هو الحالة الآمنة.
final assistantSalesAlertsProvider = FutureProvider<bool>((ref) async {
  final result = await ref
      .watch(settingsRepositoryProvider)
      .getValue(AppConstants.assistantSalesAlertsKey);
  return result.fold(
    (value) => value?.trim().toLowerCase() == 'true',
    (_) => false,
  );
});
