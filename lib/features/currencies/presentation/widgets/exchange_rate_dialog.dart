import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/permissions/permission_codes.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/currencies/currency_providers.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';

// السعرُ المخزَّن «كم من العملة يساوي 1 من الأساسية»، والناسُ تقول العكس:
// الدولارُ بكذا ليرة. فالشاشةُ تتكلّم لغتهم وحدها، والقلبُ هنا.

/// كم من الأساسية يساوي 1 من العملة، نصّاً يُكتب ويُقرأ. فارغٌ بلا سعر.
String humanRateText(double stored) {
  if (stored <= 0) return '';
  // القلبُ مرّتين يترك ذيلاً عشرياً لم يكتبه أحد.
  final v = 1 / stored;
  final text = v.toStringAsFixed(v >= 1 ? 2 : 6);
  return text.contains('.')
      ? text.replaceFirst(RegExp(r'\.?0+$'), '')
      : text;
}

/// ما يُرسَل إلى الخادم من النصّ المكتوب، أو `null` إن لم يكن سعراً.
double? storedRateOf(String text) {
  final v = double.tryParse(text.trim());
  return v == null || v <= 0 ? null : 1 / v;
}

/// لماذا لا يُقبل المكتوب، أو `null` إن قُبل.
String? exchangeRateError(String text, String baseCode) {
  final v = double.tryParse(text.trim());
  if (v == null || v <= 0) return AppStrings.rateEnterPositive;
  // حدُّ الخادم نفسه: ما فوقه كُتب بالليرة القديمة.
  if (v > 1000) {
    return baseCode == 'SYP'
        ? 'اكتب السعر بالليرة السورية الجديدة (أقل من 1000)'
        : 'سعر الصرف أكبر من المقبول (1000)';
  }
  return null;
}

/// من يملك تعديل السعر — كما يشترط الخادم.
bool canSetExchangeRate(WidgetRef ref) => ref
    .read(currentUserPermissionsProvider)
    .has(PermissionCodes.accountingManage);

/// يسأل عن سعر صرف [currency] ويحفظه. `true` إن حُفظ وصار مقروءاً.
///
/// [reason] — لماذا يُسأل الآن، حين لم يطلب المستخدم النافذةَ بنفسه.
Future<bool> showExchangeRateDialog(
  BuildContext context,
  Currency currency,
  Currency base, {
  String? reason,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) =>
          _RateEditDialog(currency: currency, base: base, reason: reason),
    ) ??
    false;

/// [currency] جاهزةً للاختيار: كما هي إن كان لها سعر، وإلّا يُسأل عنه أوّلاً.
/// `null` إن لم يُحدَّد — عملةٌ بلا سعر تُقيّد المئةَ دولار مئةَ ليرة.
Future<Currency?> ensureCurrencyRated(
  BuildContext context,
  WidgetRef ref,
  Currency currency,
) async {
  if (currency.isBaseCurrency || currency.exchangeRate > 0) return currency;
  final base = ref.read(baseCurrencyProvider);
  if (base == null || !canSetExchangeRate(ref)) {
    AppSnackbar.warning(
      context,
      'لا يوجد سعر صرف لـ${currency.name} — يحدّده من يملك صلاحية المحاسبة.',
    );
    return null;
  }
  final saved = await showExchangeRateDialog(context, currency, base,
      reason: 'لتستعمل ${currency.name} في الفاتورة حدّد سعر صرفه أولاً.');
  if (!saved || !context.mounted) return null;
  final rated = (ref.read(currenciesProvider).value ?? const <Currency>[])
      .where((c) => c.id == currency.id && c.exchangeRate > 0)
      .firstOrNull;
  return rated;
}

/// حوار تعديل سعر الصرف — بأسلوب نوافذ ويندوز الموحَّد بالتطبيق: رأس بأيقونة
/// + عنوان + إغلاق، معاينة فورية للفرق بين القديم والجديد، وتأكيد إضافي قبل
/// الحفظ الفعلي (التغيير يؤثر مباشرة بتسعير العمليات الجديدة).
class _RateEditDialog extends ConsumerStatefulWidget {
  const _RateEditDialog({
    required this.currency,
    required this.base,
    this.reason,
  });

  final Currency currency;
  final Currency base;
  final String? reason;

  @override
  ConsumerState<_RateEditDialog> createState() => _RateEditDialogState();
}

class _RateEditDialogState extends ConsumerState<_RateEditDialog> {
  /// السعر الحالي كما يُقرأ، وفارغٌ لعملةٍ لم يُحدَّد سعرها بعد.
  late final String _old = humanRateText(widget.currency.exchangeRate);
  late final _controller = TextEditingController(text: _old);
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;

  double? get _entered => double.tryParse(_controller.text.trim());
  double get _oldValue => double.tryParse(_old) ?? 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final entered = _entered;
    if (entered == null || entered <= 0) return;
    if (entered == _oldValue) {
      Navigator.of(context).pop(true);
      return;
    }

    // أوّلُ سعرٍ لا يغيّر شيئاً قائماً، فلا تأكيد.
    if (_old.isNotEmpty) {
      final confirmed = await showConfirmationDialog(
        context,
        title: 'تأكيد تغيير سعر الصرف',
        message: 'سيتغيّر سعر صرف ${widget.currency.code} من '
            '$_old إلى ${humanRateText(1 / entered)} '
            '${widget.base.code}.\nهذا يؤثر فوراً على تسعير العمليات الجديدة. متابعة؟',
        confirmLabel: AppStrings.confirm,
        icon: Icons.currency_exchange,
      );
      if (!confirmed || !mounted) return;
    }

    setState(() => _saving = true);
    // exchangeRate المخزَّن = وحدات هذه العملة لكل 1 أساسية، أي مقلوب القيمة
    // البشرية المُدخَلة هنا.
    final result = await ref
        .read(currencyRepositoryProvider)
        .setExchangeRate(widget.currency.id, 1 / entered);
    if (!mounted) return;

    final failure = result.fold((_) => null, (f) => f);
    if (failure != null) {
      setState(() => _saving = false);
      showFailureSnackbar(context, failure);
      return;
    }
    ref
      ..invalidate(currenciesProvider)
      ..invalidate(currencyRateHistoryProvider(widget.currency.id));
    try {
      // من فتحها ليُكمل عملاً يقرأ السعر فور إغلاقها.
      await ref.read(currenciesProvider.future);
    } catch (_) {
      // حُفظ السعر؛ وتعذّرُ إعادة القراءة تقوله الشاشاتُ نفسها.
    }
    if (!mounted) return;
    AppSnackbar.success(context, AppStrings.updatedSuccess);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entered = _entered;
    final changed = _old.isNotEmpty &&
        entered != null &&
        entered > 0 &&
        entered != _oldValue;

    return PopScope(
      canPop: !_saving,
      child: Dialog(
        backgroundColor: theme.colorScheme.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 18),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.currency_exchange,
                          color: theme.colorScheme.primary, size: 26),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('سعر صرف ${widget.currency.name}',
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
                          onPressed:
                              _saving ? null : () => Navigator.of(context).pop(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    widget.reason ??
                        (_old.isEmpty
                            ? 'يُستعمل في الفواتير والأسعار الجديدة، وتعدّله متى تغيّر.'
                            : 'السعر الحالي: 1 ${widget.currency.code} = '
                                '$_old ${widget.base.code}'),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.hintColor),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _controller,
                    autofocus: true,
                    enabled: !_saving,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText:
                          'كم ${widget.base.code} يساوي 1 ${widget.currency.name}؟',
                      hintText: 'مثلاً 135',
                      prefixIcon: const Icon(Icons.price_change_outlined),
                    ),
                    validator: (v) => exchangeRateError(v ?? '', widget.base.code),
                    onFieldSubmitted: (_) => _saving ? null : _save(),
                  ),
                  if (changed) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm, vertical: 8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.08),
                        borderRadius: AppRadius.brSm,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            entered > _oldValue
                                ? Icons.trending_up
                                : Icons.trending_down,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '$_old ← ${humanRateText(1 / entered)} ${widget.base.code}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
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
                          onPressed:
                              _saving ? null : () => Navigator.of(context).pop(),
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
                          onPressed: _saving ? null : _save,
                          child: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Text(AppStrings.save),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
