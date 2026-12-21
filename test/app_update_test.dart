import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saydaliati/core/config/app_version.dart';
import 'package:saydaliati/core/network/interceptors/app_version_interceptor.dart';
import 'package:saydaliati/core/update/app_update.dart';

AppVersionInfo _info({int code = 20, int min = 0, bool mandatory = false}) =>
    AppVersionInfo(
      versionCode: code,
      versionName: '1.4.0',
      minVersionCode: min,
      mandatory: mandatory,
      installerUrl: 'https://example.test/Setup.exe',
      notes: '',
    );

void main() {
  group('compareVersions', () {
    test('same or older published build = up to date', () {
      expect(compareVersions(_info(code: 17), 17), UpdateAvailability.upToDate);
      expect(compareVersions(_info(code: 16), 17), UpdateAvailability.upToDate);
    });
    test('newer build = optional', () {
      expect(compareVersions(_info(code: 18), 17), UpdateAvailability.optional);
    });
    test('below minVersionCode or flagged = mandatory', () {
      expect(compareVersions(_info(code: 20, min: 18), 17),
          UpdateAvailability.mandatory);
      expect(compareVersions(_info(code: 18, mandatory: true), 17),
          UpdateAvailability.mandatory);
    });
  });

  test('manifest parsing: installerUrl, legacy url, sha256 normalised', () {
    final a = AppVersionInfo.fromJson({
      'versionCode': 18,
      'versionName': '1.3.1',
      'installerUrl': 'https://x/Setup.exe',
      'sha256': 'ABCDEF',
    });
    expect(a.versionCode, 18);
    expect(a.installerUrl, 'https://x/Setup.exe');
    expect(a.sha256, 'abcdef');
    expect(a.mandatory, isFalse);
    final b = AppVersionInfo.fromJson({'versionCode': 1, 'url': 'https://y'});
    expect(b.installerUrl, 'https://y');
  });

  test('every request carries X-App-Version', () {
    final options = RequestOptions(path: '/x');
    const AppVersionInterceptor()
        .onRequest(options, RequestInterceptorHandler());
    expect(options.headers['X-App-Version'], kAppVersion);
  });
}
