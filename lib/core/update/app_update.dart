import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:saydaliati/core/config/app_version.dart';

/// ملفّ الإصدار المنشور — JSON صغير يُحدَّث مع كل إصدار ويُرفَع بجانب
/// `Setup.exe` على خادم البناء (مثل ملف الموبايل `pharmacy_flutter_prod`).
/// يُنشئه سكربت البناء في `dist/latest.json`.
///
/// نسخة الديف تقرأ ملفّها الخاص: لكلٍّ منهما خطّ إصدارٍ ومُثبِّتٌ مستقلّ.
const String kUpdateManifestUrl = String.fromEnvironment(
  'UPDATE_MANIFEST_URL',
  defaultValue:
      'https://builds.codetechsyria.com/saydaliati_windows_prod/latest.json',
);

/// آخر إصدارٍ منشور كما يصفه [kUpdateManifestUrl].
class AppVersionInfo {
  const AppVersionInfo({
    required this.versionCode,
    required this.versionName,
    required this.minVersionCode,
    required this.mandatory,
    required this.installerUrl,
    required this.notes,
    this.sha256 = '',
  });

  final int versionCode;
  final String versionName;

  /// أقدم بناءٍ مسموحٍ له بالعمل — ما دونه يُجبَر على التحديث.
  final int minVersionCode;
  final bool mandatory;
  final String installerUrl;
  final String notes;

  /// بصمة SHA-256 للمُثبِّت (hex). إن وُجدت لا يُشغَّل ملفٌّ لا يطابقها —
  /// المُثبِّت يعمل بصلاحيات المدير على جهاز الصيدلية.
  final String sha256;

  factory AppVersionInfo.fromJson(Map<String, dynamic> j) => AppVersionInfo(
    versionCode: ((j['versionCode'] ?? 0) as num).toInt(),
    versionName: (j['versionName'] ?? '').toString(),
    minVersionCode: ((j['minVersionCode'] ?? 0) as num).toInt(),
    mandatory: j['mandatory'] == true,
    installerUrl: (j['installerUrl'] ?? j['url'] ?? '').toString(),
    notes: (j['notes'] ?? '').toString(),
    sha256: (j['sha256'] ?? '').toString().toLowerCase(),
  );
}

enum UpdateAvailability { unknown, upToDate, optional, mandatory }

class UpdateState {
  const UpdateState({
    this.availability = UpdateAvailability.unknown,
    this.info,
  });

  final UpdateAvailability availability;
  final AppVersionInfo? info;

  bool get hasUpdate =>
      availability == UpdateAvailability.optional ||
      availability == UpdateAvailability.mandatory;
  bool get isMandatory => availability == UpdateAvailability.mandatory;
}

/// يقارن ملفّ الإصدار بالبناء المثبَّت. منفصلة لتُختبَر بلا شبكة.
UpdateAvailability compareVersions(AppVersionInfo latest, int current) {
  if (latest.versionCode <= current) return UpdateAvailability.upToDate;
  if (latest.mandatory || current < latest.minVersionCode) {
    return UpdateAvailability.mandatory;
  }
  return UpdateAvailability.optional;
}

/// يفحص التحديث مرّةً عند الإقلاع، ويمكن طلبه يدوياً من الإعدادات.
class AppUpdateController extends Notifier<UpdateState> {
  @override
  UpdateState build() {
    Future.microtask(check);
    return const UpdateState();
  }

  /// [manual]: من زرّ «التحقّق من التحديثات» — يعمل حتى في نسخة التطوير
  /// ليُجرَّب، أمّا الفحص التلقائي فيتخطّاها (flutter run يستبدلها أصلاً).
  Future<UpdateState> check({bool manual = false}) async {
    if (kIsWeb || !Platform.isWindows) return state;
    if (!manual && kDebugMode) return state;
    try {
      final res = await Dio().get<String>(
        kUpdateManifestUrl,
        options: Options(
          responseType: ResponseType.plain,
          receiveTimeout: const Duration(seconds: 15),
          sendTimeout: const Duration(seconds: 15),
          headers: {'Cache-Control': 'no-cache'},
        ),
      );
      final raw = res.data;
      if (raw == null || raw.isEmpty) return state;
      final latest = AppVersionInfo.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      state = UpdateState(
        availability: compareVersions(latest, kAppBuildNumber),
        info: latest,
      );
    } catch (_) {
      // بلا اتصال أو الملف غير موجود — لا إزعاج، يبقى الوضع كما هو.
      if (manual) rethrow;
    }
    return state;
  }
}

final appUpdateProvider = NotifierProvider<AppUpdateController, UpdateState>(
  AppUpdateController.new,
);

/// يُنزِّل المُثبِّت إلى مجلّد مؤقّت ويتحقّق من بصمته. يعيد مسار الملف.
Future<String> downloadInstaller(
  AppVersionInfo info, {
  required void Function(int received, int total) onProgress,
  CancelToken? cancelToken,
}) async {
  if (info.installerUrl.isEmpty) {
    throw StateError('ملف الإصدار لا يحمل رابط المُثبِّت');
  }
  // المُثبِّت يعمل بصلاحيات المدير على جهاز الصيدلية، فلا يُنزَّل إلا:
  //  * عبر HTTPS — رابطٌ غير مشفَّر يُبدَّل ملفُّه في الطريق.
  //  * ومعه بصمة SHA-256 — كان التحقّق يُتخطّى بصمتٍ إن خلا الملفُّ منها،
  //    فبيانُ إصدارٍ ناقصٌ (أو معدَّل) كان يشغّل أيَّ ملف.
  final uri = Uri.tryParse(info.installerUrl);
  if (uri == null || uri.scheme != 'https') {
    throw StateError('رابط المُثبِّت غير آمن (ليس HTTPS) — لم يُنزَّل');
  }
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(info.sha256)) {
    throw StateError('ملف الإصدار لا يحمل بصمة صالحة للمُثبِّت — لم يُنزَّل');
  }
  final dir = await getTemporaryDirectory();
  final path =
      '${dir.path}${Platform.pathSeparator}saydaliati-setup-${info.versionCode}.exe';
  await Dio().download(
    info.installerUrl,
    path,
    cancelToken: cancelToken,
    onReceiveProgress: onProgress,
    options: Options(receiveTimeout: const Duration(minutes: 10)),
  );
  final digest = sha256.convert(await File(path).readAsBytes()).toString();
  if (digest != info.sha256) {
    await File(path).delete();
    throw StateError('الملف المنزَّل لا يطابق بصمة الإصدار — لم يُشغَّل');
  }
  return path;
}

/// يُشغّل المُثبِّت بصمت ثم يُغلق التطبيق؛ المثبِّت يستبدل الملفات ويُعيد
/// فتحه (قسم [Run] في saydaliati.iss).
Future<void> runInstallerAndExit(String path) async {
  await Process.start(path, const [
    '/SP-',
    '/SILENT',
    '/SUPPRESSMSGBOXES',
    '/NORESTART',
  ], mode: ProcessStartMode.detached);
  exit(0);
}
