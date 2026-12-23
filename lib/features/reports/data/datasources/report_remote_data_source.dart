import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';

/// مُحلِّلٌ عُلويّ (صالحٌ للعزلة) لردود التقارير الطويلة — يعمل داخل `compute`
/// ففكُّ حمولةِ شهرِ فواتيرَ يجري **خارج عزلة الواجهة**، لا يُجمِّد الشاشة.
///
/// يقبل غلافَ `ApiResult` أو قائمةً عاريةً، كما في `parseCatalogList`.
List<Map<String, dynamic>> parseReportList(String body) {
  if (body.isEmpty) return const [];
  final decoded = jsonDecode(body);
  final data = decoded is Map<String, dynamic> ? decoded['data'] : decoded;
  final list = (data as List?) ?? const [];
  return list.whereType<Map<String, dynamic>>().toList();
}

class ReportRemoteDataSource {
  const ReportRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> medicineReport(String medicineId) async {
    final data = await _api.get(ApiEndpoints.medicineReport(medicineId));
    return (data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> salesSummary(
      String startDate, String endDate) async {
    final data = await _api.get(
      ApiEndpoints.salesSummary,
      queryParameters: {'startDate': startDate, 'endDate': endDate},
    );
    return (data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> profitReport(
      String startDate, String endDate, String? currencyId) async {
    final data = await _api.get(
      ApiEndpoints.profitReport,
      queryParameters: {
        'startDate': startDate,
        'endDate': endDate,
        if (currencyId != null && currencyId.isNotEmpty) 'currencyId': currencyId,
      },
    );
    return (data as Map).cast<String, dynamic>();
  }

  /// Sales tree-grid for a period (bare JSON array of invoices, each with its
  /// line items + profit). All filters optional.
  /// فواتيرُ الفترة بأسطرها — **تُفكّ خارج عزلة الواجهة**: شهرٌ من البيع
  /// حمولتُه مئاتُ الفواتير بأسطرها، وفكُّها على عزلة الواجهة يُسقط إطارات.
  Future<List<Map<String, dynamic>>> salesGrid(
      String from, String to) async {
    final body = await _api.getRaw(
      ApiEndpoints.salesGrid,
      queryParameters: {'from': from, 'to': to},
    );
    return compute(parseReportList, body);
  }

  /// Purchases tree-grid for a period (bare JSON array of invoices, each with
  /// its line items). All filters optional.
  /// فواتيرُ المشتريات بأسطرها — تُفكّ خارج عزلة الواجهة كمثيلتها في المبيعات.
  Future<List<Map<String, dynamic>>> purchasesGrid(
      String from, String to) async {
    final body = await _api.getRaw(
      ApiEndpoints.purchasesGrid,
      queryParameters: {'from': from, 'to': to},
    );
    return compute(parseReportList, body);
  }

  Future<Map<String, dynamic>> expiryReport(int daysWindow) async {
    final data = await _api.get(
      ApiEndpoints.expiryReport,
      queryParameters: {'daysWindow': daysWindow},
    );
    return (data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> purchasesSummary(
      String startDate, String endDate) async {
    final data = await _api.get(
      ApiEndpoints.purchasesSummary,
      queryParameters: {'startDate': startDate, 'endDate': endDate},
    );
    return (data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> inventoryReport() async {
    final data = await _api.get(ApiEndpoints.inventoryReport);
    return (data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> stocktake() async {
    final data = await _api.get(ApiEndpoints.stocktakeReport);
    return (data as Map).cast<String, dynamic>();
  }
}
