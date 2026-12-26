import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:saydaliati/core/config/app_version.dart';
import 'package:saydaliati/core/update/app_update.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';

/// نافذة التحديث — كما في الموبايل: تُنزِّل المُثبِّت بشريط تقدّم، ثم تُشغّله
/// وتُغلق التطبيق ليُستبدَل ويُعاد فتحه.
///
/// التحديث الاختياري يُؤجَّل بـ«لاحقاً» قبل بدء التنزيل؛ والإجباري لا يُغلَق.
/// والنقر خارجها لا يُغلقها في الحالتين، وأثناء التنزيل لا تُغلَق حتى ينتهي
/// أو يُلغى.
Future<void> showUpdateDialog(
  BuildContext context,
  AppVersionInfo info, {
  required bool mandatory,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _UpdateDialog(info: info, mandatory: mandatory),
);

enum _Phase { idle, downloading, installing, error }

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.info, required this.mandatory});

  final AppVersionInfo info;
  final bool mandatory;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  _Phase _phase = _Phase.idle;
  int _received = 0;
  int _total = 0;
  String? _error;
  CancelToken? _cancel;

  double? get _pct => _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;
  String _mb(int b) => (b / 1048576).toStringAsFixed(1);

  Future<void> _start() async {
    setState(() {
      _phase = _Phase.downloading;
      _error = null;
      _received = 0;
      _total = 0;
    });
    _cancel = CancelToken();
    try {
      final path = await downloadInstaller(
        widget.info,
        cancelToken: _cancel,
        onProgress: (r, t) {
          if (mounted) {
            setState(() {
              _received = r;
              _total = t;
            });
          }
        },
      );
      if (!mounted) return;
      setState(() => _phase = _Phase.installing);
      await runInstallerAndExit(path);
    } catch (e) {
      if (!mounted) return;
      if (e is DioException && CancelToken.isCancel(e)) {
        setState(() => _phase = _Phase.idle);
        return;
      }
      setState(() {
        _phase = _Phase.error;
        _error = e is StateError ? e.message : failureWithContext('تعذّر تنزيل التحديث', e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = widget.info;
    final busy = _phase == _Phase.downloading || _phase == _Phase.installing;

    return PopScope(
      canPop: !widget.mandatory && !busy,
      child: AlertDialog(
        icon: Icon(
          Icons.system_update_alt,
          size: 36,
          color: theme.colorScheme.primary,
        ),
        title: Text(widget.mandatory ? 'تحديث مطلوب' : 'يتوفّر تحديث جديد'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'الإصدار ${info.versionName} متاح — لديك $kAppVersionName.',
                style: theme.textTheme.bodyLarge,
              ),
              if (widget.mandatory) ...[
                const SizedBox(height: 6),
                Text(
                  'هذا الإصدار مطلوب لمتابعة العمل مع الخادم.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              if (info.notes.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('الجديد:', style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: SingleChildScrollView(
                    child: Text(info.notes, style: theme.textTheme.bodyMedium),
                  ),
                ),
              ],
              if (_phase == _Phase.downloading) ...[
                const SizedBox(height: 16),
                LinearProgressIndicator(value: _pct),
                const SizedBox(height: 6),
                Text(
                  _total > 0
                      ? '${_mb(_received)} / ${_mb(_total)} م.ب'
                      : 'جارٍ التنزيل…',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (_phase == _Phase.installing) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
                const SizedBox(height: 6),
                Text(
                  'جارٍ التثبيت — سيُغلق التطبيق ويُعاد فتحه.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (_phase == _Phase.error) ...[
                const SizedBox(height: 12),
                Text(
                  _error ?? '',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (_phase == _Phase.downloading)
            TextButton(
              onPressed: () => _cancel?.cancel(),
              child: const Text('إلغاء'),
            )
          else if (!widget.mandatory && !busy)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('لاحقاً'),
            ),
          if (!busy)
            FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.download),
              label: Text(
                _phase == _Phase.error ? 'إعادة المحاولة' : 'تحديث الآن',
              ),
            ),
        ],
      ),
    );
  }
}
