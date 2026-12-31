import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/core/providers/core_providers.dart';
import 'package:saydaliati/features/debts/data/debt_remote_data_source.dart';
import 'package:saydaliati/features/debts/domain/party_debt.dart';
import 'package:saydaliati/features/debts/domain/party_statement.dart';

part 'debt_providers.g.dart';

/// تجميع ميزة الديون — متّصلة فقط: الرصيد قرار مالي، فلا يُقرأ من كاش قد
/// يكون أقدم من تسديدٍ جرى على جهاز آخر.
@riverpod
DebtRemoteDataSource debtRemoteDataSource(Ref ref) =>
    DebtRemoteDataSource(ref.watch(apiClientProvider));

/// ديون العملاء — المستحقّ لنا.
@riverpod
Future<List<PartyDebt>> customerDebts(Ref ref) async {
  final rows = await ref.watch(debtRemoteDataSourceProvider).receivables();
  return rows.map(PartyDebt.fromJson).toList();
}

/// ديون الموردين — المستحقّ علينا.
@riverpod
Future<List<PartyDebt>> supplierDebts(Ref ref) async {
  final rows = await ref.watch(debtRemoteDataSourceProvider).payables();
  return rows.map(PartyDebt.fromJson).toList();
}

/// كشف طرفٍ واحد. بلا فترة = كل التاريخ.
@riverpod
Future<PartyStatement> partyStatement(
  Ref ref,
  PartyType partyType,
  String partyId, {
  DateTime? from,
  DateTime? to,
}) async {
  final json = await ref
      .watch(debtRemoteDataSourceProvider)
      .statement(partyType.wire, partyId,
          from: from, to: to, includeSettled: true);
  return PartyStatement.fromJson(partyType, json);
}

/// أعمار ديون كلّ الأطراف المدينة: معرّف الطرف ← شرائحه.
///
/// الخادم لا يحسبها، فيُقرأ كشفُ كل طرف. لذلك تُطلَب من الصفحة عند الحاجة
/// لا عند فتحها، وبستّة طلباتٍ معاً كي لا تُغرق الخادم.
@riverpod
Future<Map<String, Map<AgeBucket, double>>> debtAging(
  Ref ref,
  PartyType partyType,
) async {
  final source = ref.watch(debtRemoteDataSourceProvider);
  final debts = await ref.watch(
    (partyType == PartyType.customer
            ? customerDebtsProvider.future
            : supplierDebtsProvider.future),
  );
  final queue = debts.where((d) => d.balance > 0).toList();
  final out = <String, Map<AgeBucket, double>>{};
  var next = 0;

  Future<void> worker() async {
    while (next < queue.length && ref.mounted) {
      final id = queue[next++].partyId;
      final json = await source.statement(partyType.wire, id);
      out[id] = agingOf(openDebtsOf(PartyStatement.fromJson(partyType, json)));
    }
  }

  await Future.wait([for (var i = 0; i < 6; i++) worker()], eagerError: true);
  return out;
}

/// تسديد دين. يُعيد المتبقّي كما حسبه الخادم.
@riverpod
Future<SettleDebtResult> Function(SettleDebtInput) settleDebt(Ref ref) {
  return (input) async {
    final json = await ref
        .read(debtRemoteDataSourceProvider)
        .settle(input.toJson());
    return SettleDebtResult.fromJson(json);
  };
}
