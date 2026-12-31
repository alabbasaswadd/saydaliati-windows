import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/currencies/presentation/widgets/exchange_rate_dialog.dart';
import 'package:saydaliati/shared/widgets/buttons/add_entity_button.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/currencies/currency_providers.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/tutorials/presentation/tutorial_help.dart';
import 'package:saydaliati/shared/widgets/dialogs/adaptive_modal.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/inputs/app_text_field.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:trina_grid/trina_grid.dart';

/// "1 {code} = {X} {base}" — the natural human direction (e.g. 1 USD = 135 ل.س).
/// Internally `exchangeRate` is stored as foreign-units-per-1-base, so the
/// displayed per-foreign value is its reciprocal.
String _rateLine(Currency c, String? baseCode) {
  if (c.isBaseCurrency) return 'العملة الأساسية';
  if (c.exchangeRate <= 0) return AppStrings.rateUnset;
  return '1 ${c.code} = ${humanRateText(c.exchangeRate)} ${baseCode ?? ''}'.trim();
}

/// Currencies management — the project-standard grid. The exchange-rate cell
/// edits IN PLACE: it renders as an editable field, and committing a new value
/// (leaving the cell / Enter) opens a confirmation popup before saving via the
/// dedicated exchange-rate endpoint.
class CurrenciesPage extends ConsumerStatefulWidget {
  const CurrenciesPage({super.key});

  @override
  ConsumerState<CurrenciesPage> createState() => _CurrenciesPageState();
}

class _CurrenciesPageState extends ConsumerState<CurrenciesPage> {
  TrinaGridStateManager? _gridManager;

  static const _fId = 'id';
  static const _fName = 'name';
  static const _fSymbol = 'symbol';
  static const _fEquation = 'equation';
  static const _fUpdated = 'updated';
  static const _fActions = 'actions';
  static const _fIsBase = 'isBase';

  void _refresh(WidgetRef ref) => ref.invalidate(currenciesProvider);

  /// تأكيد ثم حفظ سعر الصرف المعدَّل من الخلية؛ الإلغاء يعيد القيمة القديمة.
  ///
  /// يُكتب بلغة الناس (1 {code} = X {أساسية}) ويُرسَل مقلوبُه إلى نقطة سعر
  /// الصرف المخصّصة.
  Future<void> _onRateCellChanged(
      TrinaGridOnChangedEvent event, Map<String, Currency> byId) async {
    final field = event.column.field;
    if (field != _fEquation) return;
    final c = byId[event.row.cells[_fId]?.value];
    final entered = event.value is num
        ? (event.value as num).toDouble()
        : double.tryParse(event.value?.toString() ?? '');
    final oldValue = event.oldValue;

    void revert() {
      final cell = event.row.cells[field];
      if (cell != null && _gridManager != null) {
        _gridManager!.changeCellValue(cell, oldValue,
            force: true, callOnChangedEvent: false, notify: true);
      }
    }

    if (c == null || c.isBaseCurrency || entered == null || entered <= 0) {
      revert();
      return;
    }
    final baseCode = ref.read(baseCurrencyProvider)?.code ?? '';
    final error = exchangeRateError('$entered', baseCode);
    if (error != null) {
      revert();
      AppSnackbar.error(context, error);
      return;
    }
    // يُحفظ مباشرة من الخلية بلا نافذة تأكيد.
    if (humanRateText(1 / entered) == humanRateText(c.exchangeRate)) return;
    final newRate = 1 / entered;
    final result =
        await ref.read(currencyRepositoryProvider).setExchangeRate(c.id, newRate);
    if (!mounted) return;
    result.fold(
      (_) {
        _refresh(ref);
        ref.invalidate(currencyRateHistoryProvider(c.id));
        AppSnackbar.success(context, AppStrings.updatedSuccess);
      },
      (failure) {
        revert();
        showFailureSnackbar(context, failure);
      },
    );
  }

  Future<void> _addOrEdit(BuildContext context, WidgetRef ref,
      [Currency? existing]) async {
    final baseCode = ref.read(baseCurrencyProvider)?.code ?? '';
    final draft = await showDialog<_CurrencyDraft>(
      context: context,
      builder: (_) => _CurrencyFormDialog(
        existing: existing,
        baseCode: baseCode,
        taken: {
          for (final c
              in ref.read(currenciesProvider).value ?? const <Currency>[])
            c.code.trim().toUpperCase(),
        },
      ),
    );
    if (draft == null || !context.mounted) return;

    final repo = ref.read(currencyRepositoryProvider);
    final result = existing == null
        ? await repo.create(
            code: draft.code,
            name: draft.name,
            symbol: draft.symbol,
            exchangeRate: draft.rate,
            isBaseCurrency: draft.isBase,
            isActive: true,
          )
        : await repo.update(
            id: existing.id,
            code: draft.code,
            name: draft.name,
            symbol: draft.symbol,
            exchangeRate: draft.rate,
            isBaseCurrency: draft.isBase,
            isActive: existing.isActive,
          );
    if (!context.mounted) return;
    // التعديلُ العام لا يمسّ سعر الصرف في الخادم؛ له نقطتُه التي تحفظ السجلّ.
    if (existing != null &&
        result.isSuccess &&
        !existing.isBaseCurrency &&
        draft.rate > 0 &&
        draft.rate != existing.exchangeRate) {
      final rated = await repo.setExchangeRate(existing.id, draft.rate);
      if (!context.mounted) return;
      final failure = rated.fold((_) => null, (f) => f);
      if (failure != null) {
        _refresh(ref);
        showFailureSnackbar(context, failure);
        return;
      }
      ref.invalidate(currencyRateHistoryProvider(existing.id));
    }
    result.fold(
      (_) {
        _refresh(ref);
        AppSnackbar.success(context,
            existing == null ? AppStrings.createdSuccess : AppStrings.updatedSuccess);
      },
      (failure) => showFailureSnackbar(context, failure),
    );
  }

  /// Shows the rate-change history (rate + date) for a currency.
  Future<void> _showHistory(BuildContext context, WidgetRef ref, Currency c) async {
    final baseCode = ref.read(baseCurrencyProvider)?.code ?? '';
    await showAdaptiveModal<void>(
      context,
      builder: (_) => _RateHistorySheet(currency: c, baseCode: baseCode),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Currency c) async {
    final ok = await showDeleteConfirmationDialog(context, itemName: c.name);
    if (!ok || !context.mounted) return;
    final result = await ref.read(currencyRepositoryProvider).delete(c.id);
    if (!context.mounted) return;
    result.fold(
      (_) {
        _refresh(ref);
        AppSnackbar.success(context, AppStrings.deletedSuccess);
      },
      (failure) => showFailureSnackbar(context, failure),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(currenciesProvider);
    final baseCode = async.value
        ?.where((x) => x.isBaseCurrency)
        .map((x) => x.code)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.currenciesList),
        actions: [
          AppGridColumnsButton(managerGetter: () => _gridManager),
          AddEntityButton(
            label: 'إضافة عملة',
            onPressed: () => _addOrEdit(context, ref),
          ),
          const TutorialHelpButton(TutorialTopic.currencies),
        ],
      ),
      body: async.when(
        loading: () => const LoadingState(),
        error: (e, _) =>
            ErrorState.fromError(e, onRetry: () => _refresh(ref)),
        data: (currencies) {
          if (currencies.isEmpty) {
            return const EmptyState(message: AppStrings.noCurrencies);
          }
          final byId = {for (final c in currencies) c.id: c};
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: AppGrid(
              key: ValueKey(currencies.length ^ currencies.hashCode),
              columns: _columns(byId, baseCode),
              rows: [for (final c in currencies) _row(c, baseCode)],
              onLoaded: (m) => _gridManager = m,
              onChanged: (e) => _onRateCellChanged(e, byId),
              // لا فتح للنافذة بالنقر المزدوج: كان يتعارض مع تحرير خلية
              // سعر الصرف — التعديل الكامل من زر القلم في عمود الإجراءات.
            ),
          );
        },
      ),
    );
  }

  List<TrinaColumn> _columns(Map<String, Currency> byId, String? baseCode) {
    return [
      TrinaColumn(
        title: AppStrings.currenciesList,
        field: _fName,
        type: TrinaColumnType.text(),
        width: 200,
        enableEditingMode: false,
        renderer: (ctx) {
          final isBase = ctx.row.cells[_fIsBase]?.value == 'true';
          return Row(
            children: [
              Flexible(
                child: Text(ctx.cell.value?.toString() ?? '',
                    overflow: TextOverflow.ellipsis),
              ),
              if (isBase) ...[
                const SizedBox(width: AppSpacing.sm),
                _BaseBadge(),
              ],
            ],
          );
        },
      ),
      appGridTextColumn('الرمز', _fSymbol,
          width: 80, hide: true, textAlign: TrinaColumnTextAlign.center),
      // سعر الصرف — الخلية الوحيدة القابلة للتعديل: اكتب كم تساوي 1 من هذه
      // العملة بالأساسية.
      TrinaColumn(
        title: AppStrings.exchangeRateLabel,
        field: _fEquation,
        type: TrinaColumnType.number(
          format: '#,##0.####',
          locale: 'en',
          applyFormatOnInit: false,
        ),
        width: 260,
        textAlign: TrinaColumnTextAlign.center,
        enableEditingMode: true,
        checkReadOnly: (row, cell) => row.cells[_fIsBase]?.value == 'true',
        renderer: (ctx) {
          final isBase = ctx.row.cells[_fIsBase]?.value == 'true';
          if (isBase) {
            return Text(AppStrings.baseCurrencyLabel,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall);
          }
          final c = byId[ctx.row.cells[_fId]?.value];
          if (c == null) return const SizedBox.shrink();
          final base = ref.read(baseCurrencyProvider);
          if (c.exchangeRate <= 0 && base != null) {
            return Center(
              child: TextButton.icon(
                onPressed: () => showExchangeRateDialog(context, c, base),
                icon: const Icon(Icons.currency_exchange, size: 14),
                label: const Text(AppStrings.setRate),
              ),
            );
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  _rateLine(c, baseCode),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(Icons.edit_outlined,
                  size: 13, color: Theme.of(context).hintColor),
            ],
          );
        },
      ),
      appGridTextColumn(AppStrings.lastUpdated, _fUpdated,
          width: 110, hide: true, textAlign: TrinaColumnTextAlign.center),
      TrinaColumn(
        title: '',
        field: _fActions,
        type: TrinaColumnType.text(),
        width: 120,
        enableEditingMode: false,
        enableContextMenu: false,
        enableFilterMenuItem: false,
        enableSorting: false,
        renderer: (ctx) {
          final c = byId[ctx.row.cells[_fId]?.value];
          if (c == null) return const SizedBox.shrink();
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.history, size: 16),
                visualDensity: VisualDensity.compact,
                tooltip: AppStrings.rateHistory,
                onPressed: () => _showHistory(context, ref, c),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 16),
                visualDensity: VisualDensity.compact,
                tooltip: AppStrings.edit,
                onPressed: () => _addOrEdit(context, ref, c),
              ),
              IconButton(
                icon: Icon(Icons.delete_outline,
                    size: 16, color: Theme.of(context).colorScheme.error),
                visualDensity: VisualDensity.compact,
                tooltip: AppStrings.delete,
                onPressed: () => _delete(context, ref, c),
              ),
            ],
          );
        },
      ),
      TrinaColumn(
          title: '', field: _fId, type: TrinaColumnType.text(), hide: true),
      TrinaColumn(
          title: '', field: _fIsBase, type: TrinaColumnType.text(), hide: true),
    ];
  }

  TrinaRow<dynamic> _row(Currency c, String? baseCode) {
    return TrinaRow(
      cells: {
        _fId: TrinaCell(value: c.id),
        _fIsBase: TrinaCell(value: c.isBaseCurrency.toString()),
        _fName: TrinaCell(value: '${c.name} (${c.code})'),
        _fSymbol: TrinaCell(value: c.symbol),
        // قيمة رقمية (1 عملة = X أساسية) للتحرير؛ الرندرر يعرض نص المعادلة.
        _fEquation: TrinaCell(
            value: c.isBaseCurrency || c.exchangeRate <= 0
                ? ''
                : double.parse(humanRateText(c.exchangeRate))),
        _fUpdated: TrinaCell(
            value: c.rateUpdatedOn != null ? AppDate.ymd(c.rateUpdatedOn!) : ''),
      },
    );
  }
}

class _BaseBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final color = context.semantic.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.brSm,
      ),
      child: Text(AppStrings.baseBadge,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color)),
    );
  }
}

class _CurrencyDraft {
  const _CurrencyDraft(this.code, this.name, this.symbol, this.rate, this.isBase);
  final String code;
  final String name;
  final String symbol;
  final double rate;
  final bool isBase;
}

class _CurrencyFormDialog extends StatefulWidget {
  const _CurrencyFormDialog({
    this.existing,
    this.baseCode = '',
    this.taken = const {},
  });

  final Currency? existing;
  final String baseCode;

  /// رموزُ ما هو مضافٌ أصلاً — لا يُقترح ثانيةً.
  final Set<String> taken;

  @override
  State<_CurrencyFormDialog> createState() => _CurrencyFormDialogState();
}

class _CurrencyFormDialogState extends State<_CurrencyFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.existing?.code ?? '');
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _symbol = TextEditingController(text: widget.existing?.symbol ?? '');
  // The base currency is fixed (set at registration) and can't be toggled here.
  late final bool _isBase = widget.existing?.isBaseCurrency ?? false;
  late final _rate = TextEditingController(
      text: humanRateText(widget.existing?.exchangeRate ?? 0));

  /// ما تتعامل به الصيدليات عادةً — نقرةٌ تملأ الاسم والرمزين.
  static const _common = [
    ('دولار أمريكي', 'USD', r'$'),
    ('يورو', 'EUR', '€'),
    ('ليرة تركية', 'TRY', '₺'),
    ('ريال سعودي', 'SAR', 'ر.س'),
    ('درهم إماراتي', 'AED', 'د.إ'),
  ];

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _symbol.dispose();
    _rate.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_CurrencyDraft(
      _code.text.trim(),
      _name.text.trim(),
      _symbol.text.trim(),
      _isBase ? 1 : (storedRateOf(_rate.text) ?? 0),
      _isBase,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suggestions =
        _common.where((c) => !widget.taken.contains(c.$2)).toList();
    return Dialog(
      backgroundColor: theme.colorScheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 18),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // رأس بأسلوب نوافذ ويندوز: أيقونة + عنوان + زر إغلاق صغير.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.currency_exchange_outlined,
                        color: theme.colorScheme.primary, size: 26),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                            widget.existing == null
                                ? AppStrings.addCurrency
                                : AppStrings.editCurrency,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600)),
                      ),
                    ),
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        iconSize: 16,
                        tooltip: AppStrings.close,
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.6,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.existing == null &&
                            suggestions.isNotEmpty) ...[
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              for (final (name, code, symbol) in suggestions)
                                ActionChip(
                                  label: Text(name),
                                  onPressed: () {
                                    _name.text = name;
                                    _code.text = code;
                                    _symbol.text = symbol;
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        AppTextField(
                          controller: _name,
                          label: AppStrings.currencyName,
                          isRequired: true,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? AppStrings.requiredField
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                            controller: _code, label: AppStrings.currencyCode),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                            controller: _symbol,
                            label: AppStrings.currencySymbol),
                        const SizedBox(height: AppSpacing.md),
                        if (!_isBase)
                          ListenableBuilder(
                            listenable: _name,
                            builder: (_, _) => TextFormField(
                              controller: _rate,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                    RegExp(r'^\d*\.?\d*')),
                              ],
                              decoration: InputDecoration(
                                labelText: 'كم ${widget.baseCode} يساوي 1 '
                                    '${_name.text.trim().isEmpty ? 'منها' : _name.text.trim()}؟',
                                hintText: 'مثلاً 135',
                              ),
                              // العملةُ القائمة تُعدَّل ولو بلا سعر؛ والجديدةُ
                              // لا تُضاف إلا بسعرها.
                              validator: (v) =>
                                  widget.existing != null &&
                                          (v ?? '').trim().isEmpty
                                      ? null
                                      : exchangeRateError(
                                          v ?? '', widget.baseCode),
                            ),
                          )
                        else
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(AppStrings.baseCurrencyFixedNote,
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: theme.hintColor)),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                // أزرار بحجم محتواها بدل الممتدة — أسلوب نوافذ ويندوز.
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: 96,
                      height: 32,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          textStyle: theme.textTheme.bodyMedium,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(AppStrings.cancel),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 96,
                      height: 32,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          textStyle: theme.textTheme.bodyMedium,
                        ),
                        onPressed: _submit,
                        child: const Text(AppStrings.save),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet listing a currency's exchange-rate history (newest first).
class _RateHistorySheet extends ConsumerWidget {
  const _RateHistorySheet({required this.currency, required this.baseCode});

  final Currency currency;
  final String baseCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final async = ref.watch(currencyRateHistoryProvider(currency.id));
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.sm,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${AppStrings.rateHistory} — ${currency.code}',
              style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.md),
          ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.5),
            child: async.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: LoadingState(),
              ),
              error: (e, _) => ErrorState.fromError(
                e,
                onRetry: () =>
                    ref.invalidate(currencyRateHistoryProvider(currency.id)),
              ),
              data: (list) => list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(AppStrings.noRateHistory,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: theme.hintColor)),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final e = list[i];
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.history),
                          title: Text(
                              '1 ${currency.code} = ${humanRateText(e.rate)} $baseCode'
                                  .trim()),
                          subtitle: Text(AppDate.ymdHm(e.effectiveDate)),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
