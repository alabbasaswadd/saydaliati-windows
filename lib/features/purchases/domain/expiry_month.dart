/// تاريخ انتهاءٍ يُكتَب شهراً وسنة — كما هو مطبوع على العلبة: `EXP 05/2027`.
///
/// العلبة لا تحمل يوماً، وإجبار الصيدلاني على اختيار يومٍ من تقويم يُبطئ
/// الجرد بلا فائدة. والعُرف الصيدلاني أن الدواء صالحٌ حتى **نهاية** الشهر
/// المطبوع، فيُخزَّن آخر يومٍ فيه: لو خُزِّن أوّله لظهر الدواء منتهياً قبل
/// أوانه بشهرٍ كامل، ولأُخرِج من البيع وهو صالح.
abstract final class ExpiryMonth {
  const ExpiryMonth._();

  /// آخر يوم في الشهر [month] من السنة [year].
  ///
  /// `DateTime(y, m + 1, 0)` = اليوم صفر من الشهر التالي = آخر يوم في [month]،
  /// ويصحّ لشباط في السنة الكبيسة ولكانون الأول (الشهر ١٣ يلتفّ إلى السنة
  /// التالية).
  static DateTime endOf(int year, int month) => DateTime(year, month + 1, 0);

  /// يقرأ ما يكتبه الإنسان: `5/27`، `05/2027`، `5-2027`، `0527`، `052027`،
  /// `5.27`، `5 27`، وبالأرقام العربية الهندية أيضاً (`٠٥/٢٠٢٧`).
  ///
  /// السنة بخانتين تُقرأ في القرن الحالي (`27` ← `2027`): لا دواء على الرفّ
  /// ينتهي في ١٩٢٧. ويعيد `null` لكل ما لا يُقرأ بلا لبس — شهرٌ خارج ١..١٢،
  /// سنةٌ خارج ٢٠٠٠..٢٠٩٩، أو صيغةٌ غامضة — فيُعلَّم الحقل خطأً بدل تخمينٍ
  /// يُخزَّن تاريخاً لم يقصده أحد.
  static DateTime? parse(String raw) {
    final text = _westernDigits(raw.trim());
    if (text.isEmpty) return null;

    int? month;
    int? year;

    final parts = text
        .split(RegExp(r'[\s/\\\-.]+'))
        .where((p) => p.isNotEmpty)
        .toList();

    if (parts.length == 2) {
      month = int.tryParse(parts[0]);
      year = int.tryParse(parts[1]);
      if (parts[1].length != 2 && parts[1].length != 4) return null;
      if (parts[0].length > 2) return null;
    } else if (parts.length == 1 && RegExp(r'^\d+$').hasMatch(text)) {
      // أرقامٌ متّصلة: الشهر خانتان دائماً، والباقي سنة.
      if (text.length != 4 && text.length != 6) return null;
      month = int.tryParse(text.substring(0, 2));
      year = int.tryParse(text.substring(2));
    } else {
      return null;
    }

    if (month == null || year == null) return null;
    if (year < 100) year += 2000;
    if (month < 1 || month > 12) return null;
    if (year < 2000 || year > 2099) return null;
    return endOf(year, month);
  }

  /// العرض بالصيغة نفسها التي تُكتَب بها: `05/2027`.
  static String format(DateTime date) =>
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  static String _westernDigits(String value) {
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.write(rune - 0x0660);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.write(rune - 0x06F0);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }
}
