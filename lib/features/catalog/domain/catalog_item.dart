/// A single entry in the **global medicine catalog** (الكاتلوغ العام) — the
/// nationwide, read-only drug reference (~22.5k items). It is NOT the pharmacy's
/// own medicine; the pharmacist can only read it (and copy an item into their
/// own stock). Keyed by the stable source code [sakoCode].
class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.sakoCode,
    required this.genericName,
    required this.brandName,
    required this.brandNameArabic,
    required this.foreignName,
    required this.strength,
    required this.barcode,
    required this.dosageForm,
    required this.manufacturerName,
    required this.description,
    required this.note,
    required this.usage,
    required this.dosage,
    required this.pricePublic,
    required this.currency,
    this.netPrice = 0,
    this.netPriceLocked = false,
  });

  final String id;
  final String sakoCode;
  final String genericName; // التركيب / الاسم العلمي
  final String brandName; // الاسم (عربي)
  final String brandNameArabic;
  final String foreignName; // الاسم الإنجليزي
  final double strength;
  final String barcode;
  final int dosageForm;
  final String manufacturerName; // الشركة
  final String description;
  final String note; // العبوة
  final String usage; // الاستخدام
  final String dosage; // الجرعة
  final double pricePublic;
  final String currency; // عملة السعر: SYP (ل.س) أو USD ($)

  /// سعر النت (هو نفسه سعر الصيدلاني) بعملة [currency]. صفر ⇒ غير معروف، أو محجوبٌ عن الباقة ([netPriceLocked]).
  final double netPrice;

  /// للصنف سعرُ نتٍ حجبه الخادمُ لأنّ الباقة لا تشمله.
  final bool netPriceLocked;

  /// رمز عملة السعر للعرض.
  String get currencySymbol => currency.toUpperCase() == 'USD' ? '\$' : 'ل.س';

  /// الاسمُ المعروض: العربيّ أوّلاً من أيّ حقلٍ جاء، ثم التجاري فالأجنبي فالعلمي.
  String get displayName {
    final names = [brandName, brandNameArabic, foreignName, genericName]
        .map((n) => n.trim())
        .where((n) => n.isNotEmpty);
    return names.take(2).where(startsArabic).firstOrNull ??
        names.firstOrNull ??
        '';
  }

  static bool startsArabic(String s) => RegExp('^[\u0621-\u064A]').hasMatch(s);

  /// ترتيبُ العرض: ما له سعرُ نت أوّلاً، ثم العربيّ، ثم الاسم — كترتيب
  /// الخادم وتصفّح المرآة المحلية.
  static int byRank(CatalogItem a, CatalogItem b) {
    int rank(CatalogItem i) =>
        (i.netPrice > 0 ? 0 : 2) + (startsArabic(i.displayName) ? 0 : 1);
    final byGroup = rank(a).compareTo(rank(b));
    return byGroup != 0 ? byGroup : a.displayName.compareTo(b.displayName);
  }
}

/// A manufacturer (الشركة) with its catalog item count — for grouping.
class CatalogManufacturer {
  const CatalogManufacturer({required this.name, required this.count});
  final String name;
  final int count;
}
