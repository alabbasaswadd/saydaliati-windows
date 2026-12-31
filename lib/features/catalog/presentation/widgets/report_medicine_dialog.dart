import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/errors/failure_mapper.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/domain/medicine_issue.dart';
import 'package:saydaliati/shared/widgets/buttons/app_button.dart';
import 'package:saydaliati/shared/widgets/dialogs/adaptive_modal.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/inputs/app_text_field.dart';

/// بلاغٌ عن دواءٍ لم يُعثر عليه. [query] ما كُتب في البحث: رقمٌ طويل باركودٌ
/// مُسح، وغيرُه اسم.
Future<void> showReportMissingMedicine(BuildContext context, String query) {
  final text = query.trim();
  final isBarcode = RegExp(r'^\d{6,}$').hasMatch(text);
  return _show(
    context,
    _ReportDialog(
      name: isBarcode ? '' : text,
      barcode: isBarcode ? text : '',
    ),
  );
}

/// بلاغٌ عن بيانٍ خاطئ في دواءٍ معروض. [catalogItemId] فارغٌ لدواءٍ من أدوية
/// الصيدلية، فيدلّ عليه باركودُه.
Future<void> showReportMedicineIssue(
  BuildContext context, {
  required String name,
  required String barcode,
  String? catalogItemId,
}) =>
    _show(
      context,
      _ReportDialog(
        name: name,
        barcode: barcode,
        catalogItemId: catalogItemId,
        exists: true,
      ),
    );

Future<void> _show(BuildContext context, Widget dialog) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final sent = await showAdaptiveModal<bool>(context,
      maxWidth: 520, builder: (_) => dialog);
  if (sent == true && context.mounted) {
    AppSnackbar.success(context, AppStrings.reportSent);
  }
}

class _ReportDialog extends ConsumerStatefulWidget {
  const _ReportDialog({
    required this.name,
    required this.barcode,
    this.catalogItemId,
    this.exists = false,
  });

  final String name;
  final String barcode;
  final String? catalogItemId;

  /// الدواءُ موجود والخطأُ في بياناته، لا أنه ناقص.
  final bool exists;

  @override
  ConsumerState<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends ConsumerState<_ReportDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _barcode = TextEditingController(text: widget.barcode);
  final _correct = TextEditingController();
  final _note = TextEditingController();
  final _issues = <MedicineIssue>{};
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
    _correct.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _ready => widget.exists
      ? _issues.isNotEmpty
      : _name.text.trim().isNotEmpty || _barcode.text.trim().isNotEmpty;

  Future<void> _submit() async {
    if (_busy || !_ready) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(catalogRemoteDataSourceProvider).reportIssue(
            MedicineIssueReport(
              issues: widget.exists
                  ? [for (final i in _issues) i.code]
                  : const [MedicineIssue.missingCode],
              catalogItemId: widget.catalogItemId,
              medicineName: _name.text,
              barcode: _barcode.text,
              correctValue: _correct.text,
              note: _note.text,
              source: 'برنامج ويندوز',
            ),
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
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: context.semantic.textSecondary);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.exists
                          ? AppStrings.reportIssue
                          : AppStrings.reportMissing,
                      style: theme.textTheme.titleLarge,
                    ),
                    Text(
                      widget.exists
                          ? widget.name
                          : AppStrings.reportMissingSubtitle,
                      style: muted,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.exists) ...[
                    Text(AppStrings.reportWhatIsWrong,
                        style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final issue in MedicineIssue.values)
                          FilterChip(
                            label: Text(issue.label),
                            selected: _issues.contains(issue),
                            onSelected: (on) => setState(() =>
                                on ? _issues.add(issue) : _issues.remove(issue)),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppTextField(
                      controller: _correct,
                      label: AppStrings.reportCorrectValue,
                      hint: AppStrings.reportCorrectValueHint,
                      inputFormatters: _max(200),
                    ),
                  ] else ...[
                    AppTextField(
                      controller: _name,
                      label: AppStrings.reportName,
                      inputFormatters: _max(200),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      controller: _barcode,
                      label: AppStrings.reportBarcode,
                      inputFormatters: _max(100),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _note,
                    label: AppStrings.reportNote,
                    hint: widget.exists
                        ? null
                        : AppStrings.reportMissingNoteHint,
                    maxLines: 3,
                    inputFormatters: _max(500),
                  ),
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(_error!,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: AppSpacing.lg),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton.primary(
              label: AppStrings.reportSend,
              icon: Icons.send_outlined,
              fullWidth: false,
              isLoading: _busy,
              isDisabled: !_ready,
              onPressed: _submit,
            ),
          ),
        ],
      ),
    );
  }
}
