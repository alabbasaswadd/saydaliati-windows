import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_constants.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// آخرُ اسمٍ طُبع على تقرير، للتصدير بلا اتصال. يُمحى عند تسجيل الخروج.
const String kReportPharmacyNamePref = 'report_pharmacy_name';

const Duration _patience = Duration(seconds: 5);

/// اسمُ الصيدلية في ترويسة كل تقرير: ما كُتب في الإعدادات، وإلّا اسمُها عند
/// التسجيل. يُنتظَر ولا يُقرأ لحظياً: قراءةُ `.value` قبل وصوله كانت تُخرج
/// التقريرَ بلا اسم. ولا يرمي أبداً: التقريرُ يصدر ولو تعذّر الاسم.
final reportPharmacyNameProvider = Provider<Future<String> Function()>(
  (ref) => () async {
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getString(kReportPharmacyNamePref) ?? '';

    var reached = false;
    var name = '';
    try {
      final setting = await ref
          .read(settingsRepositoryProvider)
          .getValue(AppConstants.pharmacyNameKey)
          .timeout(_patience);
      setting.fold((value) {
        reached = true;
        name = value?.trim() ?? '';
      }, (_) {});
    } catch (_) {
      // بلا اتصال: آخرُ اسمٍ معلوم.
    }
    if (!reached && last.isNotEmpty) return last;

    if (name.isEmpty) {
      try {
        final me = ref.read(currentUserProvider).value ??
            await ref.read(currentUserProvider.future).timeout(_patience);
        name = me['pharmacyName']?.toString().trim() ?? '';
      } catch (_) {
        name = last;
      }
    }
    if (name.isNotEmpty && name != last) {
      await prefs.setString(kReportPharmacyNamePref, name);
    }
    return name;
  },
);
