import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/presentation/widgets/report_medicine_dialog.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/buttons/app_segmented_pill.dart';
import 'package:saydaliati/shared/widgets/inputs/app_search_field.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

/// أيّ قائمة يبحث فيها المنتقي: أدوية الصيدلية، أم الكاتلوغ العام.
enum _Source { mine, catalog }

/// «اختر المادة» بقسمين — **أدويتي** و**الكاتلوغ** — كما في تطبيق الموبايل.
///
/// يعيد [Medicine] لما اختير من «أدويتي»، أو [CatalogItem] لما اختير من
/// الكاتلوغ العام، أو `null` إن أُغلق. صيدليةٌ بلا أدوية تُفتح على الكاتلوغ
/// مباشرةً: البحث في قائمةٍ فارغة لا يُجيب إلا بـ«لا يوجد».
///
/// وبحثٌ لم يجد شيئاً في «أدويتي» يعرض نتائج الكاتلوغ مكانه بدل «لا يوجد» —
/// فالصنف الذي بين يدي الصيدلي غالباً لم يُسجَّل بعد.
Future<Object?> showMedicineSourcePicker(
  BuildContext context,
  List<Medicine> medicines,
) => showDialog<Object>(
  context: context,
  builder: (_) => _SourcePickerDialog(medicines: medicines),
);

class _SourcePickerDialog extends StatefulWidget {
  const _SourcePickerDialog({required this.medicines});

  final List<Medicine> medicines;

  @override
  State<_SourcePickerDialog> createState() => _SourcePickerDialogState();
}

class _SourcePickerDialogState extends State<_SourcePickerDialog> {
  late _Source _source =
      widget.medicines.isEmpty ? _Source.catalog : _Source.mine;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final onCatalog = _source == _Source.catalog;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 600, maxHeight: size.height * 0.8),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.medication_outlined,
                      color: theme.colorScheme.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      AppStrings.selectMedicine,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    visualDensity: VisualDensity.compact,
                    tooltip: AppStrings.close,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: AppSegmentedPill<_Source>.labels(
                  options: const [
                    (_Source.mine, 'أدويتي'),
                    (_Source.catalog, 'الكاتلوغ'),
                  ],
                  selected: _source,
                  onChanged: (v) => setState(() => _source = v),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppSearchField(
                // مفتاحٌ مشترك: النصّ المكتوب يبقى عند التبديل بين القسمين.
                key: const ValueKey('source-picker-search'),
                hint: onCatalog
                    ? 'ابحث في الكاتلوغ — الاسم أو الباركود…'
                    : AppStrings.searchMedicineHint,
                initialValue: _query,
                autofocus: true,
                debounce: const Duration(milliseconds: 250),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: onCatalog
                    ? _CatalogPane(key: ValueKey(_query), query: _query)
                    : _minePane(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _minePane() {
    final theme = Theme.of(context);
    final q = _query.toLowerCase();
    final items = q.isEmpty
        ? widget.medicines
        : widget.medicines
            .where((m) =>
                m.brandName.toLowerCase().contains(q) ||
                m.brandNameArabic.contains(q) ||
                m.genericName.toLowerCase().contains(q) ||
                m.foreignName.toLowerCase().contains(q) ||
                m.barcode.toLowerCase().contains(q))
            .toList();

    if (items.isEmpty) {
      if (widget.medicines.isEmpty) {
        return const EmptyState(
          icon: Icons.medication_outlined,
          message: 'لا أدوية في «أدويتي» بعد — اختر من «الكاتلوغ» أعلاه',
        );
      }
      if (q.length >= 2) {
        // لا شيء في «أدويتي» بهذا الاسم: نتائج الكاتلوغ هنا مباشرةً.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                'ليس في «أدويتي» — نتائج من الكاتلوغ:',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: context.semantic.textSecondary),
              ),
            ),
            Expanded(child: _CatalogPane(key: ValueKey(_query), query: _query)),
          ],
        );
      }
      return const EmptyState(
          icon: Icons.search_off, message: AppStrings.noMedicines);
    }

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final m = items[i];
        final price =
            m.units.isNotEmpty ? Formatters.money(m.units.first.salePrice) : '—';
        return ListTile(
          dense: true,
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.10),
            child: Icon(Icons.medication_outlined,
                size: 18, color: theme.colorScheme.primary),
          ),
          title:
              Text(m.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: m.barcode.isEmpty ? null : Text(m.barcode),
          trailing: Text(
            price,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.primary,
            ),
          ),
          onTap: () => Navigator.of(context).pop(m),
        );
      },
    );
  }
}

/// نتائج الكاتلوغ العام: تصفّحٌ بالصفحات حين لا بحث، وبحثٌ حين يُكتب حرفان.
class _CatalogPane extends ConsumerStatefulWidget {
  const _CatalogPane({required this.query, super.key});

  final String query;

  @override
  ConsumerState<_CatalogPane> createState() => _CatalogPaneState();
}

class _CatalogPaneState extends ConsumerState<_CatalogPane> {
  static const _pageSize = 60;
  static const _minQueryLength = 2;

  final _scroll = ScrollController();
  final _items = <CatalogItem>[];
  bool _loading = false;
  bool _exhausted = false;
  Object? _error;

  bool get _browsing => widget.query.length < _minQueryLength;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      if (p.pixels >= p.maxScrollExtent - 300) _loadMore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadMore() async {
    if (_loading || _exhausted || !mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<CatalogItem> page;
      if (_browsing) {
        page = await ref
            .read(catalogLocalDataSourceProvider)
            .page(limit: _pageSize, offset: _items.length);
      } else {
        page = await ref.read(catalogSearchProvider(widget.query).future);
      }
      if (!mounted) return;
      setState(() {
        _items.addAll(page);
        _exhausted = !_browsing || page.length < _pageSize;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
        _exhausted = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;

    if (_error != null && _items.isEmpty) {
      return ErrorState.fromError(_error!, onRetry: () {
        setState(() => _exhausted = false);
        _loadMore();
      });
    }
    if (_items.isEmpty) {
      if (_loading || !_exhausted) return const LoadingState();
      return EmptyState(
        icon: Icons.search_off,
        message: 'لا يوجد في الكاتلوغ دواءٌ بهذا الاسم أو الباركود',
        actionLabel: AppStrings.reportMissing,
        onAction: () => showReportMissingMedicine(context, widget.query),
      );
    }

    return ListView.separated(
      controller: _scroll,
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
        final sub = [
          if (item.manufacturerName.trim().isNotEmpty) item.manufacturerName,
          if (item.note.trim().isNotEmpty) item.note,
        ].join(' · ');
        return ListTile(
          dense: true,
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: theme.colorScheme.tertiary.withValues(alpha: 0.10),
            child: Icon(Icons.library_books_outlined,
                size: 18, color: theme.colorScheme.tertiary),
          ),
          title: Text(item.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          subtitle: sub.isEmpty
              ? null
              : Text(sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: semantic.textSecondary)),
          trailing: item.pricePublic > 0
              ? Text(
                  '${Formatters.number(item.pricePublic)} ${item.currencySymbol}',
                  style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary),
                )
              : null,
          onTap: () => Navigator.of(context).pop(item),
        );
      },
    );
  }
}
