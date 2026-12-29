import 'package:saydaliati/features/accounts/domain/entities/account.dart';

/// رمز «البنك» في دليل الحسابات المبذور.
const String _bankCode = '1102';

/// حساب البنك الذي يصحّ القيدُ عليه بعملة [currencyId]، أو `null` إن لم يوجد.
///
/// ورقيٌّ دوماً (الخادم يرفض القيد على حسابٍ أب)، ولا يُعاد حسابٌ بعملةٍ
/// أخرى: مبلغٌ بالدولار في حساب ليرةٍ يُفسد رصيده.
Account? bankAccountFor(List<Account> accounts, String currencyId) {
  final bank = accounts.where((a) => a.code == _bankCode).firstOrNull;
  if (bank == null) return null;
  final parentIds = {for (final a in accounts) ?a.parentId};
  final leaves = [
    for (final a in accounts)
      if ((a.id == bank.id || a.parentId == bank.id) &&
          a.isActive &&
          !parentIds.contains(a.id))
        a,
  ];
  return leaves.where((a) => a.currencyId == currencyId).firstOrNull ??
      leaves.where((a) => a.currencyId == null).firstOrNull;
}
