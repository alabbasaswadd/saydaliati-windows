import 'package:saydaliati/core/constants/currency_symbols.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';

/// What the national bulletin did to a drug.
enum CatalogPriceChangeKind {
  /// A drug that was not in the catalog before this sync. It has no old price.
  added,

  /// A drug already in the catalog whose public price moved.
  priceChanged,
}

/// One line in the catalog's price-change log (سجل تغيّرات الأسعار): a drug
/// whose price moved, or one that entered the bulletin, with when it happened.
///
/// The backend keeps only the last month — older lines are deleted by a daily
/// job — so this log is always "what changed recently", never an archive. A
/// screen reading it does not have to date-bound its own request to stay small.
///
/// The fields are a **snapshot taken at the moment of the change**, not a live
/// read of the drug: the name here is the name the bulletin carried that day.
/// That is why the row shows them as sent instead of resolving [catalogItemId]
/// against the local mirror — a drug renamed since would otherwise rewrite its
/// own history.
class CatalogPriceChange {
  const CatalogPriceChange({
    required this.id,
    required this.catalogItemId,
    required this.sakoCode,
    required this.brandName,
    required this.brandNameArabic,
    required this.manufacturerName,
    required this.kind,
    required this.oldPrice,
    required this.newPrice,
    required this.currency,
    required this.changedOn,
  });

  final String id;

  /// The drug's id in the catalog — what the row opens.
  final String catalogItemId;

  final String sakoCode;
  final String brandName;
  final String brandNameArabic;
  final String manufacturerName;

  final CatalogPriceChangeKind kind;

  /// سعر العموم قبل التغيير. Null for an [CatalogPriceChangeKind.added] drug,
  /// which had no price here before.
  final double? oldPrice;

  /// سعر العموم بعده.
  final double newPrice;

  /// Currency code of BOTH prices (SYP / USD / …).
  final String currency;

  /// When the bulletin was priced (UTC on the wire; held local for display).
  final DateTime changedOn;

  String get currencySymbol => currencySymbolOf(currency);

  bool get isAdded => kind == CatalogPriceChangeKind.added;

  /// How much the price moved, or null when there is nothing to move from.
  ///
  /// Computed rather than read off the wire: the server sends it too, but a
  /// figure derived from the two prices on screen can never disagree with
  /// them, and a difference that contradicts the prices beside it is worse
  /// than no difference at all.
  double? get difference {
    final old = oldPrice;
    return old == null ? null : newPrice - old;
  }

  /// The move as a percentage of the old price, or null when it cannot be
  /// expressed as one — a new drug, or an old price of zero (every move from
  /// zero is infinite, which says nothing).
  double? get changePercent {
    final old = oldPrice;
    if (old == null || old == 0) return null;
    return (newPrice - old) / old * 100;
  }

  bool get rose => (difference ?? 0) > 0;
  bool get fell => (difference ?? 0) < 0;

  /// Same preference order as [CatalogItem.displayName], so a drug reads the
  /// same here as it does everywhere else in the app.
  String get displayName {
    final names = [brandName.trim(), brandNameArabic.trim()]
        .where((n) => n.isNotEmpty)
        .toList();
    return names.where(CatalogItem.startsArabic).firstOrNull ??
        names.firstOrNull ??
        sakoCode;
  }
}
