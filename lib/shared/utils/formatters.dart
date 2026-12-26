import 'package:intl/intl.dart';

/// Shared, reusable formatting helpers so numbers/money/dates look identical
/// everywhere. Uses Arabic (Syria) grouping but keeps Western digits for clarity
/// on receipts and reports.
abstract final class Formatters {
  const Formatters._();

  static final NumberFormat _decimal = NumberFormat('#,##0.##', 'en');
  static final NumberFormat _integer = NumberFormat('#,##0', 'en');

  /// `1234.5` → `1,234.5`. Drops a trailing `.0`.
  static String number(num value) => _decimal.format(value);

  /// `1234` → `1,234`.
  static String integer(num value) => _integer.format(value);

  /// A money amount with an optional currency symbol/code suffix:
  /// `money(1234.5, 'ل.س')` → `1,234.5 ل.س`.
  static String money(num value, [String? symbol]) {
    final n = _decimal.format(value);
    return symbol == null || symbol.isEmpty ? n : '$n $symbol';
  }

  /// A short quantity, dropping a redundant `.0` (3 not 3.0, but 1.5 stays).
  static String qty(num value) {
    final d = value.toDouble();
    return d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toString();
  }

  /// تاريخٌ قصير `yyyy-MM-dd` — صيغة تواريخ الصلاحية في كل الشاشات.
  ///
  /// لاتينيّ الأرقام ومرتَّبٌ من الأكبر إلى الأصغر: يُقارَن بالعين سطراً إلى
  /// سطر بلا قراءة، وهو ما تُفعَل به تواريخُ الدفعات أكثر من أي شيء آخر.
  static String date(DateTime value) => _date.format(value);

  static final DateFormat _date = DateFormat('yyyy-MM-dd');

  /// تاريخ صلاحية `MM/yyyy` — كما هو مطبوع على العلبة (`EXP 05/2027`).
  ///
  /// الصلاحية في كل البرنامج شهرٌ وسنة: العلبة لا تحمل يوماً، والدواء صالحٌ
  /// حتى نهاية الشهر المطبوع (يُخزَّن آخر يومٍ فيه، راجع `ExpiryMonth`).
  /// (مرآةُ `ExpiryMonth.format` — آخرُ الشهرِ يُعرض شهراً/سنة، ويومٌ
  /// اختير قصداً يظهر كاملاً: `15/05/2027`. التكرار مقصود: utils لا
  /// تستورد من features.)
  static String expiry(DateTime value) {
    final lastDay = DateTime(value.year, value.month + 1, 0).day;
    final my = '${value.month.toString().padLeft(2, '0')}/${value.year}';
    return value.day == lastDay
        ? my
        : '${value.day.toString().padLeft(2, '0')}/$my';
  }

  /// تاريخ الصلاحية كاملاً دائماً — يوم/شهر/سنة (`31/05/2027`) حتى لآخر
  /// الشهر. لفاتورة أول المدة: جردٌ يُقيَّد دفعةً دفعة، فيُرى فيه تاريخ كل
  /// دفعةٍ كما خُزِّن بلا اختصار.
  static String expiryFull(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';

  /// رقمٌ مُعدٌّ **للتحرير** — بلا فواصل آلاف.
  ///
  /// [number] للعرض لا للكتابة: فاصلة الآلاف تجعل `1000` تُكتب `1,000`، وهي
  /// صورةٌ لا يقرؤها `double.parse`. فحقلٌ يُملأ بـ[number] ثم يُحرَّر يُعيد
  /// `null` عند التحليل فتنهار القيمة إلى صفر بلا رسالة — وهو ما كان يُفقد
  /// خصماً من أربعة أرقام بمجرّد إعادة فتح حواره.
  static String editable(num value) => qty(value);

  /// يقرأ رقماً كتبه إنسان — متسامحاً مع ما تُنتجه لوحات المفاتيح العربية
  /// ومع ما يُلصَق من حقلٍ معروض.
  ///
  /// يعالج: الأرقام العربية الهندية (٠-٩ و۰-۹)، الفاصلة العشرية العربية
  /// (٫)، وفواصل الآلاف بأشكالها (`,` و`،` و`٬` والمسافة الرفيعة).
  /// والفراغُ أو ما لا يُقرأ = `null`، فيُفرَّق «لم يُكتب شيء» عن «كُتب صفر».
  static double? parse(String raw) {
    final buffer = StringBuffer();
    for (final rune in raw.trim().runes) {
      // ٠..٩ = U+0660..U+0669 · ۰..۹ = U+06F0..U+06F9
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.write(rune - 0x0660);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.write(rune - 0x06F0);
      } else if (rune == 0x066B) {
        buffer.write('.'); // الفاصلة العشرية العربية
      } else if (rune == 0x002C ||
          rune == 0x060C ||
          rune == 0x066C ||
          rune == 0x2009 ||
          rune == 0x0020) {
        continue; // فواصل آلاف ومسافات — تُطرح
      } else {
        buffer.write(String.fromCharCode(rune));
      }
    }
    final text = buffer.toString();
    return text.isEmpty ? null : double.tryParse(text);
  }
}
