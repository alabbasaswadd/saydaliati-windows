import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/presentation/report_missing_medicine_dialog.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/pos/pos_providers.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_product_card.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/features/settings/sale_stock_settings.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/shortages/shortages.dart';
import 'package:saydaliati/features/stock/domain/entities/stock.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/features/stocks/presentation/create_opening_batches.dart';
import 'package:saydaliati/features/stocks/presentation/widgets/adjust_stock_dialog.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/inputs/app_search_field.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

/// لوحة الكاتلوغ — بحث، ترتيبٌ بالكمية، وشبكة كروت.
///
/// البحث فوق الشبكة لا في شريط الأدوات: هو العمل نفسه لا إعدادَ عملٍ، وموضعه
/// فوق ما يُصفّيه يجعل أثر الكتابة مرئياً في المكان الذي تنظر إليه العين.
///
/// والترتيب بالكمية لا بالاسم: الرفّ يُقرأ بما فيه. الأكثرُ وفرةً أوّلاً حتى
/// يقع تحت اليد ما يُباع فعلاً، ويُقلَب الاتّجاه بنقرةٍ حين يكون المقصود
/// النواقصَ لا المتوفّر.
///
/// الشبكة بعرض كرتٍ أدنى لا بعدد أعمدة ثابت: الشاشة بين 1366 و1920، ولوحة
/// الفاتورة نفسها قابلة للسحب — فعددُ الأعمدة يتغيّر مرّتين قبل أن تستقرّ
/// الشاشة، وتثبيتُه كان يُنتج كروتاً ممطوطة أو مزدحمة عند كل سحب.
class PosCatalogPanel extends ConsumerStatefulWidget {
  const PosCatalogPanel({
    required this.currencyCode,
    required this.priceOf,
    required this.onInvoice,
    required this.onPick,
    required this.onImport,
    required this.onScanMiss,
    super.key,
  });

  /// رمز عملة الفاتورة المختارة — يُعرَض على الكروت.
  final String currencyCode;

  /// سعر الدواء بعملة الفاتورة (التحويل يملكه الأب، فالكرت لا يعرف العملات).
  final double Function(Medicine) priceOf;

  /// معرّف الدواء ← كميّته على **الفاتورة المفتوحة الآن**.
  ///
  /// بها تُرسَم حالة «مُختار» على الكرت. تأتي من اللسان النشط لا من الكاتلوغ:
  /// الرفّ واحدٌ والفواتير عدّة، فما هو «مُختار» يتبدّل بتبديل اللسان.
  final Map<String, double> onInvoice;

  final ValueChanged<Medicine> onPick;

  /// يفتح مسارَ «وجدناه في الكاتلوغ»: تأكيدٌ ثمّ كميةُ أول المدّة، ثمّ
  /// يُضاف الدواء المُنشأ إلى الفاتورة. يملكه الأب لأنه ينتهي بسطرٍ عليها.
  ///
  /// [query] يُملأ به حقلُ بحث الكاتلوغ، و[barcode] يُلحَق بالدواء الجديد إن
  /// لم يكن للمدخل باركودٌ خاصّ به.
  final Future<void> Function({String? query, String? barcode}) onImport;

  /// باركودٌ مُسح وليس في أدوية الصيدلية: يجلبه الأبُ من الكاتلوغ العام إلى
  /// «أدويتي» ويضعه على الفاتورة، أو يعرض الإبلاغ عن دواءٍ ناقص. يعيد `true`
  /// إن عولجت المسحة، فيُفرَّغ الحقلُ للمسحة التالية.
  final Future<bool> Function(String barcode) onScanMiss;

  @override
  ConsumerState<PosCatalogPanel> createState() => _PosCatalogPanelState();
}

class _PosCatalogPanelState extends ConsumerState<PosCatalogPanel> {
  String _query = '';

  /// اتّجاه الترتيب بالكمية — الأكثر أوّلاً افتراضاً.
  bool _descending = true;

  /// نافذةُ تجميع الكتابة: الحرفُ لا يُصفّي وحدَه بل مع ما يليه — كتابةُ
  /// «باراسيتامول» كانت 12 تصفيةً وفرزاً كاملاً للكاتلوغ (أ7).
  static const Duration _debounceWindow = Duration(milliseconds: 180);
  Timer? _searchDebounce;

  // ── مذكّراتُ المسار الساخن (أ7): البناء يتكرّر مع كل حرفٍ وكل تعديل
  // كمية وكل نقرة إضافة، وكانت التصفيةُ (toLowerCase لأربعة حقول × كل
  // دواء) والفرزُ الكامل يُعادان في كلٍّ منها. المفاتيحُ تُبنى مرةً لكل
  // نسخة كاتلوغ، والنتيجةُ تُعاد بعينها ما لم يتغيّر مُدخلٌ من مدخلاتها.
  List<Medicine>? _keysSource;
  List<String>? _searchKeys;
  List<Stock>? _availSource;
  Map<String, double>? _availCache;
  List<Medicine>? _resultCache;
  int? _resultKey;

  /// يملكه هذا الصفّ ليُفرَّغ الحقلُ بعد مسحةٍ عولجت: القارئُ يكتب في الحقل
  /// نفسه، ورقمٌ باقٍ فيه يلتصق بالمسحة التالية.
  final _searchCtrl = TextEditingController();

  /// مسحةٌ تُعالَج الآن — القارئُ السريع لا يُدخل ثانيةً فوقها.
  bool _scanBusy = false;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchCtrl.clear();
    if (_query.isNotEmpty) setState(() => _query = '');
  }

  /// Enter في حقل البحث — وهو ما يُنهي به قارئُ الباركود كلَّ مسحة.
  ///
  ///  • باركودٌ من أدوية الصيدلية ← سطرٌ على الفاتورة فوراً.
  ///  • باركودٌ ليس فيها ← [PosCatalogPanel.onScanMiss]: من الكاتلوغ العام
  ///    إلى «أدويتي» ثم الفاتورة، أو الإبلاغ عن دواءٍ ناقص.
  ///  • اسمٌ ضيّق البحثَ إلى دواءٍ واحد ← ذلك الدواء.
  ///
  /// والحقلُ يُفرَّغ بعد كل مسحةٍ عولجت، فتتلاحق المسحات بلا لمس لوحة المفاتيح.
  Future<void> _onSubmitted(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _scanBusy) return;
    final items = ref.read(medicineCatalogProvider).value;
    if (items == null) return;

    final match = items.findByBarcode(text);
    if (match != null) {
      widget.onPick(match);
      _clearSearch();
      return;
    }

    if (!looksLikeBarcode(text)) {
      final q = text.toLowerCase();
      final hits = [
        for (final m in items)
          if ('${m.displayName}${m.brandName}${m.genericName}'
              .toLowerCase()
              .contains(q))
            m,
      ];
      if (hits.length == 1) {
        widget.onPick(hits.single);
        _clearSearch();
      }
      return;
    }

    setState(() => _scanBusy = true);
    try {
      if (await widget.onScanMiss(text) && mounted) _clearSearch();
    } finally {
      if (mounted) setState(() => _scanBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final catalog = ref.watch(medicineCatalogProvider);
    final available = _availabilityByMedicine();
    // تصفيةٌ واحدة لعدّاد النتائج وللشبكة معاً: الكاتلوغ يبلغ آلاف الأصناف،
    // ومسحُه مرّتين في كل ضغطة حرفٍ يُحَسّ في سرعة الكتابة.
    final items = catalog.value;
    final filtered = items == null ? null : _filter(items, available);

    return ColoredBox(
      color: pos.catalogBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            // لوحةٌ ضيّقة (نافذة 1024 بقائمةٍ جانبية موسَّعة وفاتورةٍ بأسطر)
            // كانت تفيض: العدّادُ وزرُّ الترتيب بعرضهما الثابت لا يتّسعان
            // بجانب الحقل. فيها يصير الترتيبُ سهماً ويُخفى العدّاد، ويبقى
            // للبحث — أهمِّ ما في اللوحة — عرضٌ يُكتب فيه.
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 420;
                return Row(
                  children: [
                    Expanded(
                      // الحقل يأخذ مظهرَ الشاشة لا مظهرَ النماذج: أبيضُ على
                      // أرضيةٍ رمادية بحدٍّ يخضرّ عند التركيز. والتجاوز بالثيم
                      // لا بودجةٍ جديدة — فمنطق البحث والمسح يبقى في مكانٍ واحد
                      // تشترك فيه الشاشات كلّها.
                      child: Theme(
                        data: Theme.of(
                          context,
                        ).copyWith(inputDecorationTheme: pos.searchFieldTheme),
                        child: AppSearchField(
                          hint: 'ابحث باسم الدواء أو الباركود…',
                          autofocus: true,
                          controller: _searchCtrl,
                          onChanged: _onQueryChanged,
                          onSubmitted: _onSubmitted,
                        ),
                      ),
                    ),
                    // الترتيب بجانب العدّاد: كلاهما يصف الشبكةَ لا يُغيّر عملاً
                    // آخر، وصفٌّ واحد يجمعهما يُبقي ارتفاع الشبكة كما هو.
                    AppSpacing.hMd,
                    _SortToggle(
                      descending: _descending,
                      compact: narrow,
                      onToggle: () =>
                          setState(() => _descending = !_descending),
                    ),
                    // عدّاد النتائج بجانب الحقل لا تحته: العرض متوفّر في لوحة
                    // الكاتلوغ والارتفاع ليس كذلك، وسطرٌ كامل لرقمٍ واحد كان
                    // يأكل صفّ كروتٍ من الشبكة.
                    if (filtered != null && !narrow) ...[
                      AppSpacing.hMd,
                      _ResultCount(count: filtered.length),
                    ],
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: catalog.when(
              loading: () => const LoadingState(),
              error: (e, _) => ErrorState.fromError(
                e,
                onRetry: () => ref.invalidate(medicineCatalogProvider),
              ),
              // انتقالٌ هادئ واحد لا انزلاقةٌ باتجاه: القديمة تخفت
              // والجديدة تظهر مع تقرّبٍ طفيف. يقول «هذه قائمة أخرى» بلا
              // أن يُحرّك شيئاً عبر الشاشة — وقلبُ الترتيب يُعيد رصفَ
              // الشبكة كلِّها، فبلا إشارةٍ تقول إنّ شيئاً تغيّر يبدو
              // القلبُ وكأنّ الكروت تبدّلت من تلقائها.
              data: (_) => ClipRect(
                child: AnimatedSwitcher(
                  duration: PosMotion.panelSwitch,
                  switchInCurve: PosMotion.curve,
                  switchOutCurve: PosMotion.curve,
                  // الداخلة فوق الخارجة: تبادُلُ الطبقتين في المنتصف
                  // (السلوك الافتراضي) يُظهر وميضاً عند التقاطع.
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, ?current],
                  ),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      // ٩٨٪ لا أقلّ: تقرّبٌ يُحَسّ ولا يُرى كقفزة حجم.
                      scale: Tween<double>(begin: 0.98, end: 1).animate(
                        CurvedAnimation(
                          parent: animation,
                          curve: PosMotion.curve,
                        ),
                      ),
                      child: child,
                    ),
                  ),
                  // المفتاح هو اتّجاه الترتيب لا المحتوى: بلا مفتاحٍ يرى
                  // المبدّل الشبكةَ نفسها فلا يُحرّك شيئاً.
                  child: KeyedSubtree(
                    key: ValueKey(_descending),
                    child: _grid(filtered ?? const [], available),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── البحث ────────────────────────────────────────────────────────────────

  /// كتابةٌ في البحث.
  ///
  /// مسحٌ لم يُصب أدويتي لا يفتح نافذةً من تلقائه: كانت «هذا الدواء ليس في
  /// مخزونك» تقفز مع كل علبةٍ غير مسجَّلة وتقطع البيع. النتيجة الفارغة تقول
  /// ذلك في مكانها، وزرّ «ابحث في الكاتلوغ العام» تحتها لمن أراده.
  void _onQueryChanged(String raw) {
    final query = raw.trim();
    if (query == _query) return;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(_debounceWindow, () {
      if (mounted && query != _query) setState(() => _query = query);
    });
  }

  // ── التصفية والترتيب ─────────────────────────────────────────────────────

  /// يُصفّي بالبحث ثمّ يرتّب بالكمية المتاحة.
  ///
  /// الكميةُ المتساوية شائعةٌ جداً — عشراتُ الأصناف على الصفر — فيُفصَل
  /// بينها بالاسم. وبلا هذا الفاصل يتبدّل ترتيبُ الأصفار بين بناءٍ وآخر بلا
  /// سبب يراه الناظر.
  List<Medicine> _filter(List<Medicine> items, Map<String, double> available) {
    // النتيجةُ بعينها ما لم يتغيّر مُدخل: نقرةُ إضافةٍ تعيد بناء اللوحة
    // والكاتلوغُ والكمياتُ والبحثُ على حالها — فلا تصفيةَ ولا فرز.
    final key = Object.hash(
      identityHashCode(items),
      identityHashCode(available),
      _query,
      _descending,
    );
    final cached = _resultCache;
    if (cached != null && _resultKey == key) return cached;

    // مفاتيحُ بحثٍ مُسبقة — تُبنى مرةً لكل نسخة كاتلوغ لا مرةً لكل حرف.
    if (!identical(items, _keysSource)) {
      _keysSource = items;
      _searchKeys = [
        for (final m in items)
          '${m.displayName}${m.brandName}${m.genericName}'.toLowerCase(),
      ];
    }

    List<Medicine> out;
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      final keys = _searchKeys!;
      out = <Medicine>[
        for (var i = 0; i < items.length; i++)
          if (keys[i].contains(q) || items[i].barcode.contains(q)) items[i],
      ];
    } else {
      out = [...items];
    }

    out.sort((a, b) {
      final qa = available[a.id] ?? 0;
      final qb = available[b.id] ?? 0;
      final byQuantity = _descending ? qb.compareTo(qa) : qa.compareTo(qb);
      if (byQuantity != 0) return byQuantity;
      return a.displayName.compareTo(b.displayName);
    });
    _resultKey = key;
    _resultCache = out;
    return out;
  }

  /// المتاح لكل دواء = مجموع دفعاته. يُحسَب مرّة في البناء لا مرّةً لكل كرت:
  /// شبكةٌ بمئة كرت تعني مئة مسحٍ لقائمة الدفعات كلّها.
  Map<String, double> _availabilityByMedicine() {
    final stocks = ref.watch(stockListProvider).value ?? const <Stock>[];
    // نفس نسخة الدفعات ⇒ نفس الخريطة بعينها — ولولاها لتبدّل مفتاحُ
    // المذكّرة أعلاه مع كل بناء فبطلت.
    final cachedFor = _availSource;
    if (cachedFor != null && identical(stocks, cachedFor)) return _availCache!;
    final out = <String, double>{};
    for (final s in stocks) {
      out[s.medicineId] = (out[s.medicineId] ?? 0) + s.quantityAvailable;
    }
    _availSource = stocks;
    _availCache = out;
    return out;
  }

  /// يفتح تسويةَ مخزون الدواء **على دفعاته كلِّها**، ثمّ يُحدِّث ما تراه
  /// الشاشة.
  ///
  /// الكرتُ يعرض مجموعَ الدفعات، والتسويةُ تجري على دفعةٍ بعينها — فتُمرَّر
  /// الدفعاتُ كما هي بكمياتها وتواريخها، ويُصحّح الصيدليُّ ما يخالف الرفّ.
  ///
  /// **والأثرُ يصل إلى الشاشة.** الكميةُ على الكرت مشتقّةٌ من
  /// [stockListProvider]، فبلا إبطاله يبقى الرقمُ القديمَ معروضاً بعد تسويةٍ
  /// نجحت — ويظنّ الكاشير أنّ شيئاً لم يحدث فيُعيدها.
  Future<void> _adjust(Medicine medicine) async {
    final warehouseId = await ref.read(defaultWarehouseIdProvider.future);
    if (!mounted) return;
    if (warehouseId == null || warehouseId.isEmpty) {
      AppSnackbar.error(context, AppStrings.warehouseNotSet);
      return;
    }

    final stocks = ref.read(stockListProvider).value ?? const <Stock>[];
    final batches = [
      for (final s in stocks)
        if (s.medicineId == medicine.id)
          (expiry: s.expiryDate, quantity: s.quantityAvailable),
    ];

    final done = await showAdjustStockDialog(
      context,
      medicineId: medicine.id,
      medicineName: medicine.displayName,
      warehouseId: warehouseId,
      warehouseName: '',
      expiryDate: batches.length == 1 ? batches.first.expiry : null,
      currentQuantity: batches.fold<double>(0, (t, b) => t + b.quantity),
      batches: batches,
      // تاريخٌ لا دفعةَ له لا يُسوَّى بل يُقيَّد فاتورةَ أول مدّة — وإلا ردّ
      // الخادمُ «لا توجد دفعة مطابقة للتسوية» على جردٍ صحيح.
      onCreateBatches: (fresh) => createOpeningBatches(
        ref: ref,
        medicine: medicine,
        warehouseId: warehouseId,
        batches: fresh,
      ),
    );
    if (!done || !mounted) return;

    ref
      ..invalidate(stockListProvider)
      ..invalidate(inventoryReportProvider);
  }

  // ── العرض ────────────────────────────────────────────────────────────────

  Widget _grid(List<Medicine> items, Map<String, double> available) {
    if (items.isEmpty) {
      // طريقٌ إلى الأمام لا رسالةُ نفي: الدواء غالباً موجودٌ في الكاتلوغ
      // العام، والمنتهى هو إضافته وإتمام البيع — لا إغلاق الشاشة.
      return _EmptyWithCatalogAction(
        query: _query,
        // باركودٌ مكتوب يُلحَق بالدواء المختار من الكاتلوغ.
        onSearchCatalog: () => widget.onImport(
          query: _query,
          barcode: looksLikeBarcode(_query) ? _query : null,
        ),
        onReport: () => showReportMissingMedicine(
          context,
          _query,
          source: 'برنامج ويندوز — نقطة البيع',
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: AppPosSizes.productCardMinWidth,
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        // ارتفاعٌ صريح لا نسبة: انظر [AppPosSizes.productCardHeight].
        mainAxisExtent: AppPosSizes.productCardHeight,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final m = items[i];
        final shortageMode = ref.watch(posShortageModeProvider);
        final selectedIds = ref.watch(posShortageSelectionProvider);
        final isPicked = selectedIds.contains(m.id);
        void toggle() =>
            ref.read(posShortageSelectionProvider.notifier).toggle(m.id);

        final card = PosProductCard(
          medicine: m,
          available: available[m.id] ?? 0,
          // حدّ «المنخفض» من إعداد الصيدلية — كان 10 مثبَّتة في الثيم.
          lowThreshold:
              (ref.watch(lowStockThresholdProvider).value ??
                      kDefaultLowStockThreshold)
                  .toDouble(),
          price: widget.priceOf(m),
          currencyCode: widget.currencyCode,
          onInvoiceQuantity: widget.onInvoice[m.id],
          // دواء بلا وحدة مسعَّرة لا يُباع — الكرت يُعطَّل بدل أن يُقبل ثم
          // يُرفض برسالة خطأ بعد النقر.
          // في وضع «طلب نواقص» النقرةُ تحدّد لا تبيع — حتى لدواءٍ بلا
          // وحدات: تدوينُ نقصه مشروعٌ وإن تعذّر بيعُه.
          onTap: shortageMode
              ? toggle
              : m.units.isEmpty
              ? null
              : () => widget.onPick(m),
          onAdjust: ref.watch(posAdjustVisibleProvider) && !shortageMode
              ? () => _adjust(m)
              : null,
        );
        if (!shortageMode) return card;
        // إطارٌ على المحدَّد — بلا مساسٍ بداخل الكرت.
        return Container(
          foregroundDecoration: isPicked
              ? BoxDecoration(
                  borderRadius: AppRadius.brMd,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary,
                    width: 3,
                  ),
                )
              : null,
          child: card,
        );
      },
    );
  }
}

/// عدد الأدوية المعروضة الآن — شارةٌ بجانب حقل البحث.
///
/// تُجيب سؤالاً يُطرَح عند كل كتابة: «هل ضيّق بحثي بما يكفي؟». ورؤيةُ العدد
/// ينزل من ٢٢٠٠ إلى ٣ تُغني عن تمرير الشبكة للتأكّد.
class _ResultCount extends StatelessWidget {
  const _ResultCount({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return Container(
      height: AppPosSizes.chipHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: pos.cardSurface,
        borderRadius: AppRadius.brSm,
        border: Border.all(color: pos.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: AppSizes.iconXs,
            color: pos.textMuted,
          ),
          AppSpacing.gapSm,
          Text(
            '${Formatters.integer(count)} دواء',
            style: pos.columnHeader,
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}

/// مُبدِّل اتّجاه الترتيب بالكمية — شريحةٌ بجانب عدّاد النتائج.
///
/// الاتّجاه مكتوبٌ لا مرموزٌ بسهمٍ وحده: «الأكثر كمية» تقول ما ستراه، وسهمٌ
/// صاعدٌ أو نازل يحتاج أن يُخمَّن مرجعُه — أهو ترتيب القائمة أم زرّ يرفع
/// شيئاً. والسهم باقٍ إلى جانب النصّ لأنّه يُقرأ أسرع بعد المرّة الأولى.
class _SortToggle extends StatefulWidget {
  const _SortToggle({
    required this.descending,
    required this.onToggle,
    this.compact = false,
  });

  final bool descending;
  final VoidCallback onToggle;

  /// السهم وحده بلا نصّ — للوحةٍ ضيّقة؛ التلميحُ يبقى يقول الاتجاه.
  final bool compact;

  @override
  State<_SortToggle> createState() => _SortToggleState();
}

class _SortToggleState extends State<_SortToggle> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final down = widget.descending;

    return Tooltip(
      message: down
          ? 'الترتيب: الأكثر كميةً أوّلاً — انقر للعكس'
          : 'الترتيب: الأقلّ كميةً أوّلاً — انقر للعكس',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onToggle,
          child: AnimatedContainer(
            duration: PosMotion.control,
            curve: PosMotion.curve,
            height: AppPosSizes.chipHeight,
            padding: const EdgeInsets.symmetric(
              horizontal: AppPosSizes.chipPaddingX,
            ),
            alignment: Alignment.center,
            decoration: pos.filterChip(selected: false, hovered: _hovered),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  down ? Icons.arrow_downward : Icons.arrow_upward,
                  size: AppSizes.iconXs,
                  color: _hovered ? pos.primaryDeep : pos.textMuted,
                ),
                if (!widget.compact) ...[
                  AppSpacing.gapSm,
                  Text(
                    down ? 'الأكثر كمية' : 'الأقلّ كمية',
                    maxLines: 1,
                    style: pos.chipLabel(selected: false, hovered: _hovered),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// الحالة الفارغة في نقطة البيع — ومعها مخرج.
///
/// «لا توجد أدوية مطابقة» جملةٌ صحيحة ولا تُفيد مَن يقف أمام زبون: الدواء
/// موجودٌ في الكاتلوغ العام غالباً، فالزرّ هنا يُكمل الطريق بدل أن يُغلقه.
class _EmptyWithCatalogAction extends StatelessWidget {
  const _EmptyWithCatalogAction({
    required this.query,
    required this.onSearchCatalog,
    required this.onReport,
  });

  final String query;
  final VoidCallback onSearchCatalog;

  /// «أبلغ عن دواء ناقص» — كما في تطبيق الهاتف تحت بحثٍ لم يجد شيئاً.
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pos = context.pos;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: AppSizes.iconLg * 2.4,
            height: AppSizes.iconLg * 2.4,
            decoration: BoxDecoration(
              color: pos.cardSurface,
              shape: BoxShape.circle,
              border: Border.all(color: pos.hairline),
            ),
            child: Icon(
              Icons.medication_outlined,
              size: AppSizes.iconLg,
              color: pos.textMuted,
            ),
          ),
          AppSpacing.vMd,
          Text(
            query.isEmpty
                ? 'لا توجد أدوية في مخزونك بعد'
                : 'لا دواء في مخزونك باسم «$query»',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: pos.textMuted),
          ),
          AppSpacing.vLg,
          SizedBox(
            height: AppSizes.buttonHeightSm,
            child: FilledButton.icon(
              onPressed: onSearchCatalog,
              icon: const Icon(
                Icons.library_books_outlined,
                size: AppSizes.iconSm,
              ),
              label: const Text('ابحث في الكاتلوغ العام'),
              style: FilledButton.styleFrom(
                backgroundColor: pos.primary,
                foregroundColor: pos.onPrimary,
              ),
            ),
          ),
          if (query.isNotEmpty) ...[
            AppSpacing.vSm,
            TextButton.icon(
              onPressed: onReport,
              icon: const Icon(Icons.flag_outlined, size: AppSizes.iconSm),
              label: const Text('أبلغ عن دواء ناقص'),
            ),
          ],
        ],
      ),
    );
  }
}
