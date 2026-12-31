import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/accounts/presentation/utils/account_statement_pdf.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/debts/debt_providers.dart';
import 'package:saydaliati/features/debts/domain/party_debt.dart';
import 'package:saydaliati/features/debts/domain/party_statement.dart';
import 'package:saydaliati/features/reports/domain/report_period.dart';
import 'package:saydaliati/features/settings/report_pharmacy_name.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/buttons/app_refresh_button.dart';
import 'package:saydaliati/shared/widgets/cards/stat_chips_bar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/filters/filter_side_sheet.dart';
import 'package:saydaliati/shared/widgets/filters/period_filter_list.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:trina_grid/trina_grid.dart';

/// كشف عميل أو مورّد: فواتيرُه المفتوحة بأعمارها، وكلُّ حركاته.
class PartyStatementPage extends ConsumerStatefulWidget {
  const PartyStatementPage({
    required this.partyType,
    required this.partyId,
    required this.partyName,
    super.key,
  });

  final PartyType partyType;
  final String partyId;
  final String partyName;

  @override
  ConsumerState<PartyStatementPage> createState() => _PartyStatementPageState();
}

class _PartyStatementPageState extends ConsumerState<PartyStatementPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// فترةُ تبويب الحركات وحده: الفواتير المفتوحة تُحسب من التاريخ كلّه.
  ReportPeriod? _period;

  bool get _isCustomer => widget.partyType == PartyType.customer;

  PartyStatementProvider get _full =>
      partyStatementProvider(widget.partyType, widget.partyId);

  PartyStatementProvider get _filtered => partyStatementProvider(
        widget.partyType,
        widget.partyId,
        from: _period?.start.toUtc(),
        to: _period?.end.toUtc(),
      );

  Future<void> _exportPdf(PartyStatement s, String? code) async {
    if (!planAllows(context, PlanKeys.export)) return;
    try {
      await shareAccountStatementPdf(
        AccountStatement(
          accountId: widget.partyId,
          accountCode: '',
          accountName: widget.partyName,
          openingBalance: s.openingBalance,
          closingBalance: s.closingBalance,
          baseCurrencyCode: code,
          entries: [
            for (final e in s.entries)
              AccountStatementLine(
                journalEntryId: e.id,
                date: e.date,
                description: e.note,
                debit: e.debit,
                credit: e.credit,
                runningBalance: e.balance,
                currencyCode: e.currencyCode,
              ),
          ],
        ),
        pharmacyName: await ref.read(reportPharmacyNameProvider)(),
        from: _period?.start,
        to: _period?.end,
      );
    } catch (e) {
      if (mounted) showFailureSnackbar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = ref.watch(baseCurrencyProvider)?.code;
    final full = ref.watch(_full);
    final filtered = ref.watch(_filtered);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          title: Text('كشف حساب — ${widget.partyName}'),
          actions: [
            AppRefreshButton(
              onRefresh: () async {
                ref.invalidate(partyStatementProvider);
                await ref.read(_filtered.future);
              },
            ),
            IconButton(
              tooltip: 'تصدير PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: filtered.hasValue
                  ? () => _exportPdf(filtered.requireValue, code)
                  : null,
            ),
            IconButton(
              tooltip: 'تصفية الحركات بالفترة',
              onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
              icon: Badge(
                isLabelVisible: _period != null,
                child: const Icon(Icons.filter_list),
              ),
            ),
          ],
          bottom: const TabBar(
            tabs: [Tab(text: 'الفواتير المفتوحة'), Tab(text: 'كل الحركات')],
          ),
        ),
        endDrawer: FilterSideSheet(
          onClear:
              _period != null ? () => setState(() => _period = null) : null,
          children: [
            Text('الفترة', style: Theme.of(context).textTheme.labelLarge),
            PeriodFilterList(
              period: _period,
              onChanged: (p) => setState(() => _period = p),
            ),
          ],
        ),
        body: TabBarView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _load(_full, full, (s) => _openTab(s, code)),
            _load(_filtered, filtered, (s) => _entriesTab(s, code)),
          ],
        ),
      ),
    );
  }

  Widget _load(
    PartyStatementProvider provider,
    AsyncValue<PartyStatement> async,
    Widget Function(PartyStatement) builder,
  ) =>
      async.when(
        loading: () => const LoadingState(),
        error: (e, _) =>
            ErrorState.fromError(e, onRetry: () => ref.invalidate(provider)),
        data: (s) => Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: builder(s),
        ),
      );

  String _money(double v, String? code) =>
      '${Formatters.number(v)} ${code ?? ''}'.trim();

  Widget _openTab(PartyStatement s, String? code) {
    final open = openDebtsOf(s);
    if (open.isEmpty) {
      return EmptyState(
        icon: Icons.check_circle_outline,
        message: s.closingBalance < 0
            ? '${_isCustomer ? 'لا فواتير مفتوحة، وله رصيد عندنا' : 'لا فواتير مفتوحة، ولنا رصيد عنده'}: '
                '${_money(-s.closingBalance, code)}'
            : 'لا فواتير مفتوحة',
      );
    }
    final aging = agingOf(open);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatChipsBar(chips: [
          StatChip(
            icon: Icons.account_balance_wallet_outlined,
            label: _isCustomer ? 'المستحقّ لنا' : 'المستحقّ علينا',
            value: _money(s.closingBalance, code),
            color: Theme.of(context).colorScheme.error,
          ),
          for (final b in AgeBucket.values)
            StatChip(label: b.label, value: Formatters.number(aging[b]!)),
        ]),
        AppSpacing.gapSm,
        Text(
          'الدفعات مسجّلة على الرصيد كلّه، فتُحسب هنا على الفاتورة الأقدم أولاً.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        AppSpacing.gapSm,
        Expanded(
          child: AppGrid(
            key: ValueKey(s),
            columns: [
              appGridTextColumn('التاريخ', 'date',
                  width: 130, textAlign: TrinaColumnTextAlign.center),
              appGridTextColumn('البيان', 'note', width: 280, flexible: true),
              appGridNumberColumn('المبلغ', 'amount', width: 130),
              appGridNumberColumn('المتبقّي', 'remaining', width: 130),
              appGridNumberColumn('العمر (يوم)', 'age', width: 110),
            ],
            rows: [
              for (final d in open)
                TrinaRow(cells: {
                  'date': TrinaCell(value: AppDate.ymd(d.date)),
                  'note': TrinaCell(value: d.note),
                  'amount': TrinaCell(value: d.amount),
                  'remaining': TrinaCell(value: d.remaining),
                  'age': TrinaCell(value: d.ageDays),
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _entriesTab(PartyStatement s, String? code) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatChipsBar(chips: [
          StatChip(
              label: 'الرصيد الافتتاحي', value: _money(s.openingBalance, code)),
          StatChip(
            label: 'الرصيد الختامي',
            value: _money(s.closingBalance, code),
            color: s.closingBalance > 0
                ? Theme.of(context).colorScheme.error
                : context.semantic.success,
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: s.entries.isEmpty
              ? const EmptyState(
                  icon: Icons.receipt_long_outlined, message: 'لا توجد حركات')
              : AppGrid(
                  key: ValueKey(s),
                  columns: [
                    appGridTextColumn('التاريخ', 'date',
                        width: 150, textAlign: TrinaColumnTextAlign.center),
                    appGridTextColumn('البيان', 'note',
                        width: 280, flexible: true),
                    appGridNumberColumn('مدين', 'debit', width: 130),
                    appGridNumberColumn('دائن', 'credit', width: 130),
                    appGridNumberColumn('الرصيد', 'balance', width: 140),
                  ],
                  rows: [
                    for (final e in s.entries)
                      TrinaRow(cells: {
                        'date': TrinaCell(value: AppDate.ymdHm(e.date)),
                        'note': TrinaCell(value: e.note),
                        'debit': TrinaCell(value: e.debit),
                        'credit': TrinaCell(value: e.credit),
                        'balance': TrinaCell(value: e.balance),
                      }),
                  ],
                ),
        ),
      ],
    );
  }
}
