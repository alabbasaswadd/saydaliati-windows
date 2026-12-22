import 'package:dio/dio.dart';
import 'package:saydaliati/core/config/app_version.dart';

/// يُرفق `X-App-Version` (مثل `1.3.0+17`) بكل طلب، كما يفعل تطبيق الموبايل،
/// فيعرف الخادم أيّ إصدارٍ يستعمله كلّ جهاز — ومتى حدّثه صاحبه فعلاً.
///
/// الرقم ثابتٌ وقت البناء ([kAppVersion])، فلا نداء للنظام مع كل طلب.
class AppVersionInterceptor extends Interceptor {
  const AppVersionInterceptor();

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['X-App-Version'] = kAppVersion;
    handler.next(options);
  }
}
