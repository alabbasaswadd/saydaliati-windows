import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/catalog/catalog_providers.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/catalog_barcode_lookup.dart';
import 'package:saydaliati/features/catalog/presentation/add_catalog_with_opening_quantity.dart';
import 'package:saydaliati/features/catalog/presentation/report_missing_medicine_dialog.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/manufacturers/manufacturer_providers.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_catalog_import_dialog.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_catalog_panel.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_invoice_pane.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_invoice_tabs.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_toolbar.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';

/// نقطة البيع — واجهة الإقلاع.
///
/// **كاتلوغٌ واحد وفواتيرُ عدّة.** الرفّ واحدٌ مهما تعدّد الزبائن، فالكاتلوغ
/// يُبنى مرّة؛ والفاتورة تتعدّد لأن الزبون الثاني يأتي قبل أن يفرغ الأول.
///
/// التداخل يُمنَع بالبناء لا بالحذر: كلّ لسانٍ [PosInvoicePane] بنسخة [State]
/// خاصّة به داخل `IndexedStack`، فلا حقلَ مشترك يكتب فيه اثنان، والألسنةُ
/// المخفيّة تبقى حيّةً بنصوصها ومواضع تمريرها.
///
/// وهذه الصفحة لا تملك من حالة الفاتورة شيئاً: ألسنةٌ، وعرضُ لوحة، وتحديثٌ
/// عامّ. والرسمُ في `widgets/`، والمظهرُ في `theme/pos_theme.dart`.
class PosPage extends ConsumerStatefulWidget {
  const PosPage({super.key});

  @override
  ConsumerState<PosPage> createState() => _PosPageState();
}

/// لسانٌ مفتوح: معرّفه، وعنوانه، ومفتاحُ حالته، وما على فاتورته.
class _InvoiceTab {
  _InvoiceTab({required this.id, required this.title});

  final String id;
  final String title;

  /// المفتاح هو الصِّلة بالحالة: به يُضاف الدواء إلى **هذا** اللسان.
  /// وثباتُه عبر إعادات البناء هو ما يُبقي الحالة.
  final GlobalKey<PosInvoicePaneState> key = GlobalKey<PosInvoicePaneState>();

  /// معرّف الدواء ← كميّته على هذه الفاتورة. تكتبه اللوحة وتقرؤه الصفحة.
  ///
  /// مُبلِّغٌ لا مصدرُ حقيقة: الحقيقة أسطرُ [PosInvoicePaneState]. والغرض أن
  /// يُعاد بناءُ ما **خارج** اللوحة حين تتبدّل أسطرُها — كروتُ الكاتلوغ
  /// المميَّزة، ونقطةُ اللسان. وقراءتُهما من `key.currentState` (كما كانت
  /// النقطة) لا تُعيد بناء شيء: اللوحة تُعيد بناء نفسها وحدها، فتبقى النقطة
  /// على حالها حتى تُعاد الصفحةُ لسببٍ آخر.
  final ValueNotifier<Map<String, double>> lines =
      ValueNotifier<Map<String, double>>(const {});

  void dispose() => lines.dispose();
}

class _PosPageState extends ConsumerState<PosPage> {
  final List<_InvoiceTab> _tabs = [];
  late String _activeId;

  /// عدّادٌ تصاعدي للعناوين — لا طولُ القائمة.
  ///
  /// بالطول كان إغلاقُ «فاتورة ٢» ثمّ فتحُ لسانٍ جديد يُسمّيه «فاتورة ٢»
  /// ثانيةً، فيظنّ صاحبه أنه استعاد ما أغلق.
  int _sequence = 0;

  /// جارٍ تحديث الأدوية والمخزون — يُحوّل زرّ التحديث إلى مؤشّر انتظار.
  bool _refreshing = false;

  /// عرض لوحة الفاتورة بالبكسل، يُحسَب نسبةً عند أول بناء ثم يملكه السحب.
  double? _invoiceWidth;

  @override
  void initState() {
    super.initState();
    _activeId = _newTab().id;
  }

  @override
  void dispose() {
    for (final tab in _tabs) {
      tab.dispose();
    }
    super.dispose();
  }

  _InvoiceTab _newTab() {
    _sequence++;
    final tab = _InvoiceTab(id: 't$_sequence', title: 'فاتورة $_sequence');
    _tabs.add(tab);
    return tab;
  }

  int get _activeIndex {
    final i = _tabs.indexWhere((t) => t.id == _activeId);
    return i < 0 ? 0 : i;
  }

  PosInvoicePaneState? get _activePane => _tabs[_activeIndex].key.currentState;

  void _addTab() {
    setState(() => _activeId = _newTab().id);
  }

  Future<void> _closeTab(String id) async {
    final index = _tabs.indexWhere((t) => t.id == id);
    if (index < 0 || _tabs.length <= 1) return;

    // فاتورةٌ فيها أسطر تُغلَق بتأكيد: إغلاقٌ بنقرةٍ واحدة يمحو عملاً لا
    // سبيل إلى استرجاعه، وزرُّ الإغلاق يقع بجوار زرّ الانتقال.
    if (_tabs[index].lines.value.isNotEmpty) {
      final ok = await showConfirmationDialog(
        context,
        title: 'إغلاق الفاتورة',
        message:
            'فاتورة «${_tabs[index].title}» فيها أصناف لم تُحفَظ. '
            'إغلاقها يمحوها. متابعة؟',
        confirmLabel: 'إغلاق',
      );
      if (!ok || !mounted) return;
    }

    final closed = _tabs[index];
    setState(() {
      _tabs.removeAt(index);
      if (_activeId == id) {
        // الجارُ الأيسر، وإلا الأول: أقربُ ما كان ينظر إليه.
        _activeId = _tabs[index > 0 ? index - 1 : 0].id;
      }
    });
    // بعد الإطار: لوحةُ اللسان ما تزال مركَّبةً في شجرة هذا الإطار، وقد
    // تكتب في المُبلِّغ وهي تُفكَّك.
    WidgetsBinding.instance.addPostFrameCallback((_) => closed.dispose());
  }

  // ── التحديث ──────────────────────────────────────────────────────────────

  /// يُعيد قراءة ما تعتمد عليه الشاشة.
  ///
  /// الأدوية تُطلَب من الخادم صراحةً (`forceRefresh`) لا تُبطَل فحسب: المزوِّد
  /// يُبقي نسخةً حيّة ويقرأ الكاش أولاً، فالإبطالُ وحده كان يُعيد الصورة
  /// القديمة نفسها — وهو عكس ما ينتظره مَن ضغط «تحديث».
  ///
  /// والفواتير المفتوحة لا تُمَسّ: مَن ضغط «تحديث» وسطَ بيعةٍ أراد كاتلوغاً
  /// حديثاً لا فاتورةً ممسوحة.
  Future<void> _refresh() async {
    if (_refreshing) return;
    // التحديث يستغرق ثانيةً أو ثلاثاً: زرٌّ لا يتغيّر بعد النقر يُقرأ «لم
    // يُسجَّل الضغط»، فيُضغَط ثانيةً وثالثة.
    setState(() => _refreshing = true);
    ref
      ..invalidate(stockListProvider)
      ..invalidate(manufacturersProvider)
      ..invalidate(currenciesProvider)
      ..invalidate(dashboardProvider);
    var ok = true;
    try {
      await ref.read(medicineCatalogProvider.notifier).forceRefresh();
    } catch (_) {
      // الإبطالات أعلاه نفذت؛ وفشلُ جلب الأدوية يُقال لا يُبتلَع.
      ok = false;
    }
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (ok) {
      AppSnackbar.success(context, 'تم التحديث');
    } else {
      AppSnackbar.error(context, 'تعذّر تحديث الأدوية — تحقّق من الاتصال');
    }
  }

  // ── الاستيراد من الكاتلوغ ────────────────────────────────────────────────

  /// «وجدناه في الكاتلوغ» → دفعات أول المدّة → سطرٌ على الفاتورة النشطة.
  ///
  /// ينتهي بإضافة الدواء إلى الفاتورة لا بإغلاق نافذة: مَن استورد دواءً وهو
  /// واقفٌ أمام زبون يقصد بيعه الآن، وتركُه ليبحث عنه ثانيةً في الشبكة يُلغي
  /// نصفَ ما وفّره المسار.
  ///
  /// [barcode] يأتي من مسحٍ لم يُصب فيُلحَق بالدواء الجديد؛ و[query] يُملأ به
  /// حقلُ بحث الكاتلوغ حين يُفتَح يدوياً.
  Future<void> _importFromCatalog({String? query, String? barcode}) async {
    CatalogItem? item;

    // باركودٌ جاء من مسح: المدخل معروفٌ سلفاً، فلا منتقي.
    if (barcode != null && barcode.isNotEmpty) {
      item = await ref.read(catalogLocalDataSourceProvider).byBarcode(barcode);
    }
    if (!mounted) return;

    if (item != null) {
      await _adoptCatalogItem(item, barcode: barcode, confirmFirst: true);
      return;
    }

    // وإلا: قائمة الكاتلوغ، وتبقى مفتوحةً حتى يُغلقها صاحبها.
    await showPosCatalogImportDialog(
      context,
      initialQuery: query,
      onPick: (picked) => _adoptCatalogItem(picked, confirmFirst: false),
    );
  }

  /// باركودٌ مُسح وليس في أدوية الصيدلية.
  ///
  ///  • في الكاتلوغ العام ← يُضاف إلى «أدويتي» ويُوضع على الفاتورة النشطة،
  ///    فيظهر كرتُه في الشبكة وسطرُه في الفاتورة معاً.
  ///  • ليس فيه ← يُعرض الإبلاغُ عن دواءٍ ناقص، أو البحثُ عنه بالاسم.
  ///
  /// **بلا أسئلة حين يُسمح بالبيع بالسالب:** الدواءُ يُنشأ بلا مخزون ويُباع،
  /// والكميةُ تُسوّى لاحقاً. وحين لا يُسمح تُسأل كميةُ أول المدّة وحدها — بلا
  /// ذلك يقف البيعُ عند الحفظ على «مخزون غير كافٍ» لدواءٍ أُضيف للتوّ.
  ///
  /// يعيد `true` إن عولجت المسحة (فيُفرَّغ حقلُ البحث للتالية).
  Future<bool> _onScanMiss(String barcode) async {
    final item = await catalogItemByBarcode(ref, barcode);
    if (!mounted) return false;

    if (item == null) {
      await _offerMissing(barcode);
      return true;
    }

    var allowNegative = false;
    try {
      allowNegative = await ref.read(allowNegativeSaleProvider.future);
    } catch (_) {
      // تعذّرت قراءةُ الإعداد: المسارُ الآمن سؤالُ الكمية.
    }
    if (!mounted) return false;

    if (!allowNegative) {
      return _adoptCatalogItem(item, barcode: barcode, confirmFirst: false);
    }

    try {
      final created = await createMedicineFromCatalog(
        ref: ref,
        item: item,
        scannedBarcode: barcode,
      );
      if (!mounted) return false;
      if (created == null) {
        AppSnackbar.error(context, 'أُضيف الدواء بلا وحدةٍ مسعَّرة — أكمله من «أدويتي»');
        return true;
      }
      _onPick(created);
      AppSnackbar.success(
        context,
        'أُضيف «${created.displayName}» إلى أدويتك ووُضع على الفاتورة',
      );
      return true;
    } catch (e) {
      if (mounted) showFailureSnackbar(context, e);
      return false;
    }
  }

  /// باركودٌ لا يعرفه مخزونُ الصيدلية ولا الكاتلوغ العام: إبلاغٌ ليُضاف، أو
  /// بحثٌ بالاسم (علبةٌ بباركودٍ غير مسجَّل لدواءٍ موجود) فيُلحَق به الباركود.
  Future<void> _offerMissing(String barcode) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: const Icon(Icons.qr_code_scanner_rounded),
        title: const Text('الباركود غير موجود'),
        content: Text(
          'الباركود $barcode ليس في أدويتك ولا في الكاتلوغ العام.\n'
          'أبلغنا عنه لنضيفه، أو ابحث عن الدواء باسمه فيُربط به هذا الباركود.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('إلغاء'),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(dialog).pop('search'),
            icon: const Icon(Icons.library_books_outlined, size: 18),
            label: const Text('ابحث بالاسم في الكاتلوغ'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(dialog).pop('report'),
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: const Text('أبلغ عن دواء ناقص'),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;

    if (choice == 'report') {
      await showReportMissingMedicine(
        context,
        barcode,
        source: 'برنامج ويندوز — نقطة البيع',
      );
      return;
    }
    await showPosCatalogImportDialog(
      context,
      // دواءٌ واحد لهذا الباركود: تُغلق القائمة بعد اختياره.
      closeOnPick: true,
      onPick: (picked) =>
          _adoptCatalogItem(picked, barcode: barcode, confirmFirst: false),
    );
  }

  /// يُنشئ الدواء من مدخل الكاتلوغ ويضعه على الفاتورة النشطة. يعيد `true`
  /// إن تمّ.
  Future<bool> _adoptCatalogItem(
    CatalogItem item, {
    String? barcode,
    required bool confirmFirst,
  }) async {
    final created = await addCatalogItemWithOpeningQuantity(
      context: context,
      ref: ref,
      item: item,
      scannedBarcode: barcode,
      confirmFirst: confirmFirst,
    );
    if (created == null || !mounted) return false;
    _onPick(created);
    return true;
  }

  /// كرتٌ نُقر في الكاتلوغ المشترك → الفاتورة النشطة.
  void _onPick(Medicine medicine) => _activePane?.addMedicine(medicine);

  /// سعر الدواء على الكرت — **بالعملة الأساسية دائماً**، لا بعملة فاتورة.
  ///
  /// الكاتلوغ قائمة أسعار المحلّ لا جزءٌ من فاتورة: صار ذلك ألزمَ بعد تعدّد
  /// الألسنة — أيُّ فاتورةٍ كانت ستُسعّره لو تبع عملتها؟ التحويل يحدث **عند
  /// الإضافة** داخل اللسان نفسه.
  double _catalogPriceOf(Medicine medicine) {
    final unit =
        medicine.units.where((u) => u.isDefault).firstOrNull ??
        medicine.units.firstOrNull;
    return unit?.salePrice ?? 0;
  }

  // ── البناء ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final base = ref.watch(baseCurrencyProvider);
    final catalogCode = base?.code ?? '';

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        // الحدود كلّها نسبية. [invoiceMinWidth] حدٌّ مفضَّل لا مفروض: في
        // نافذةٍ واسعة يمنع أعمدة الجدول من الانضغاط، وفي نافذةٍ مصغَّرة لا
        // يتجاوز نصفها — وإلا أكل لوحة الأدوية كلّها وانكسر شريطها.
        final preferredMin = available * AppPosSizes.invoiceDefaultFraction;
        final floor = AppPosSizes.invoiceMinWidth < available * 0.5
            ? AppPosSizes.invoiceMinWidth
            : available * 0.5;
        final lo = preferredMin > floor ? preferredMin : floor;
        final maxW = available * AppPosSizes.invoiceMaxFraction;
        final hi = maxW > lo ? maxW : lo;
        final invoiceW = (_invoiceWidth ?? lo).clamp(lo, hi);

        return Column(
          children: [
            // شريطٌ واحد يعبر الشاشة كلّها: هو شريط **الشاشة** لا شريط
            // الكاتلوغ، وحصرُه في عموده كان يرفع فوق لوحة الفاتورة رأساً
            // ثانياً بمحاذاته، فيُقرأ أنّ لكلّ عمودٍ شريطَ أدواته.
            PosToolbar(onRefresh: _refresh, refreshing: _refreshing),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    // الكاتلوغ يُعاد بناؤه حين تتبدّل أسطرُ **اللسان النشط**
                    // وحده: الكروت تُميَّز بما عليه، وإعادةُ بناء الصفحة
                    // كلّها لأجل ذلك كانت ستُعيد بناء كل الفواتير المفتوحة
                    // عند كل ضغطةٍ على كرت.
                    child: ValueListenableBuilder<Map<String, double>>(
                      valueListenable: _tabs[_activeIndex].lines,
                      builder: (context, onInvoice, _) => PosCatalogPanel(
                        currencyCode: catalogCode,
                        priceOf: _catalogPriceOf,
                        onInvoice: onInvoice,
                        onPick: _onPick,
                        onImport: _importFromCatalog,
                        onScanMiss: _onScanMiss,
                      ),
                    ),
                  ),
                  _ResizeHandle(
                    onDrag: (dx) => setState(
                      () => _invoiceWidth = (invoiceW + dx).clamp(lo, hi),
                    ),
                  ),
                  SizedBox(
                    width: invoiceW,
                    child: Column(
                      children: [
                        // الشريط يُعيد رسم نقاطه حين تتبدّل أسطرُ **أيّ** لسان —
                        // لا النشط وحده: النقطة تقول «فيها شيء» عن فواتير مخفيّة
                        // أيضاً، وهي أهمّ ما يُقال عنها وهي غائبة عن النظر.
                        AnimatedBuilder(
                          animation: Listenable.merge([
                            for (final t in _tabs) t.lines,
                          ]),
                          builder: (context, _) => PosInvoiceTabs(
                            tabs: [
                              for (final t in _tabs)
                                PosInvoiceTabInfo(
                                  id: t.id,
                                  title: t.title,
                                  hasLines: t.lines.value.isNotEmpty,
                                ),
                            ],
                            activeId: _activeId,
                            onSelect: (id) => setState(() => _activeId = id),
                            onClose: _tabs.length > 1 ? _closeTab : null,
                            onAdd: _addTab,
                          ),
                        ),
                        Expanded(
                          // IndexedStack لا PageView: الألسنة المخفيّة تبقى
                          // **مُركَّبة** فتحتفظ بحالتها كاملةً — وهو عين المطلوب
                          // من فاتورةٍ تُترك ويُعاد إليها.
                          child: IndexedStack(
                            index: _activeIndex,
                            children: [
                              for (final t in _tabs)
                                PosInvoicePane(
                                  key: t.key,
                                  lineQuantities: t.lines,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// مقبض السحب بين اللوحتين.
class _ResizeHandle extends StatelessWidget {
  const _ResizeHandle({required this.onDrag});

  final ValueChanged<double> onDrag;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        // opaque: المقبض منطقةٌ شفافة أوسع من خطّه، فبلا هذا لا تلتقط السحب
        // إلا فوق البكسل المرسوم.
        behavior: HitTestBehavior.opaque,
        // في RTL لوحة الفاتورة على اليسار، فالسحب يميناً (+dx) يوسّعها.
        onHorizontalDragUpdate: (d) => onDrag(d.delta.dx),
        child: SizedBox(
          width: AppPosSizes.dividerHitWidth,
          child: Center(
            child: Container(
              width: AppPosSizes.dividerLineWidth,
              height: double.infinity,
              color: pos.hairline,
            ),
          ),
        ),
      ),
    );
  }
}
