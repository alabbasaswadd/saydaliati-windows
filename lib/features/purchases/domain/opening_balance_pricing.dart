/// The cost a line opens at when there is no cost history to copy from,
/// derived from the catalog price.
///
/// An opening-balance invoice records stock the pharmacy already holds, so
/// there is no supplier bill to copy a cost from — the pharmacist would
/// otherwise key one in for every line. The catalog's selling price is the one
/// figure that is always known, and the pharmacy's margin off it is a known
/// regional constant: wider in إدلب than elsewhere.
///
/// A regular purchase invoice line for a medicine never bought before
/// (`purchaseCost == 0`) has the same problem — no prior cost to suggest —
/// so it falls back to the same catalog-derived estimate.
///
/// This is a *suggestion*. The field stays editable, and the real invoice cost
/// is whatever the pharmacist says it is.
abstract final class OpeningBalancePricing {
  const OpeningBalancePricing._();

  /// Idlib buys further below list than the rest of the country.
  static const double idlibDiscount = 0.26;

  /// Everywhere else.
  static const double defaultDiscount = 0.18;

  /// The fraction taken off the catalog price for [governorate].
  ///
  /// An unknown or not-yet-loaded governorate gets the national rate rather
  /// than no discount at all: the national rate is right for fourteen of the
  /// fifteen governorates, and a suggestion of zero would read as "the catalog
  /// price is your cost", which is never true.
  ///
  /// نسخة ويندوز تمرّ من هنا بمحافظةٍ فارغة دائماً: لا مزوِّد ملفٍّ شخصي فيها
  /// بعد (`Auth/me` يُقرأ للجلسة لا للمحافظة)، فتأخذ النسبة الوطنية. والكلفة
  /// تبقى قابلة للتعديل في فاتورة أول المدة، فالفرق يُصحَّح حيث يُرى.
  static double discountFor(String governorate) =>
      isIdlib(governorate) ? idlibDiscount : defaultDiscount;

  /// The suggested cost for one unit priced at [catalogPrice].
  ///
  /// A missing or non-positive catalog price suggests nothing — zero — because
  /// a percentage off an unknown price is still unknown.
  static double suggestedCost(double catalogPrice, String governorate) {
    if (catalogPrice <= 0) return 0;
    return catalogPrice * (1 - discountFor(governorate));
  }

  /// Whether [governorate] names Idlib.
  ///
  /// Compared on a normalised form because the value is free text from the
  /// server: the alef it starts with is written إ, أ, آ or ا depending on who
  /// typed it, and an exact match would quietly drop a quarter of the discount
  /// on a spelling difference.
  static bool isIdlib(String governorate) => _normalise(governorate) == 'ادلب';

  static String _normalise(String value) {
    final buffer = StringBuffer();
    for (final rune in value.trim().runes) {
      final ch = String.fromCharCode(rune);
      // Alef family → bare alef; drop tatweel, diacritics and whitespace.
      if ('أإآٱ'.contains(ch)) {
        buffer.write('ا');
      } else if (ch == 'ـ' || ch.trim().isEmpty) {
        continue;
      } else if (rune >= 0x064B && rune <= 0x0652) {
        continue;
      } else {
        buffer.write(ch);
      }
    }
    return buffer.toString();
  }
}
