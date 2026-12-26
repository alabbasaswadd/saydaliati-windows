import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;
import 'package:saydaliati/core/utils/app_date.dart';

/// ترجمة ماتيريال العربية نفسها، لكن **الشهر رقمٌ لا اسم** في كل منتقيات
/// التاريخ: «11/2026» بدل «نوفمبر 2026»، و«الخميس، 26/11» بدل «الخميس، 26
/// نوفمبر».
///
/// أسماء الأشهر المصرية (يناير…) غريبةٌ على صيدلية شامية، والشامية (كانون
/// الثاني…) لا يعرفها التقويم. والرقم يفهمه الجميع، ويطابق ما على علبة
/// الدواء (05/2027) وما يعرضه البرنامج في كل مكان (2026-11-26).
///
/// تُوضع قبل `GlobalMaterialLocalizations.delegate` في التطبيق، فتسري على
/// كل `showDatePicker` و`CalendarDatePicker` تلقائياً.
class AppMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const AppMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ar';

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    // يحمّل بيانات intl للتواريخ (ما يفعله المندوب الأصلي) قبل استعمالها.
    // تحميلُه متزامن (SynchronousFuture) فلا `await`: الانتظار يُضيّع إطاراً
    // تظهر فيه الشاشة فارغة عند الإقلاع.
    GlobalMaterialLocalizations.delegate.load(locale);
    const name = 'ar';
    return SynchronousFuture<MaterialLocalizations>(
      _ArNumericMonthLocalizations(
        fullYearFormat: intl.DateFormat.y(name),
        compactDateFormat: intl.DateFormat.yMd(name),
        shortDateFormat: intl.DateFormat.yMMMd(name),
        mediumDateFormat: intl.DateFormat.MMMEd(name),
        longDateFormat: intl.DateFormat.yMMMMEEEEd(name),
        yearMonthFormat: intl.DateFormat.yMMMM(name),
        shortMonthDayFormat: intl.DateFormat.MMMd(name),
        decimalFormat: intl.NumberFormat.decimalPattern(name),
        twoDigitZeroPaddedFormat: intl.NumberFormat('00', name),
      ),
    );
  }

  @override
  bool shouldReload(AppMaterialLocalizationsDelegate old) => false;
}

class _ArNumericMonthLocalizations extends MaterialLocalizationAr {
  const _ArNumericMonthLocalizations({
    required super.fullYearFormat,
    required super.compactDateFormat,
    required super.shortDateFormat,
    required super.mediumDateFormat,
    required super.longDateFormat,
    required super.yearMonthFormat,
    required super.shortMonthDayFormat,
    required super.decimalFormat,
    required super.twoDigitZeroPaddedFormat,
  });

  static String _pad2(int n) => n.toString().padLeft(2, '0');

  // بلا مسافاتٍ حول «/»: «11/2026» تبقى كتلةً رقمية واحدة في سطرٍ عربي فلا
  // ينقلب ترتيبها إلى «2026 / 11».

  /// عنوان التقويم فوق الأيام — `11/2026`.
  @override
  String formatMonthYear(DateTime date) => '${_pad2(date.month)}/${date.year}';

  /// شبكة السنوات — `2029` لا `٢٠٢٩`: كانت وحدها بالأرقام الهندية والأيام
  /// والأشهر بجوارها بالعربية (0-9)، فتبدو السنة من برنامجٍ آخر.
  @override
  String formatYear(DateTime date) => '${date.year}';

  /// ترويسة المنتقي الكبيرة — `الخميس، 26/11`.
  @override
  String formatMediumDate(DateTime date) =>
      '${AppDate.weekdayAr(date)}، ${date.day}/${date.month}';

  /// `26/11` — ترويسة منتقي الفترات.
  @override
  String formatShortMonthDay(DateTime date) => '${date.day}/${date.month}';

  /// `26/11/2026`.
  @override
  String formatShortDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year}';

  /// للقارئ الصوتي وما يعرض التاريخ كاملاً — `الخميس 2026-11-26`.
  @override
  String formatFullDate(DateTime date) =>
      '${AppDate.weekdayAr(date)} ${AppDate.ymd(date)}';
}
