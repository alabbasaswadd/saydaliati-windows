import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';

class StockRemoteDataSource {
  const StockRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<Map<String, dynamic>>> list({int? limit, int? offset}) async {
    final data = await _api.get(
      ApiEndpoints.stocks,
      queryParameters: {'limit': limit ?? 100, 'offset': offset ?? 0},
    );
    final list = (data as List?) ?? const [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  /// القائمة كاملةً، صفحةً صفحة.
  ///
  /// كان الجلب صفحةً واحدة بسقفٍ ثابت: ما فاق السقفَ يضيع بصمت — لا يظهر
  /// في البحث ويمحو replaceAll به كاشًا أكمل منه. السقف العلوي حارسُ
  /// حلقةٍ لا سياسة (أ8 في تدقيق 2026-12-24).
  Future<List<Map<String, dynamic>>> listAll({
    int pageSize = 1000,
    int maxPages = 50,
  }) async {
    final all = <Map<String, dynamic>>[];
    for (var page = 0; page < maxPages; page++) {
      final rows = await list(limit: pageSize, offset: page * pageSize);
      all.addAll(rows);
      if (rows.length < pageSize) break;
    }
    return all;
  }

  Future<void> create(Map<String, dynamic> body) =>
      _api.post(ApiEndpoints.stocks, data: body);

  Future<void> update(String id, Map<String, dynamic> body) =>
      _api.put(ApiEndpoints.stockById(id), data: body);

  Future<void> delete(String id) => _api.delete(ApiEndpoints.stockById(id));

  /// تصحيح تاريخ صلاحية الدفعة وحده — لا يمسّ الكمية ولا الكلفة.
  ///
  /// يُرسَل منتصفُ ليل اليوم بتوقيت UTC لا المحلي: `toUtc()` على منتصف ليلٍ
  /// محلي (سوريا +3) يُرجِع اليومَ للوراء، والخادم يقتطع الوقت فيحفظ اليوم
  /// السابق (نفس علاج الموبايل حرفياً).
  Future<void> setExpiry(String id, DateTime? expiry) => _api.patch(
        ApiEndpoints.stockExpiry(id),
        data: {
          'expiryDate': expiry == null
              ? null
              : DateTime.utc(expiry.year, expiry.month, expiry.day)
                  .toIso8601String(),
        },
      );
}
