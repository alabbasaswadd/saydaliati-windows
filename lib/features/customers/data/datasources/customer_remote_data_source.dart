import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';

/// CRUD over `pharmacy-api/Customer` (online-only).
class CustomerRemoteDataSource {
  const CustomerRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<Map<String, dynamic>>> list({int? limit, int? offset}) async {
    final data = await _api.get(
      ApiEndpoints.customers,
      queryParameters: {'limit': limit ?? 500, 'offset': offset ?? 0},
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
    int pageSize = 500,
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

  /// ينشئ عميلاً ويعيد معرّفه (من حمولة `{ id }`) — به يُركَّب الصفُّ
  /// محليًّا فلا تُعاد قائمةُ العملاء كلُّها من أجل صفٍّ واحد (أ11).
  Future<String> create(Map<String, dynamic> body) async {
    final data = await _api.post(ApiEndpoints.customers, data: body);
    return data is Map ? (data['id']?.toString() ?? '') : '';
  }

  Future<void> update(String id, Map<String, dynamic> body) =>
      _api.put(ApiEndpoints.customerById(id), data: body);

  Future<void> delete(String id) => _api.delete(ApiEndpoints.customerById(id));
}
