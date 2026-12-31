import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';

/// CRUD over `pharmacy-api/Supplier` (online-only).
class SupplierRemoteDataSource {
  const SupplierRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<Map<String, dynamic>>> list({int? limit, int? offset}) async {
    final data = await _api.get(
      ApiEndpoints.suppliers,
      queryParameters: {'limit': limit ?? 500, 'offset': offset ?? 0},
    );
    final list = (data as List?) ?? const [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  /// ينشئ مورّداً ويعيد معرّفه (من حمولة `{ id }`).
  Future<String> create(Map<String, dynamic> body) async {
    final data = await _api.post(ApiEndpoints.suppliers, data: body);
    return data is Map ? (data['id']?.toString() ?? '') : '';
  }

  Future<void> update(String id, Map<String, dynamic> body) =>
      _api.put(ApiEndpoints.supplierById(id), data: body);

  Future<void> delete(String id) => _api.delete(ApiEndpoints.supplierById(id));
}
