import 'package:flutter/services.dart';

/// دقّةُ المبالغ بحسب العملة.
///
/// **الليرةُ لا تُكسَر، والدولارُ منزلتان.** ليس في السوق نصفُ ليرة، فكسورُها
/// في الفاتورة رقمٌ لا يُدفع ولا يُستلَم — يُضخّم المجموعَ بقروشٍ وهمية
/// ويُفسد تقريبَ الباقي. والدولارُ على العكس: سنتُه عملةٌ تُدفع، فحذفُه خسارةٌ
/// حقيقية.
///
/// والقاعدةُ بالكود لا بالرمز: الرمزُ يُترجَم ويُكتب بأشكال («ل.س»، «SYP»،
/// «$»)، والكودُ ثابتٌ معياريّ.
abstract final class MoneyPrecision {
  const MoneyPrecision._();

  /// عملاتٌ لا كسورَ لها في التداول.
  ///
  /// الليرةُ السورية واللبنانية والدينارُ العراقيّ والريالُ اليمنيّ والتومان:
  /// أصغرُ ما يُتداول منها وحدةٌ صحيحة.
  static const Set<String> _wholeOnly = {
    'SYP',
    'LBP',
    'IQD',
    'YER',
    'IRR',
    'JPY',
  };

  /// كم منزلةً عشرية تقبلها هذه العملة؟
  static int decimalsFor(String? code) {
    final c = (code ?? '').trim().toUpperCase();
    if (c.isEmpty) return 2;
    return _wholeOnly.contains(c) ? 0 : 2;
  }

  /// يُقرّب مبلغاً إلى دقّة عملته — **عند الحساب لا عند العرض وحده**.
  ///
  /// عرضٌ يُقرّب ومجموعٌ لا يُقرّب يُنتج فاتورةً أسطرُها لا تُجمَع إلى
  /// إجماليها: ثلاثةُ أسطرٍ تُعرض ٣٣ وإجماليٌّ يقول ١٠٠ — والصيدليُّ يُراجع
  /// حسابه مرّةً بعد مرّة.
  static double round(num value, String? code) {
    final decimals = decimalsFor(code);
    if (decimals == 0) return value.roundToDouble();
    const factor = 100.0;
    return (value * factor).roundToDouble() / factor;
  }

  /// مرشّحاتُ إدخالٍ لحقلِ مبلغٍ بهذه العملة: تمنع الفاصلة العشرية أصلاً حين
  /// لا تقبلها العملة، وتحدّ المنازلَ بمنزلتين حين تقبلها.
  ///
  /// المنعُ عند الكتابة لا عند الحفظ: حقلٌ يقبل «1.5» ثمّ يحفظها «2» يجعل
  /// المستخدم يرى رقماً غير الذي كتب بلا تفسير.
  static List<TextInputFormatter> inputFormatters(String? code) {
    final decimals = decimalsFor(code);
    return [
      FilteringTextInputFormatter.allow(
        decimals == 0 ? RegExp(r'[0-9]') : RegExp(r'[0-9.]'),
      ),
      if (decimals > 0) _DecimalLimiter(decimals),
    ];
  }
}

/// يمنع أكثرَ من فاصلةٍ عشرية واحدة، وأكثرَ من [decimals] منزلةً بعدها.
class _DecimalLimiter extends TextInputFormatter {
  const _DecimalLimiter(this.decimals);

  final int decimals;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue next,
  ) {
    final text = next.text;
    if (text.isEmpty) return next;
    final dots = '.'.allMatches(text).length;
    if (dots > 1) return old;
    final dot = text.indexOf('.');
    if (dot >= 0 && text.length - dot - 1 > decimals) return old;
    return next;
  }
}
