import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/accounts/account_providers.dart';
import 'package:saydaliati/features/debts/debt_providers.dart';
import 'package:saydaliati/features/vouchers/voucher_providers.dart';

/// يُعيد قراءة كلّ ما يُشتقّ من دفتر الأستاذ بعد حركةٍ مالية (قبض، دفع، سند،
/// بيع آجل).
///
/// القيد الواحد يُغيّر الدينَ ورصيدَ الصندوق وكشفَ الحساب وقائمةَ السندات
/// معاً، والقشرةُ تُبقي الصفحات المفتوحة مركَّبة — فإبطالُ الصفحة التي جرت
/// منها الحركة وحدها يترك البقيّة على أرقامها القديمة حتى تُغلَق وتُفتَح.
void refreshLedgerViews(WidgetRef ref) {
  ref
    ..invalidate(customerDebtsProvider)
    ..invalidate(supplierDebtsProvider)
    ..invalidate(partyStatementProvider)
    ..invalidate(debtAgingProvider)
    ..invalidate(accountsListProvider)
    ..invalidate(accountStatementProvider)
    ..invalidate(vouchersListProvider);
}
