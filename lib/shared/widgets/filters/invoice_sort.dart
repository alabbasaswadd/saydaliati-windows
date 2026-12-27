import 'package:saydaliati/core/constants/app_strings.dart';

/// كيف تُرتَّب قوائم الفواتير.
///
/// الافتراضي [date] — ترتيبُ الأحداث لا ترتيبُ الإدخال، وهو ما يفرضه الخادم
/// أصلاً. ويُتاح [number] لأنّ الرقمَ قد لا يُساير التاريخ: يُمنح لحظةَ
/// الإنشاء بينما التاريخ يختاره المستخدم، ففاتورةٌ رقمها ١ أُدخلت اليوم
/// بتاريخٍ قديم تقع بين ٦ و٣ — وهو ما يبدو «عشوائياً» وليس كذلك.
enum InvoiceSort { date, number }

extension InvoiceSortX on InvoiceSort {
  String get label => switch (this) {
        InvoiceSort.date => AppStrings.sortByDate,
        InvoiceSort.number => AppStrings.sortByNumber,
      };
}
