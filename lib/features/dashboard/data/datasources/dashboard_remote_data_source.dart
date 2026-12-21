import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';
import 'package:saydaliati/features/dashboard/data/dtos/dashboard_dto.dart';

/// Talks to `GET pharmacy-api/Dashboard`. Returns the parsed DTO or throws an
/// `AppException` (from [ApiClient]) on any transport/business failure.
class DashboardRemoteDataSource {
  const DashboardRemoteDataSource(this._api);

  final ApiClient _api;

  Future<DashboardDto> getDashboard() async =>
      DashboardDto.fromJson(await getDashboardJson());

  /// الردّ خاماً — ليُحفَظ كما هو لقطةً لما بعد انقطاع الاتصال.
  Future<Map<String, dynamic>> getDashboardJson() async {
    final data = await _api.get(ApiEndpoints.dashboard);
    return (data as Map).cast<String, dynamic>();
  }

  Future<DashboardProfitDto> getProfit(String period) async {
    final data = await _api.get(
      ApiEndpoints.dashboardProfit,
      queryParameters: {'period': period},
    );
    return DashboardProfitDto.fromJson((data as Map).cast<String, dynamic>());
  }
}
