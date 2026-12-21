// يُكتَب هذا الملف من `pubspec.yaml` بسكربت البناء
// (scripts/build_windows_installer.ps1) — لا تعدّله يدوياً.
// واختبار `test/app_version_test.dart` يفشل إن اختلف عن pubspec.

/// الإصدار المعروض (1.3.0).
const String kAppVersionName = '1.3.0';

/// رقم البناء — يزداد مع كل إصدار، وبه تُقارَن النسخ.
const int kAppBuildNumber = 17;

/// الصيغة الكاملة كما في pubspec (`1.3.0+17`).
const String kAppVersion = '$kAppVersionName+$kAppBuildNumber';
