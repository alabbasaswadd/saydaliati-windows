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
    // «اليوم» بتوقيت الجهاز: الخادم لا يعرف منطقة الصيدلي، وبلا dayStart
    // يحسب يوم UTC فيُنسب بيع ما بعد منتصف الليل المحلي إلى الأمس.
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day).toUtc();
    final data = await _api.get(
      ApiEndpoints.dashboard,
      queryParameters: {'dayStart': dayStart.toIso8601String()},
    );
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
