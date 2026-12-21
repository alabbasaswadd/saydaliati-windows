import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// آخر لقطةٍ ناجحة من لوحة الرئيسية، على القرص — كما في الموبايل.
///
/// وجودها هو ما يجعل فتح التطبيق بلا اتصال يعرض أرقاماً: أرقامَ آخر مرّة
/// اتصل فيها، وهي أصدق من شاشة خطأ فارغة. لقطةٌ واحدة لا سجلّ: اللوحة ملخّص.
///
/// المفتاح **لكل حساب** ([tenantKey]): جهازٌ يدخله حسابان لا يعرض أحدهما
/// أرقام الآخر وهو بلا اتصال.
class DashboardLocalCache {
  const DashboardLocalCache(this.tenantKey);

  final String tenantKey;

  String get _key => 'dashboard_last_v1_$tenantKey';

  Future<void> save(Map<String, dynamic> json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(json));
  }

  Future<Map<String, dynamic>?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      await prefs.remove(_key);
      return null;
    }
  }
}
