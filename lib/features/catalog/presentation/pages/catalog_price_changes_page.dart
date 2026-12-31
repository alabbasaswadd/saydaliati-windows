import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/domain/catalog_price_change.dart';
import 'package:saydaliati/features/catalog/domain/price_change_period.dart';
import 'package:saydaliati/features/catalog/presentation/catalog_price_changes_pdf.dart';
import 'package:saydaliati/features/catalog/presentation/pages/catalog_detail_page.dart';
import 'package:saydaliati/features/settings/report_pharmacy_name.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/buttons/app_segmented_pill.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/inputs/app_search_field.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

/// تغيّرات الأسعار — ما غيّرته نشرة الأسعار الوطنية: كل دواء تحرّك سعره،
/// وكل دواء دخل النشرة، بالسعر قبل وبعد. منقولة من تطبيق الموبايل بجدولٍ
/// يناسب سطح المكتب.
///
/// تُفتح على **اليوم** لأنه السؤال الذي تُفتح به، وتتبدّل الفترة إلى هذا
/// الأسبوع أو هذا الشهر أو أيّ شهرٍ من الأشهر التي يحتفظ بها الخادم.
/// على الخادم وحده عمداً: السجلّ يُقصّ يومياً، فنسخةٌ محلية تكذب.
class CatalogPriceChangesPage extends ConsumerStatefulWidget {
  const CatalogPriceChangesPage({super.key});

  @override
  ConsumerState<CatalogPriceChangesPage> createState() =>
      _CatalogPriceChangesPageState();
}

class _CatalogPriceChangesPageState
    extends ConsumerState<CatalogPriceChangesPage> {
  static const int _pageSize = 100;
  static const int _monthsKept = 12;

  String _query = '';

  /// `null` = الكل، 2 = تغيّر سعر، 1 = صنف جديد.
  int? _changeType;
  PriceChangePeriod _period = PriceChangePeriod.today();

  final _scroll = ScrollController();
  final List<CatalogPriceChange> _items = [];
  int _total = 0;
  bool _loading = false;
  bool _done = false;
  bool _initialized = false;
  bool _exporting = false;
  Object? _error;

  /// رقم الطلب الجاري — ردٌّ متأخر لفلترٍ سابق يُهمَل بدل أن يُخلَط بالجديد.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    unawaited(_loadMore());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_error != null) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 400) {
      unawaited(_loadMore());
    }
  }

  Future<PagedPage> _fetch(int offset, {int limit = _pageSize}) async {
    final page = await ref.read(catalogRemoteDataSourceProvider).priceChanges(
          changeType: _changeType,
          search: _query.isEmpty ? null : _query,
          fromUtcIso: _period.fromUtcIso,
          toUtcIso: _period.toUtcIso,
          limit: limit,
          offset: offset,
        );
    return PagedPage(page.items, page.totalCount, page.hasMore);
  }

  Future<void> _loadMore() async {
    if (_loading || _done) return;
    final gen = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _fetch(_items.length);
      if (!mounted || gen != _generation) return;
      setState(() {
        _items.addAll(page.items);
        _total = page.total;
        if (page.items.isEmpty || !page.hasMore) _done = true;
        _loading = false;
        _initialized = true;
      });
    } catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
        _initialized = true;
      });
    }
  }

  /// يبدأ من جديد بعد تغيير أي فلتر.
  Future<void> _reload() async {
    setState(() {
      _generation++;
      _items.clear();
      _total = 0;
      _done = false;
      _loading = false;
      _error = null;
      _initialized = false;
    });
    await _loadMore();
  }

  Future<void> _open(CatalogPriceChange change) async {
    try {
      final item = await ref
          .read(catalogRemoteDataSourceProvider)
          .byId(change.catalogItemId);
      if (!mounted) return;
      if (item == null) {
        AppSnackbar.warning(context, 'هذا الدواء لم يعد في الكاتلوغ');
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => CatalogDetailPage(item: item)));
    } catch (_) {
      if (mounted) AppSnackbar.error(context, 'تعذّر فتح الدواء');
    }
  }

  /// يصدّر **كل** صفوف الفترة والفلتر الحاليين لا المعروض منها فقط — حتى
  /// سقفٍ معقول يحمي من ملفٍ بآلاف الصفحات.
  Future<void> _exportPdf() async {
    if (_exporting) return;
    if (!planAllows(context, PlanKeys.export)) return;
    setState(() => _exporting = true);
    try {
      const cap = 3000;
      final all = <CatalogPriceChange>[..._items];
      while (all.length < _total && all.length < cap) {
        final page = await _fetch(all.length, limit: 500);
        if (page.items.isEmpty) break;
        all.addAll(page.items);
      }
      if (all.isEmpty) {
        if (mounted) AppSnackbar.warning(context, 'لا تغيّرات لتصديرها');
        return;
      }
      await shareCatalogPriceChangesPdf(all,
          pharmacyName: await ref.read(reportPharmacyNameProvider)(),
          periodLabel: _period.label);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, failureWithContext('تعذّر إنشاء الملف', e));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final periods = <PriceChangePeriod>[
      PriceChangePeriod.today(),
      PriceChangePeriod.thisWeek(),
      PriceChangePeriod.thisMonth(),
      ...PriceChangePeriod.recentMonths(_monthsKept).skip(1),
    ];
    // مفتاحٌ نصّي ثابت: كائنات الفترة تُبنى من جديد مع كل بناء فلا تتساوى.
    String keyOf(PriceChangePeriod p) =>
        '${p.kind.name}|${p.start.toIso8601String()}';
    final byKey = {for (final p in periods) keyOf(p): p};

    return Scaffold(
      appBar: AppBar(
        title: const Text('تغيّرات الأسعار'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _reload,
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: FilledButton.icon(
              onPressed: _exporting ? null : _exportPdf,
              icon: _exporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('PDF'),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 320,
                  child: AppSearchField(
                    hint: 'ابحث باسم الدواء أو الشركة…',
                    debounce: const Duration(milliseconds: 350),
                    onChanged: (v) {
                      _query = v.trim();
                      unawaited(_reload());
                    },
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<String>(
                    initialValue: byKey.containsKey(keyOf(_period))
                        ? keyOf(_period)
                        : keyOf(periods.first),
                    isDense: true,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      isDense: true,
                      prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    items: [
                      for (final p in periods)
                        DropdownMenuItem(value: keyOf(p), child: Text(p.label)),
                    ],
                    onChanged: (k) {
                      final p = byKey[k];
                      if (p == null) return;
                      _period = p;
                      unawaited(_reload());
                    },
                  ),
                ),
                AppSegmentedPill<int>.labels(
                  options: const [
                    (0, 'الكل'),
                    (2, 'تغيّر سعر'),
                    (1, 'أصناف جديدة'),
                  ],
                  selected: _changeType ?? 0,
                  onChanged: (v) {
                    _changeType = v == 0 ? null : v;
                    unawaited(_reload());
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '${Formatters.integer(_total)} تغيير · ${_period.label} · الأحدث أولاً',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (!_initialized) return const LoadingState(message: AppStrings.loading);
    if (_items.isEmpty && _error != null) {
      return ErrorState.fromError(_error!, onRetry: _reload);
    }
    if (_items.isEmpty) {
      return EmptyState(
        icon: Icons.price_change_outlined,
        message: _query.isEmpty && _changeType == null
            ? 'لا تغيّرات في الأسعار — ${_period.label}'
            : 'لا نتائج تطابق البحث',
      );
    }
    final theme = Theme.of(context);
    final head = theme.textTheme.labelLarge
        ?.copyWith(color: theme.hintColor, fontWeight: FontWeight.w600);
    final hasFooter = !_done || _error != null;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: theme.colorScheme.surfaceContainerHighest
                .withValues(alpha: 0.5),
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            child: Row(
              children: [
                Expanded(flex: 4, child: Text('الدواء', style: head)),
                Expanded(flex: 3, child: Text('الشركة', style: head)),
                SizedBox(
                    width: 140,
                    child: Text('السعر قبل',
                        textAlign: TextAlign.end, style: head)),
                SizedBox(
                    width: 140,
                    child: Text('السعر بعد',
                        textAlign: TextAlign.end, style: head)),
                SizedBox(
                    width: 110,
                    child: Text('التغيّر',
                        textAlign: TextAlign.center, style: head)),
                SizedBox(
                    width: 110,
                    child: Text('التاريخ',
                        textAlign: TextAlign.center, style: head)),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              controller: _scroll,
              itemCount: _items.length + (hasFooter ? 1 : 0),
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                if (i >= _items.length) return _footer();
                return _row(_items[i]);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(CatalogPriceChange c) {
    final theme = Theme.of(context);
    final up = Colors.red.shade700;
    final down = Colors.green.shade700;
    final pct = c.changePercent;
    final Widget badge;
    if (c.isAdded) {
      badge = _Pill(text: 'جديد', color: theme.colorScheme.primary);
    } else if (pct == null) {
      badge = const SizedBox.shrink();
    } else {
      badge = _Pill(
        text: '${pct > 0 ? '▲' : pct < 0 ? '▼' : ''} '
            '${pct.abs().toStringAsFixed(1)}%',
        color: c.rose ? up : (c.fell ? down : theme.hintColor),
      );
    }
    String money(double? v) =>
        v == null ? '—' : '${Formatters.number(v)} ${c.currencySymbol}';

    return InkWell(
      onTap: () => _open(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(c.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  if (c.brandNameArabic.trim().isNotEmpty &&
                      c.brandNameArabic.trim() != c.displayName)
                    Text(c.brandNameArabic,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.hintColor)),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(c.manufacturerName,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            SizedBox(
              width: 140,
              child: Text(money(c.oldPrice),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.hintColor,
                      decoration: c.oldPrice == null
                          ? null
                          : TextDecoration.lineThrough)),
            ),
            SizedBox(
              width: 140,
              child: Text(money(c.newPrice),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ),
            SizedBox(width: 110, child: Center(child: badge)),
            SizedBox(
              width: 110,
              child: Text(AppDate.ymd(c.changedOn),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }

  Widget _footer() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Center(
          child: TextButton.icon(
            onPressed: _loadMore,
            icon: const Icon(Icons.refresh),
            label: const Text(AppStrings.retry),
          ),
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.all(AppSpacing.md),
      child: LoadingState.compact(),
    );
  }
}

/// صفحةٌ مقروءة من السجلّ — ما يحتاجه العرض فقط.
class PagedPage {
  const PagedPage(this.items, this.total, this.hasMore);
  final List<CatalogPriceChange> items;
  final int total;
  final bool hasMore;
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w700, fontSize: 12)),
      );
}
