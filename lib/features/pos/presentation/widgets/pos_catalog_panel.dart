import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/manufacturers/domain/entities/manufacturer.dart';
import 'package:saydaliati/features/manufacturers/manufacturer_providers.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_manufacturer_bar.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_product_card.dart';
import 'package:saydaliati/features/stock/domain/entities/stock.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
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
    required this.onPick,
    required this.onImport,
    super.key,
  });

  /// رمز عملة الفاتورة المختارة — يُعرَض على الكروت.
  final String currencyCode;

  /// سعر الدواء بعملة الفاتورة (التحويل يملكه الأب، فالكرت لا يعرف العملات).
  final double Function(Medicine) priceOf;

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

  /// آخر باركودٍ فُحِص في الكاتلوغ — يمنع إعادة الفحص عند كل إعادة بناء،
  /// وعند حذف حرفٍ ثمّ إعادته.
  String? _probedBarcode;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final catalog = ref.watch(medicineCatalogProvider);
    final manufacturers =
        ref.watch(manufacturersProvider).value ?? const <Manufacturer>[];
    final available = _availabilityByMedicine();
    // خريطةٌ واحدة للشريط وللكروت: مصدرٌ واحد للون يمنع أن تُصبغ الشريحة
    // بلونٍ وكروتُها بآخر.
    final accents = PosPalette.assign(manufacturers.map((m) => m.id));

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
            child: AppSearchField(
              hint: 'ابحث باسم الدواء أو الباركود…',
              autofocus: true,
              onChanged: (v) => _onQueryChanged(v, manufacturers),
            ),
          ),
          PosManufacturerBar(
            manufacturers: manufacturers,
            accents: accents,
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
              data: (items) => ClipRect(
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
                    child: _grid(_filter(items), available, accents),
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

    // مسحٌ لم يُصب أدويتي: يُبحَث عنه في الكاتلوغ العام تلقائياً. هذا هو
    // سلوك الصندوق — مَن مسح علبةً يحمل العلبة بيده، ولا ينبغي أن يُطالَب
    // بفتح شاشةٍ أخرى ليعرف أن الدواء معروفٌ أصلاً.
    unawaited(_probeCatalogByBarcode(query, catalog));

    final target = _bestMatchManufacturer(catalog, query);
    // لا مطابقة، أو مطابقةٌ بلا شركة، أو الشركة مفتوحةٌ أصلاً: لا انتقال.
    if (target == null || target == _manufacturerId) return;
    if (!manufacturers.any((m) => m.id == target)) return;

    _select(target, manufacturers, byUser: false);
  }

  /// يبدو [query] باركوداً؟ أرقامٌ خالصة بطول ستّة فأكثر.
  ///
  /// الشرط يمنع أن يُفسَّر بحثٌ باسمٍ قصير أو برقم تركيزٍ («500») مسحاً
  /// بالماسح، فتُفتَح نافذةٌ لم يطلبها أحد في منتصف الكتابة.
  static bool _looksLikeBarcode(String query) =>
      query.length >= 6 && RegExp(r'^\d+$').hasMatch(query);

  /// يفحص الكاتلوغ العام بباركودٍ لم تطابقه أدويتي.
  Future<void> _probeCatalogByBarcode(
    String query,
    List<Medicine> myMedicines,
  ) async {
    if (!_looksLikeBarcode(query)) return;
    if (_probedBarcode == query) return;
    // موجودٌ عندي فعلاً: لا شأن للكاتلوغ به.
    if (myMedicines.findByBarcode(query) != null) return;

    _probedBarcode = query;
    final item =
        await ref.read(catalogLocalDataSourceProvider).byBarcode(query);
    if (!mounted || item == null) return;
    await widget.onImport(query: query, barcode: query);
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

      final names = [m.displayName, m.brandName, m.genericName]
          .map((n) => n.toLowerCase());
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

  // ── العرض ────────────────────────────────────────────────────────────────

  Widget _grid(
    List<Medicine> items,
    Map<String, double> available,
    Map<String, Color> accents,
  ) {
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
          // دواءٌ بلا شركة يأخذ لوناً محايداً لا لونَ أوّل شركة.
          accent: accents[m.manufacturerId] ?? PosPalette.neutral(context),
          // دواء بلا وحدة مسعَّرة لا يُباع — الكرت يُعطَّل بدل أن يُقبل ثم
          // يُرفض برسالة خطأ بعد النقر.
          onTap: m.units.isEmpty ? null : () => widget.onPick(m),
        );
      },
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
    final semantic = context.semantic;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.medication_outlined,
            size: AppSizes.iconLg * 2,
            color: semantic.border,
          ),
          AppSpacing.vMd,
          Text(
            query.isEmpty
                ? 'لا توجد أدوية في مخزونك بعد'
                : 'لا دواء في مخزونك باسم «$query»',
            textAlign: TextAlign.center,
            style:
                theme.textTheme.bodyMedium?.copyWith(color: semantic.textSecondary),
          ),
          AppSpacing.vLg,
          SizedBox(
            height: AppSizes.buttonHeightSm,
            child: FilledButton.tonalIcon(
              onPressed: onSearchCatalog,
              icon: const Icon(Icons.library_books_outlined,
                  size: AppSizes.iconSm),
              label: const Text('ابحث في الكاتلوغ العام'),
            ),
          ),
        ],
      ),
    );
  }
}
