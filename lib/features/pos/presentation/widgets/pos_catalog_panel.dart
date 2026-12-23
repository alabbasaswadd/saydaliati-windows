import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/manufacturers/domain/entities/manufacturer.dart';
import 'package:saydaliati/features/manufacturers/manufacturer_providers.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/pos/pos_providers.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_manufacturer_bar.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_product_card.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/stock/domain/entities/stock.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/features/stocks/presentation/create_opening_batches.dart';
import 'package:saydaliati/features/stocks/presentation/widgets/adjust_stock_dialog.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/inputs/app_search_field.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

/// لوحة الكتالوج — بحث، تصفية بالشركة، وشبكة كروت.
///
/// البحث فوق الشبكة لا في شريط الأدوات: هو العمل نفسه لا إعدادَ عملٍ، وموضعه
/// فوق ما يُصفّيه يجعل أثر الكتابة مرئياً في المكان الذي تنظر إليه العين.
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
    super.key,
  });

  /// رمز عملة الفاتورة المختارة — يُعرَض على الكروت.
  final String currencyCode;

  /// سعر الدواء بعملة الفاتورة (التحويل يملكه الأب، فالكرت لا يعرف العملات).
  final double Function(Medicine) priceOf;

  /// معرّف الدواء ← كميّته على **الفاتورة المفتوحة الآن**.
  ///
  /// بها تُرسَم حالة «مُختار» على الكرت. تأتي من اللسان النشط لا من الكتالوج:
  /// الرفّ واحدٌ والفواتير عدّة، فما هو «مُختار» يتبدّل بتبديل اللسان.
  final Map<String, double> onInvoice;

  final ValueChanged<Medicine> onPick;

  /// يفتح مسارَ «وجدناه في الكاتلوغ»: تأكيدٌ ثمّ كميةُ أول المدّة، ثمّ
  /// يُضاف الدواء المُنشأ إلى الفاتورة. يملكه الأب لأنه ينتهي بسطرٍ عليها.
  ///
  /// [query] يُملأ به حقلُ بحث الكاتلوغ، و[barcode] يُلحَق بالدواء الجديد إن
  /// لم يكن للمدخل باركودٌ خاصّ به.
  final Future<void> Function({String? query, String? barcode}) onImport;

  @override
  ConsumerState<PosCatalogPanel> createState() => _PosCatalogPanelState();
}

class _PosCatalogPanelState extends ConsumerState<PosCatalogPanel> {
  String _query = '';
  String? _manufacturerId;

  /// هل اختارت الشركةَ **نتيجةُ بحثٍ** لا نقرةُ المستخدم؟
  ///
  /// يُفرّق بين قصدَين متشابهَين في النتيجة ومختلفَين في ما يليهما: مَن نقر
  /// الشركة يريد البقاء فيها بعد مسح البحث، ومَن قفز إليها بالبحث يريد
  /// العودة إلى «الكل» حين يمسحه — وإلا بقي حبيسَ شركةٍ لم يخترها.
  bool _autoSelected = false;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final catalog = ref.watch(medicineCatalogProvider);
    final manufacturers =
        ref.watch(manufacturersProvider).value ?? const <Manufacturer>[];
    final available = _availabilityByMedicine();
    // تصفيةٌ واحدة لعدّاد النتائج وللشبكة معاً: الكتالوج يبلغ آلاف الأصناف،
    // ومسحُه مرّتين في كل ضغطة حرفٍ يُحَسّ في سرعة الكتابة.
    final items = catalog.value;
    final filtered = items == null ? null : _filter(items);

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
            child: Row(
              children: [
                Expanded(
                  // الحقل يأخذ مظهرَ الشاشة لا مظهرَ النماذج: أبيضُ على
                  // أرضيةٍ رمادية بحدٍّ يخضرّ عند التركيز. والتجاوز بالثيم
                  // لا بودجةٍ جديدة — فمنطق البحث والمسح يبقى في مكانٍ واحد
                  // تشترك فيه الشاشات كلّها.
                  child: Theme(
                    data: Theme.of(context)
                        .copyWith(inputDecorationTheme: pos.searchFieldTheme),
                    child: AppSearchField(
                      hint: 'ابحث باسم الدواء أو الباركود…',
                      autofocus: true,
                      onChanged: (v) => _onQueryChanged(v, manufacturers),
                    ),
                  ),
                ),
                // عدّاد النتائج بجانب الحقل لا تحته: العرض متوفّر في لوحة
                // الكتالوج والارتفاع ليس كذلك، وسطرٌ كامل لرقمٍ واحد كان
                // يأكل صفّ كروتٍ من الشبكة.
                if (filtered != null) ...[
                  AppSpacing.hMd,
                  _ResultCount(count: filtered.length),
                ],
              ],
            ),
          ),
          PosManufacturerBar(
            manufacturers: manufacturers,
            selectedId: _manufacturerId,
            onSelected: (id) => _select(id, manufacturers, byUser: true),
          ),
          Expanded(
            child: catalog.when(
              loading: () => const LoadingState(),
              error: (e, _) => ErrorState.fromError(
                e,
                onRetry: () => ref.invalidate(medicineCatalogProvider),
              ),
              // انتقالٌ هادئ واحد لا انزلاقةٌ باتجاه: الاتّجاه كان يتبع
              // موضع الشركة في الشريط، فيقفز المحتوى يميناً تارةً ويساراً
              // تارة بلا أن يُدرك الناظر السبب — يُقرأ عشوائياً لا مقصوداً.
              //
              // والبديل هو ما تنتقل به صفحةٌ إلى صفحة: القديمة تخفت
              // والجديدة تظهر مع تقرّبٍ طفيف. يقول «هذه قائمة أخرى» بلا
              // أن يُحرّك شيئاً عبر الشاشة.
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
                  // المفتاح هو التصفية لا المحتوى: بلا مفتاحٍ يرى المبدّل
                  // الشبكةَ نفسها فلا يُحرّك شيئاً.
                  child: KeyedSubtree(
                    key: ValueKey(_manufacturerId ?? '*'),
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

  // ── الاختيار والبحث ──────────────────────────────────────────────────────

  /// يُبدّل الشركة المختارة.
  void _select(
    String? id,
    List<Manufacturer> manufacturers, {
    required bool byUser,
  }) {
    if (id == _manufacturerId) return;
    setState(() {
      _manufacturerId = id;
      _autoSelected = !byUser;
    });
  }

  /// كتابةٌ في البحث: يُحدَّث الاستعلام، ثمّ يُقفَز إلى شركة أقرب تطابُق.
  ///
  /// الغاية أن تُسلِّم الكتابةُ صاحبَها إلى رفّ الشركة الصحيح: مَن كتب «كارا»
  /// يقصد دواءً بعينه، وإظهارُ شركته مُختارةً يضع أمامه بقيّة أدويتها —
  /// وهي غالباً ما يحتاجه بعد ذلك.
  void _onQueryChanged(String raw, List<Manufacturer> manufacturers) {
    final query = raw.trim();
    final previous = _query;
    setState(() => _query = query);
    if (query == previous) return;

    // مُسح البحث: يعود إلى «الكل» إن كانت الشركة اختيارَ بحثٍ لا اختيارَ
    // المستخدم — انظر [_autoSelected].
    if (query.isEmpty) {
      if (_autoSelected) _select(null, manufacturers, byUser: false);
      return;
    }

    final catalog = ref.read(medicineCatalogProvider).value;
    if (catalog == null) return;

    // مسحٌ لم يُصب أدويتي لا يفتح نافذةً من تلقائه: كانت «هذا الدواء ليس في
    // مخزونك» تقفز مع كل علبةٍ غير مسجَّلة وتقطع البيع. النتيجة الفارغة
    // تقول ذلك في مكانها، وزرّ «ابحث في الكاتلوغ العام» تحتها لمن أراده.

    final target = _bestMatchManufacturer(catalog, query);
    // لا مطابقة، أو مطابقةٌ بلا شركة، أو الشركة مفتوحةٌ أصلاً: لا انتقال.
    if (target == null || target == _manufacturerId) return;
    if (!manufacturers.any((m) => m.id == target)) return;

    _select(target, manufacturers, byUser: false);
  }

  /// شركةُ أفضل دواءٍ مطابق — أو `null` إن لم يُطابق شيء.
  ///
  /// الترتيب يحاكي ما يقصده الكاتب: الباركود الكامل أوّلاً (مسحٌ لا بحث)،
  /// ثمّ اسمٌ **يبدأ** بما كُتب، ثمّ اسمٌ يحتويه. وبلا هذا الترتيب كان دواءٌ
  /// يحتوي الحروف في وسطه يسبق دواءً يبدأ بها.
  String? _bestMatchManufacturer(List<Medicine> catalog, String query) {
    final q = query.toLowerCase();
    Medicine? startsWith;
    Medicine? contains;

    for (final m in catalog) {
      if (m.barcode.trim() == query) return _manufacturerOf(m);

      final names = [
        m.displayName,
        m.brandName,
        m.genericName,
      ].map((n) => n.toLowerCase());
      if (startsWith == null && names.any((n) => n.startsWith(q))) {
        startsWith = m;
      } else if (contains == null && names.any((n) => n.contains(q))) {
        contains = m;
      }
    }
    return _manufacturerOf(startsWith ?? contains);
  }

  String? _manufacturerOf(Medicine? m) {
    final id = m?.manufacturerId;
    return (id != null && id.isNotEmpty) ? id : null;
  }

  // ── التصفية ──────────────────────────────────────────────────────────────

  List<Medicine> _filter(List<Medicine> items) {
    var out = items;
    if (_manufacturerId != null) {
      out = out.where((m) => m.manufacturerId == _manufacturerId).toList();
    }
    if (_query.isEmpty) return out;
    final q = _query.toLowerCase();
    return out
        .where(
          (m) =>
              m.displayName.toLowerCase().contains(q) ||
              m.brandName.toLowerCase().contains(q) ||
              m.genericName.toLowerCase().contains(q) ||
              m.barcode.contains(q),
        )
        .toList();
  }

  /// المتاح لكل دواء = مجموع دفعاته. يُحسَب مرّة في البناء لا مرّةً لكل كرت:
  /// شبكةٌ بمئة كرت تعني مئة مسحٍ لقائمة الدفعات كلّها.
  Map<String, double> _availabilityByMedicine() {
    final stocks = ref.watch(stockListProvider).value ?? const <Stock>[];
    final out = <String, double>{};
    for (final s in stocks) {
      out[s.medicineId] = (out[s.medicineId] ?? 0) + s.quantityAvailable;
    }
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
        onSearchCatalog: () => widget.onImport(query: _query),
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
        return PosProductCard(
          medicine: m,
          available: available[m.id] ?? 0,
          price: widget.priceOf(m),
          currencyCode: widget.currencyCode,
          onInvoiceQuantity: widget.onInvoice[m.id],
          // دواء بلا وحدة مسعَّرة لا يُباع — الكرت يُعطَّل بدل أن يُقبل ثم
          // يُرفض برسالة خطأ بعد النقر.
          onTap: m.units.isEmpty ? null : () => widget.onPick(m),
          onAdjust: ref.watch(posAdjustVisibleProvider)
              ? () => _adjust(m)
              : null,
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

/// الحالة الفارغة في نقطة البيع — ومعها مخرج.
///
/// «لا توجد أدوية مطابقة» جملةٌ صحيحة ولا تُفيد مَن يقف أمام زبون: الدواء
/// موجودٌ في الكاتلوغ العام غالباً، فالزرّ هنا يُكمل الطريق بدل أن يُغلقه.
class _EmptyWithCatalogAction extends StatelessWidget {
  const _EmptyWithCatalogAction({
    required this.query,
    required this.onSearchCatalog,
  });

  final String query;
  final VoidCallback onSearchCatalog;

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
        ],
      ),
    );
  }
}
