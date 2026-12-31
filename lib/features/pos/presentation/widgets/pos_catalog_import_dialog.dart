import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_breakpoints.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/presentation/widgets/report_medicine_dialog.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/inputs/app_search_field.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

/// منتقي دواءٍ من **الكاتلوغ العام** — يعيد المختار، أو `null` إن أُغلق.
///
/// يُفتَح من زرّ «استيراد من الكاتلوغ» في نقطة البيع، ويبدأ **بعرض الكاتلوغ
/// كلّه** لا بسطرٍ فارغ يطلب الكتابة: مَن لا يعرف الاسم بالضبط يتصفّح، ومَن
/// يعرفه يكتبه. وشاشةُ البداية الفارغة كانت تُلزم الجميع بالطريق الثاني.
///
/// والعرض **بالصفحات**: الكاتلوغ ٢٢ ألف مدخل، وقراءتها دفعةً واحدة تُجمّد
/// النافذة ثوانيَ عند كل فتح. تُقرأ [_pageSize] وتُستَزاد عند بلوغ آخر
/// القائمة.
/// [onPick] يُنفّذ الإضافة ويعيد `true` إن تمّت. والنافذة **تبقى مفتوحة**
/// بعده: مَن يملأ مخزوناً جديداً يُضيف عشرين دواءً لا واحداً، وإغلاقُ
/// القائمة بعد كلٍّ منها كان يعني إعادة فتحها والتمرير إلى الموضع نفسه
/// عشرين مرّة. والمُضاف يُعلَّم فلا يُضاف مرّتين.
Future<void> showPosCatalogImportDialog(
  BuildContext context, {
  required Future<bool> Function(CatalogItem) onPick,
  String? initialQuery,
  bool closeOnPick = false,
}) => showDialog<void>(
  context: context,
  builder: (_) => _CatalogImportDialog(
    initialQuery: initialQuery,
    onPick: onPick,
    closeOnPick: closeOnPick,
  ),
);

class _CatalogImportDialog extends ConsumerStatefulWidget {
  const _CatalogImportDialog({
    required this.onPick,
    this.initialQuery,
    this.closeOnPick = false,
  });

  final Future<bool> Function(CatalogItem) onPick;
  final String? initialQuery;

  /// يُغلَق بعد أوّل اختيارٍ ناجح — لشاشةٍ تعالج صنفاً واحداً في كل مرّة
  /// (الجرد). وإلا تبقى مفتوحةً لإضافة عدّة أصناف (الفاتورة، نقطة البيع).
  final bool closeOnPick;

  @override
  ConsumerState<_CatalogImportDialog> createState() =>
      _CatalogImportDialogState();
}

class _CatalogImportDialogState extends ConsumerState<_CatalogImportDialog> {
  static const _pageSize = 60;

  /// حرفٌ واحد يُعيد ألوفاً لا تُقرأ؛ وحرفان يُضيّقان بما يكفي.
  static const _minQueryLength = 2;

  final _scrollController = ScrollController();

  late String _query = (widget.initialQuery ?? '').trim();

  final _items = <CatalogItem>[];

  /// أصنافٌ أُضيفت في هذه الجلسة — تُعلَّم فلا تُضاف مرّتين فيُنشأ دواءان
  /// لمادةٍ واحدة.
  final _added = <String>{};

  /// الصنف الجاري إضافته — يُعطَّل سطرُه وحده لا القائمة كلّها.
  String? _busyId;
  bool _loading = false;
  bool _exhausted = false;
  Object? _error;

  bool get _browsing => _query.length < _minQueryLength;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    // قبل النهاية بشاشةٍ تقريباً: تصل الصفحة التالية قبل أن يصطدم المستخدم
    // بقاعٍ فارغ.
    if (position.pixels >= position.maxScrollExtent - 300) _loadMore();
  }

  /// يقرأ صفحةً أخرى — تصفّحاً أو بحثاً.
  ///
  /// البحث يُرجَع دفعةً واحدة (مُقيَّد بـ100 في المصدر)، فيُعلَّم مُستنفَداً
  /// فور وصوله ولا يُستَزاد.
  Future<void> _loadMore() async {
    if (_loading || _exhausted || !mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final local = ref.read(catalogLocalDataSourceProvider);
      final List<CatalogItem> page;
      if (_browsing) {
        page = await local.page(limit: _pageSize, offset: _items.length);
      } else {
        page = await ref.read(catalogSearchProvider(_query).future);
      }
      if (!mounted) return;
      setState(() {
        if (_browsing) {
          _items.addAll(page);
          _exhausted = page.length < _pageSize;
        } else {
          _items
            ..clear()
            ..addAll(page);
          _exhausted = true;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
        // لا تُعاد المحاولة تلقائياً عند كل تمرير — الزرّ بيد المستخدم.
        _exhausted = true;
      });
    }
  }

  void _onQueryChanged(String raw) {
    final next = raw.trim();
    if (next == _query) return;
    setState(() {
      _query = next;
      _items.clear();
      _exhausted = false;
      _error = null;
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;
    // حجمٌ نسبيّ من النافذة لا ثابت، بسقفٍ يُبقي القائمة مقروءة على
    // الشاشات العريضة.
    final window = MediaQuery.sizeOf(context);

    return Dialog(
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: (window.width * 0.9).clamp(0, AppBreakpoints.maxFormWidth),
          maxHeight: window.height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.library_books_outlined,
                    color: theme.colorScheme.primary,
                    size: AppSizes.iconMd,
                  ),
                  AppSpacing.hSm,
                  Expanded(
                    child: Text(
                      'استيراد من الكاتلوغ العام',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    iconSize: AppSizes.iconSm,
                    tooltip: AppStrings.close,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              AppSpacing.vSm,
              AppSearchField(
                hint: 'اسم الدواء أو الباركود…',
                initialValue: _query,
                autofocus: true,
                debounce: const Duration(milliseconds: 250),
                onChanged: _onQueryChanged,
              ),
              AppSpacing.vSm,
              Text(
                _browsing
                    ? 'تصفّح الكاتلوغ — انقر دواءً لإضافته وتحديد كميتك منه'
                    : 'نتائج البحث عن «$_query»',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: semantic.textSecondary,
                ),
              ),
              AppSpacing.vSm,
              Expanded(child: _results(semantic)),
            ],
          ),
        ),
      ),
    );
  }

  /// يُضيف صنفاً ويُبقي القائمة مكانها.
  Future<void> _add(CatalogItem item) async {
    if (_added.contains(item.id) || _busyId != null) return;
    setState(() => _busyId = item.id);
    final ok = await widget.onPick(item);
    if (!mounted) return;
    if (ok && widget.closeOnPick) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busyId = null;
      if (ok) _added.add(item.id);
    });
  }

  Widget _results(AppSemanticColors semantic) {
    if (_error != null && _items.isEmpty) {
      return ErrorState.fromError(
        _error!,
        onRetry: () {
          setState(() => _exhausted = false);
          _loadMore();
        },
      );
    }
    if (_items.isEmpty) {
      if (_loading) return const LoadingState();
      return EmptyState(
        message: 'لا يوجد في الكاتلوغ دواءٌ بهذا الاسم أو الباركود',
        icon: Icons.search_off,
        actionLabel: AppStrings.reportMissing,
        onAction: () => showReportMissingMedicine(context, _query),
      );
    }

    return ListView.separated(
      controller: _scrollController,
      // سطرٌ زائد في الذيل حين ما زال ثمّة مزيد: هو مؤشّر التحميل.
      itemCount: _items.length + (_exhausted ? 0 : 1),
      separatorBuilder: (_, _) => Divider(height: 1, color: semantic.border),
      itemBuilder: (_, i) {
        if (i >= _items.length) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: LoadingState.compact(),
          );
        }
        final item = _items[i];
        return _ItemTile(
          item: item,
          added: _added.contains(item.id),
          busy: _busyId == item.id,
          onTap: _busyId != null ? null : () => _add(item),
        );
      },
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.item,
    required this.added,
    required this.busy,
    required this.onTap,
  });

  final CatalogItem item;
  final bool added;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;
    final price = item.pricePublic;

    return ListTile(
      onTap: onTap,
      dense: true,
      title: Text(
        item.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        [
          if (item.manufacturerName.trim().isNotEmpty) item.manufacturerName,
          if (item.note.trim().isNotEmpty) item.note,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall?.copyWith(
          color: semantic.textSecondary,
        ),
      ),
      enabled: !added && !busy,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (price > 0)
            Text(
              '${Formatters.number(price)} ${item.currencySymbol}',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: added
                    ? semantic.textSecondary
                    : theme.colorScheme.primary,
              ),
            ),
          AppSpacing.hSm,
          if (busy)
            const SizedBox(
              width: AppSizes.iconMd,
              height: AppSizes.iconMd,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(
              added ? Icons.check_circle : Icons.add_circle_outline,
              size: AppSizes.iconMd,
              color: added ? semantic.success : theme.colorScheme.primary,
            ),
        ],
      ),
    );
  }
}
