import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';

/// CRUD + كشف حساب فوق `pharmacy-api/Account`.
class AccountRemoteDataSource {
  const AccountRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<Map<String, dynamic>>> list() async {
    final data = await _api.get(
      ApiEndpoints.accounts,
      // بلا حدٍّ: دليل الحسابات **شجرة** لا قائمة، وقصُّها عند 500 صفّ
      // يقطع الأبناء عن آبائهم ويُخفي أعلى الرموز — حسابات الموردين
      // (2101-xxxx) والإيرادات والمصاريف تسقط أوّلاً في صيدليةٍ لها مئات
      // العملاء، فتفشل فواتيرها برسالة «الحساب غير موجود» بلا سبب ظاهر.
      // والخادم يُعيد الكل حين لا يُمرَّر حدّ.
    );
    final list = (data as List?) ?? const [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  Future<void> create(Map<String, dynamic> body) =>
      _api.post(ApiEndpoints.accounts, data: body);

  Future<void> update(String id, Map<String, dynamic> body) =>
      _api.put(ApiEndpoints.accountById(id), data: body);

  Future<void> delete(String id) => _api.delete(ApiEndpoints.accountById(id));

  Future<Map<String, dynamic>> statement(
    String id, {
    DateTime? from,
    DateTime? to,
  }) async {
    final data = await _api.get(
      ApiEndpoints.accountStatement(id),
      queryParameters: {
        'from': ?from?.toUtc().toIso8601String(),
        'to': ?to?.toUtc().toIso8601String(),
      },
    );
    return (data as Map).cast<String, dynamic>();
  }

  /// رصيد افتتاحي — الخادم يستخدم عملة الصندوق نفسها حصراً (لا حقل عملة هنا).
  Future<void> setOpeningBalance(
    String id, {
    required double amount,
    DateTime? date,
    String? note,
  }) =>
      _api.post(ApiEndpoints.accountOpeningBalance(id), data: {
        'amount': amount,
        if (date != null) 'date': date.toUtc().toIso8601String(),
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      });
}
