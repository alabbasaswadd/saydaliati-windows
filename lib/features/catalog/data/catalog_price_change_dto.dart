import 'package:saydaliati/features/catalog/domain/catalog_price_change.dart';

/// Decodes the backend `CatalogPriceChangeDto` JSON into a
/// [CatalogPriceChange]. Manual (no code-gen), like [CatalogItemDto] beside it
/// — the shape is flat, and every field is coerced defensively so one missing
/// key never takes down a whole page of the log.
abstract final class CatalogPriceChangeDto {
  const CatalogPriceChangeDto._();

  static CatalogPriceChange fromJson(Map<String, dynamic> j) =>
      CatalogPriceChange(
        id: _s(j['id']),
        catalogItemId: _s(j['catalogItemId']),
        sakoCode: _s(j['sakoCode']),
        brandName: _s(j['brandName']),
        brandNameArabic: _s(j['brandNameArabic']),
        manufacturerName: _s(j['manufacturerName']),
        kind: _kind(j['changeType']),
        // Null is the meaning here, not a missing field: an added drug has no
        // old price, and coercing that to 0 would draw it as a drop to free.
        oldPrice: _dOrNull(j['oldPrice']),
        newPrice: _d(j['newPrice']),
        currency: (() {
          final c = _s(j['currency']).toUpperCase();
          return c.isEmpty ? 'SYP' : c;
        })(),
        changedOn: _date(j['changedOn']),
      );

  /// 1 = added, 2 = price changed. Anything else is read as a price change:
  /// the row still has two prices to show, so it degrades to the common case
  /// rather than to a drug that claims to be new.
  static CatalogPriceChangeKind _kind(Object? v) =>
      _i(v) == 1 ? CatalogPriceChangeKind.added : CatalogPriceChangeKind.priceChanged;

  /// The wire carries UTC; the app reads local. An unparseable stamp falls back
  /// to «now» so the row still sorts and renders instead of throwing.
  static DateTime _date(Object? v) =>
      DateTime.tryParse('$v')?.toLocal() ?? DateTime.now();

  static String _s(Object? v) => v == null ? '' : v.toString();
  static double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
  static double? _dOrNull(Object? v) =>
      v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
  static int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
}
