import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/errors/failure_mapper.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/inputs/app_text_field.dart';

/// هل النصُّ باركود؟ رقمٌ طويل يُمسح، وغيرُه اسمٌ يُكتب — كما في تطبيق الهاتف.
bool looksLikeBarcode(String text) => RegExp(r'^\d{6,}$').hasMatch(text.trim());

/// بلاغٌ عن دواءٍ لم يُعثر عليه في أدوية الصيدلية ولا في الكاتلوغ العام.
/// [query] ما كُتب أو مُسح: رقمٌ طويل يملأ الباركود، وغيرُه يملأ الاسم.
///
/// يصل فريقَ التطبيق ليُضاف الدواءُ إلى الكاتلوغ — كبلاغ تطبيق الهاتف نفسه.
/// يعيد `true` إن أُرسل.
Future<bool> showReportMissingMedicine(
  BuildContext context,
  String query, {
  String source = 'برنامج ويندوز',
}) async {
  final text = query.trim();
  final isBarcode = looksLikeBarcode(text);
  final sent = await showDialog<bool>(
    context: context,
    builder: (_) => _ReportMissingDialog(
      name: isBarcode ? '' : text,
      barcode: isBarcode ? text : '',
      source: source,
    ),
  );
  if (sent == true && context.mounted) {
    AppSnackbar.success(context, 'وصل بلاغك — سنضيف الدواء إلى الكاتلوغ');
  }
  return sent == true;
}

class _ReportMissingDialog extends ConsumerStatefulWidget {
  const _ReportMissingDialog({
    required this.name,
    required this.barcode,
    required this.source,
  });

  final String name;
  final String barcode;
  final String source;

  @override
  ConsumerState<_ReportMissingDialog> createState() =>
      _ReportMissingDialogState();
}

class _ReportMissingDialogState extends ConsumerState<_ReportMissingDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _barcode = TextEditingController(text: widget.barcode);
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name.addListener(_refresh);
    _barcode.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _barcode.dispose();
    _note.dispose();
    super.dispose();
  }

  /// اسمٌ أو باركود: أحدُهما يكفي ليُعرف الدواء.
  bool get _ready =>
      _name.text.trim().isNotEmpty || _barcode.text.trim().isNotEmpty;

  Future<void> _submit() async {
    if (_busy || !_ready) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(catalogRemoteDataSourceProvider).reportMissing(
            medicineName: _name.text,
            barcode: _barcode.text,
            note: _note.text,
            source: widget.source,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = mapExceptionToFailure(e).displayMessage;
      });
    }
  }

  static List<TextInputFormatter> _max(int length) =>
      [LengthLimitingTextInputFormatter(length)];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.flag_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(child: Text('أبلغ عن دواء ناقص')),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'لم تجده في أدويتك ولا في الكاتلوغ؟ أرسل اسمه أو باركوده '
                'ونضيفه إلى الكاتلوغ.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.hintColor),
              ),
              const SizedBox(height: AppSpacing.md),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.error),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              AppTextField(
                controller: _name,
                label: 'اسم الدواء',
                inputFormatters: _max(200),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _barcode,
                label: 'الباركود',
                keyboardType: TextInputType.number,
                inputFormatters: _max(100),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _note,
                label: AppStrings.notes,
                hint: 'الشركة، العيار، أو أي تفصيل يساعدنا',
                maxLines: 3,
                inputFormatters: _max(500),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _busy || !_ready ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('إرسال البلاغ'),
        ),
      ],
    );
  }
}
