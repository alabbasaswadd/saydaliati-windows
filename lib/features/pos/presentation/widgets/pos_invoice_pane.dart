import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/money/money_precision.dart';
import 'package:saydaliati/core/network/server_capabilities.dart';
import 'package:saydaliati/core/refresh/ledger_refresh.dart';
import 'package:saydaliati/features/accounts/account_providers.dart';
import 'package:saydaliati/features/accounts/domain/bank_account.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/currencies/domain/currency_conversion.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/currencies/presentation/widgets/exchange_rate_dialog.dart';
import 'package:saydaliati/features/customers/customer_providers.dart';
import 'package:saydaliati/features/customers/domain/entities/customer.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/pos/presentation/models/pos_line.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_batch_picker_dialog.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_discount_dialog.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_invoice_panel.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_toolbar.dart';
import 'package:saydaliati/features/sales/domain/entities/create_sale_input.dart';
import 'package:saydaliati/features/sales/domain/entities/medicine_batch.dart';
import 'package:saydaliati/features/sales/presentation/providers/sale_invoice_printer.dart';
import 'package:saydaliati/features/sales/presentation/utils/invoice_pdf.dart';
import 'package:saydaliati/features/sales/sale_providers.dart';
import 'package:saydaliati/features/settings/report_pharmacy_name.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';

/// فاتورةٌ واحدة: شريط أدواتها، جدولها، ملخّصها، وحفظها.
///
/// **كلّ حالةٍ تخصّ فاتورةً تعيش هنا** — الأسطر، العميل، العملة، الخصم، حالة
/// الإرسال. هذا ما يمنع التداخل بين الألسنة: لكلّ لسانٍ نسخةُ [State] خاصّة
/// به، فلا يوجد حقلٌ مشترك يكتب فيه اثنان. وبقاؤها حيّةً وهي مخفيّة من
/// `IndexedStack` في الأب — فالعودة إلى لسانٍ تُظهره كما تُرك: نصُّه، وموضع
/// تمريره، وما كُتب نصفَه في حقوله.
///
/// الكاتلوغ **ليس** هنا: الرفّ واحدٌ مهما تعدّدت الفواتير، ونسخُه مع كل لسان
/// كان سيحمّل ٢٢ ألف صنفٍ مرّةً لكل فاتورة.
/// نتيجةُ محاولة جلب دفعات دواء — تُفرّق العلل الثلاث التي تنتهي كلّها
/// بقائمةٍ فارغة، ولكلٍّ منها إصلاحٌ مختلف عند المستخدم.
enum _BatchLoad {
  /// وصلت القائمة (وقد تكون فارغة فعلاً — مخزونه صفر).
  loaded,

  /// لا مستودع افتراضي في الإعدادات، فلا سبيل إلى سؤال الخادم أصلاً.
  noWarehouse,

  /// الطلب فشل (شبكة أو خادم)، أو زالت اللوحة قبل وصوله.
  failed,
}

class PosInvoicePane extends ConsumerStatefulWidget {
  const PosInvoicePane({required this.lineQuantities, super.key});

  /// معرّف الدواء ← كميّته على **هذه** الفاتورة. تكتبه اللوحة ويقرؤه الأب.
  ///
  /// مُبلِّغٌ لا حالة: الحالةُ هي [_lines] وتبقى هنا. والغرض أن يرى الكاتلوغ
  /// المشترك ما على الفاتورة المفتوحة فيُميّز كروتَه — ولو قُرئ ذلك من
  /// `GlobalKey.currentState` لما أُعيد بناءُ الكاتلوغ حين تتبدّل الأسطر،
  /// فتبقى الكروت بلا تمييزٍ حتى يُعاد بناء الصفحة لسببٍ آخر.
  ///
  /// يملكه الأب ويتخلّص منه: اللسان قد يُغلَق وهذه اللوحة معه.
  final ValueNotifier<Map<String, double>> lineQuantities;

  @override
  ConsumerState<PosInvoicePane> createState() => PosInvoicePaneState();
}

/// علنيّة عمداً: الأب ينادي [addMedicine] حين يُنقَر كرتٌ في الكاتلوغ، ويقرأ
/// [hasLines] ليرسم نقطة اللسان. وما عدا ذلك خاصٌّ بها.
class PosInvoicePaneState extends ConsumerState<PosInvoicePane> {
  final List<PosLine> _lines = [];
  final TextEditingController _discountCtrl = TextEditingController();

  String? _customerId;
  String? _currencyId;
  PaymentMethod _payMethod = PaymentMethod.cash;
  bool _submitting = false;

  /// خصم على مستوى الفاتورة — مبلغ بعملة الفاتورة.
  double _invoiceDiscount = 0;

  /// فيها أسطر؟ يقرؤه الأب لنقطة اللسان ولتأكيد الإغلاق.
  bool get hasLines => _lines.isNotEmpty;

  /// يُبلّغ الأبَ بما على الفاتورة الآن — بعد كل تغيّرٍ في الأسطر أو كمياتها.
  ///
  /// لا يُعيد النشر إن لم تتبدّل الخريطة فعلاً: الكتابة في حقل الكمية تُنادِيه
  /// عند كل حرف، وإعادةُ بناء شبكةٍ من الكروت عند كل ضغطةٍ لا تُغيّر شيئاً
  /// هدرٌ يُحَسّ في سرعة الكتابة.
  void _publishLines() {
    final next = <String, double>{};
    for (final line in _lines) {
      next[line.medicine.id] = (next[line.medicine.id] ?? 0) + line.quantity;
    }
    final current = widget.lineQuantities.value;
    if (current.length == next.length &&
        next.entries.every((e) => current[e.key] == e.value)) {
      return;
    }
    widget.lineQuantities.value = next;
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    _discountCtrl.dispose();
    super.dispose();
  }

  // ── العملة ───────────────────────────────────────────────────────────────

  Currency? get _base => ref.read(baseCurrencyProvider);

  List<Currency> get _currencies =>
      ref.read(currenciesProvider).value ?? const <Currency>[];

  /// العملة المختارة، والأساسيةُ افتراضاً حتى يختار المستخدم غيرها.
  Currency? _selectedCurrency(Currency? base, List<Currency> currencies) {
    final id = _currencyId;
    if (id == null || id.isEmpty) return base;
    return currencies.where((c) => c.id == id).firstOrNull ?? base;
  }

  /// إعادة تسعير الأسطر عند تبديل العملة — تُلغي أي تعديل يدويّ للسعر، وهو
  /// المقصود: سعرٌ كُتب بالليرة لا معنى له بعد التحويل إلى الدولار.
  void _repriceLines(Currency? base, Currency? from, Currency? to) {
    for (final line in _lines) {
      line.currencyCode = to?.code ?? base?.code ?? '';
      line.unitPrice = MoneyPrecision.round(
        convertFromBase(line.unit.salePrice, base, to),
        line.currencyCode,
      );
      // الخصم مبلغٌ بعملة الفاتورة، فيُحوَّل معها: خصمُ ٥٠٠ ليرة يبقى ٥٠٠
      // بعد التبديل إلى الدولار وكأنه صار ٥٠٠ دولاراً.
      line.discount = convertFromBase(
        convertToBase(line.discount, base, from),
        base,
        to,
      );
      line.syncPriceText();
    }
    _invoiceDiscount = convertFromBase(
      convertToBase(_invoiceDiscount, base, from),
      base,
      to,
    );
    _discountCtrl.text = _invoiceDiscount > 0
        ? Formatters.editable(_invoiceDiscount)
        : '';
  }

  /// عملةٌ بلا سعر صرف لا تُختار قبل تحديده: تحويلُها يعيد المبلغ كما هو،
  /// فيُباع ما سعرُه مئةُ ليرة بمئة دولار.
  Future<void> _selectCurrency(Currency picked) async {
    final c = await ensureCurrencyRated(context, ref, picked);
    if (c == null || !mounted) return;
    final from = _selectedCurrency(_base, _currencies);
    setState(() {
      _currencyId = c.id;
      _repriceLines(_base, from, c);
    });
  }

  // ── الأسطر ───────────────────────────────────────────────────────────────

  /// يُضيف دواءً إلى **هذه** الفاتورة. ينادِيه الأب عن الكاتلوغ المشترك.
  void addMedicine(Medicine medicine) {
    final unit =
        medicine.units.where((u) => u.isDefault).firstOrNull ??
        medicine.units.firstOrNull;
    if (unit == null) {
      AppSnackbar.error(context, 'هذا الدواء لا يملك وحدة مسعَّرة');
      return;
    }

    final base = _base;
    final selected = _selectedCurrency(base, _currencies);

    // النقر على دواءٍ موجود يرفع كميّته: الكاشير الذي ينقر الدواء مرّتين
    // يقصد اثنتين منه لا سطرين متطابقين يجمعهما بعينه عند المراجعة.
    final existing = _lines
        .where(
          (l) => l.medicine.id == medicine.id && l.unit.unitId == unit.unitId,
        )
        .firstOrNull;
    if (existing != null) {
      setState(() {
        existing.quantity += 1;
        existing.syncQuantityText();
      });
      _publishLines();
      return;
    }

    final code = selected?.code ?? base?.code ?? '';
    final line = PosLine(
      medicine: medicine,
      unit: unit,
      price: MoneyPrecision.round(
        convertFromBase(unit.salePrice, base, selected),
        code,
      ),
      currencyCode: code,
    );
    setState(() => _lines.add(line));
    _publishLines();
    // بعد الإضافة لا قبلها: السطر يظهر فوراً، والدفعة تلحق به.
    unawaited(_loadBatches(line));
  }

  /// هل انقضت صلاحيةُ الدفعة؟ (بلا تاريخٍ = غير منتهية)
  static bool _isExpiredBatch(MedicineBatch b) =>
      (batchDaysLeft(b) ?? 0) < 0;

  /// يجلب دفعات الدواء ويختار **أقربَها انتهاءً من غير المنتهية** افتراضاً.
  ///
  /// المنتهيةُ لا تُختار تلقائياً: FEFO قاعدةُ أقربِ صالحٍ لا أقربِ تاريخ —
  /// اختيارُ منتهيةٍ بصمتٍ يبيعها بلا علم الكاشير. فإن كانت الدفعاتُ كلُّها
  /// منتهية اختيرت الأولى **مع تحذيرٍ صريح**؛ وإن اختلط صالحٌ بمنتهٍ فلا
  /// تنويهَ — إلا أن يختار الكاشيرُ المنتهيةَ بيده من المنتقي فيُنبَّه.
  ///
  /// الفشل لا يُوقف البيع: اختيار الدفعة **تحسينٌ** لا شرط — الخادم يطبّق
  /// FEFO بنفسه حين لا يصله `stockId`. وإيقافُ البيع لأن قائمة الدفعات لم
  /// تصل يُعطّل الصندوق على عطلٍ لا أثر له في النتيجة.
  ///
  /// لكنّه **يُبلَّغ** لا يُبتلَع: تُعاد علّةُ الفشل إلى المنادي ليقولها إن
  /// كان المستخدم ينتظر نتيجة. الابتلاع الصامت كان يجعل «اختيار الدفعة»
  /// بنداً يُنقَر فلا يحدث شيء — لا نافذة ولا رسالة — فيُقرأ عطلاً في
  /// البرنامج وهو إعدادٌ ناقص أو شبكةٌ منقطعة.
  Future<_BatchLoad> _loadBatches(PosLine line) async {
    final warehouseId = await ref.read(defaultWarehouseIdProvider.future);
    if (!mounted) return _BatchLoad.failed;
    if (warehouseId == null || warehouseId.isEmpty) {
      return _BatchLoad.noWarehouse;
    }
    try {
      final batches = await ref
          .read(batchRepositoryProvider)
          .forMedicine(line.medicine.id, warehouseId);
      if (!mounted) return _BatchLoad.failed;
      final firstValid =
          batches.where((b) => !_isExpiredBatch(b)).firstOrNull;
      final allExpired = batches.isNotEmpty && firstValid == null;
      setState(() {
        line.batches = batches;
        line.selectedBatch =
            firstValid ?? (batches.isNotEmpty ? batches.first : null);
      });
      if (allExpired) {
        AppSnackbar.error(context,
            '«${line.medicine.displayName}» منتهي الصلاحية — كل دفعاته منتهية');
      }
      return _BatchLoad.loaded;
    } catch (_) {
      // تُترك الدفعة بلا اختيار — انظر التوثيق أعلاه.
      return _BatchLoad.failed;
    }
  }

  /// «اختيار الدفعة» من قائمة السطر.
  ///
  /// يُحاول الجلب أوّلاً حين تكون القائمة فارغة: الجلبُ الأول قد يكون فشل
  /// (الشبكة، أو مستودعٌ لم يصل بعد)، ورفضُ الفتح حينها يترك المستخدم أمام
  /// بندٍ لا يفعل شيئاً بلا سبب ظاهر.
  ///
  /// وحين لا تُفتَح النافذة **تُقال العلّة بعينها**: «لا مستودع» يُصلَح من
  /// الإعدادات، و«تعذّر الجلب» يُعاد المحاولة، و«لا دفعات» يُقبل كما هو —
  /// وثلاثتها كانت رسالةً واحدة غامضة أو لا رسالة أصلاً.
  Future<void> pickBatch(PosLine line) async {
    var outcome = _BatchLoad.loaded;
    if (line.batches.isEmpty) {
      outcome = await _loadBatches(line);
      if (!mounted) return;
    }
    if (line.batches.isEmpty) {
      AppSnackbar.error(context, switch (outcome) {
        _BatchLoad.noWarehouse =>
          'لم يُحدَّد المستودع الافتراضي — حدّده من الإعدادات',
        _BatchLoad.failed => 'تعذّر جلب الدفعات — تحقّق من الاتصال',
        _BatchLoad.loaded => 'لا دفعات لهذا الدواء — مخزونه صفر',
      });
      return;
    }
    final picked = await showBatchPickerDialog(
      context,
      medicineName: line.medicine.displayName,
      batches: line.batches,
      selectedStockId: line.selectedBatch?.stockId,
    );
    if (picked == null || !mounted) return;
    setState(() => line.selectedBatch = picked);
    // تنويهٌ عند اختيار دفعةٍ منتهية بيد الكاشير — الاختلاطُ وحده لا يُنبَّه
    // عليه، فالافتراضيةُ أقربُ الصالحات.
    if (_isExpiredBatch(picked)) {
      AppSnackbar.warning(context,
          'انتبه: اخترت دفعةً منتهية الصلاحية (${picked.expiryLabel}) لـ «${line.medicine.displayName}»');
    }
  }

  void _onQuantityChanged(PosLine line, String raw) {
    // لا `syncQuantityText` هنا: الكتابة مصدرُها الحقل نفسه، وإعادةُ كتابته
    // أثناء الكتابة تقفز بالمؤشّر إلى آخر النصّ عند كل حرف.
    setState(() => line.quantity = Formatters.parse(raw) ?? 0);
    _publishLines();
  }

  void _onPriceChanged(PosLine line, String raw) {
    setState(() => line.unitPrice = Formatters.parse(raw) ?? 0);
  }

  void _onStep(PosLine line, double delta) {
    final next = line.quantity + delta;
    if (next <= 0) {
      _removeLine(line);
      return;
    }
    setState(() {
      line.quantity = next;
      line.syncQuantityText();
    });
    _publishLines();
  }

  void _removeLine(PosLine line) {
    setState(() => _lines.remove(line));
    _publishLines();
    // التخلّص بعد الإطار: المتحكّم ما يزال مربوطاً بحقلٍ معروضٍ في شجرة هذا
    // الإطار، والتخلّصُ منه الآن يرمي أثناء البناء التالي.
    WidgetsBinding.instance.addPostFrameCallback((_) => line.dispose());
  }

  /// «خصم على السطر» من قائمة الثلاث نقاط.
  Future<void> _editLineDiscount(PosLine line) async {
    final base = _base;
    final selected = _selectedCurrency(base, _currencies);
    final code = selected?.code ?? base?.code ?? '';

    final value = await showLineDiscountDialog(
      context,
      medicineName: line.medicine.displayName,
      currentDiscount: line.discount,
      lineGrossTotal: line.grossTotal,
      currencyCode: code,
    );
    if (value == null || !mounted) return;
    setState(() => line.discount = value);
  }

  void _onInvoiceDiscountChanged(String raw) {
    setState(() => _invoiceDiscount = Formatters.parse(raw) ?? 0);
  }

  void _clearInvoice() {
    final removed = List<PosLine>.from(_lines);
    setState(() {
      _lines.clear();
      _invoiceDiscount = 0;
      _discountCtrl.clear();
    });
    _publishLines();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final line in removed) {
        line.dispose();
      }
    });
  }

  // ── الحفظ ────────────────────────────────────────────────────────────────

  /// مجموع الأسطر بعد خصوماتها، قبل خصم الفاتورة.
  double get _total => MoneyPrecision.round(
    _lines.fold(0.0, (sum, l) => sum + l.total),
    _lines.isEmpty ? '' : _lines.first.currencyCode,
  );

  /// ما يُطالَب به الزبون فعلاً — ولا يهبط دون الصفر.
  double get _net {
    final net = _total - _invoiceDiscount;
    return net < 0 ? 0 : net;
  }

  /// الكمية بالوحدة الأساسية — بها يُمسَك المخزون، لا بوحدة السطر.
  ///
  /// سطرٌ بوحدة «علبة» معاملُها ٢٠ يسحب عشرين حبّة لا علبةً واحدة؛ ومقارنةُ
  /// «٢» بالمتاح «١٥ حبة» كانت تُجيز بيعاً يُفرّغ الرفّ ويُبقي الرقم موجباً.
  double _baseQty(PosLine line) {
    final factor = line.unit.conversionFactor > 0
        ? line.unit.conversionFactor
        : 1;
    return line.quantity * factor;
  }

  /// أسماء الأدوية التي تتجاوز كميّتها المطلوبة المتاحَ في المستودع.
  ///
  /// دواءٌ لا دفعة له في الكاش **يُتجاوَز** لا يُمنَع: الخادم هو المرجع،
  /// ومنعُ بيعٍ بسبب كاشٍ لم يصل بعد يُعطّل الصندوق على عطلٍ ليس عطلَه.
  List<String> _overStockMedicines() {
    final stocks = ref.read(stockListProvider).value;
    if (stocks == null) return const [];

    final available = <String, double>{};
    for (final s in stocks) {
      available[s.medicineId] =
          (available[s.medicineId] ?? 0) + s.quantityAvailable;
    }

    final required = <String, double>{};
    final names = <String, String>{};
    for (final line in _lines) {
      required[line.medicine.id] =
          (required[line.medicine.id] ?? 0) + _baseQty(line);
      names[line.medicine.id] = line.medicine.displayName;
    }

    final short = <String>[];
    for (final entry in required.entries) {
      final have = available[entry.key];
      if (have != null && entry.value > have) short.add(names[entry.key]!);
    }
    return short;
  }

  /// يمنع البيع في السالب أو يستأذن فيه، حسب إعداد الخادم.
  ///
  /// يعيد `false` حين يجب أن يتوقّف الحفظ.
  Future<bool> _passesStockGuard() async {
    final short = _overStockMedicines();
    if (short.isEmpty) return true;

    final allowNegative = await ref.read(allowNegativeSaleProvider.future);
    if (!mounted) return false;

    if (!allowNegative) {
      AppSnackbar.error(
        context,
        '${AppStrings.insufficientStockBody} ${short.join('، ')}',
      );
      return false;
    }
    // مسموحٌ به، ولا يُمرَّر صامتاً: رصيدٌ سالب قرارُ صاحب الصيدلية لا أثرٌ
    // جانبي لنقرةٍ على «حفظ».
    final ok = await showConfirmationDialog(
      context,
      title: AppStrings.negativeStockTitle,
      message: '${AppStrings.negativeStockBody}\n${short.join('، ')}',
      confirmLabel: AppStrings.continueLabel,
    );
    return ok && mounted;
  }

  Future<void> _save({bool print = false}) async {
    // حارسُ النقر المزدوج يُرفَع قبل أول await لا بعده: جلبُ المستودع
    // وحارسُ المخزون جولتا شبكةٍ يبقى الزرُّ خلالهما مفعَّلاً، ونقرتان
    // بفاصل جزءٍ من الثانية كانتا تدخلان هنا مرتين بمفتاحَي
    // clientRequestId مختلفين — فاتورتان وخصمُ مخزونٍ مزدوج.
    if (_submitting) return;
    if (_lines.isEmpty) {
      AppSnackbar.error(context, 'الفاتورة فارغة، أضف دواءً على الأقل');
      return;
    }
    if (_lines.any((l) => l.quantity <= 0)) {
      AppSnackbar.error(context, 'ثمّة سطر بكمية صفر — صحّحه أو احذفه');
      return;
    }
    // خصمٌ يفوق الفاتورة يُرفَض هنا لا يُقصّ بصمت: الصامتُ يحفظ رقماً غير
    // الذي رآه الكاشير على الشاشة.
    if (_invoiceDiscount > _total) {
      AppSnackbar.error(context, 'خصم الفاتورة أكبر من إجماليها');
      return;
    }

    // الآجل دينٌ على عميلٍ بعينه؛ والخادم يرفضه بلا عميل.
    if (_payMethod.requiresParty && (_customerId?.isEmpty ?? true)) {
      AppSnackbar.error(context, AppStrings.creditSaleNeedsCustomer);
      return;
    }

    final base = _base;
    if (base == null) {
      AppSnackbar.error(context, 'لا توجد عملة أساسية، تحقق من الإعدادات');
      return;
    }

    setState(() => _submitting = true);
    FocusScope.of(context).unfocus();
    try {
      final warehouseId = await ref.read(defaultWarehouseIdProvider.future);
      if (!mounted) return;
      if (warehouseId == null || warehouseId.isEmpty) {
        AppSnackbar.error(context, 'لم يُحدَّد المستودع، تحقق من الإعدادات');
        return;
      }

      // آخر حارسٍ قبل الإرسال: بعده يُستهلك المخزون فعلاً.
      if (!await _passesStockGuard()) return;
      if (!mounted) return;

      await _submitInvoice(base, warehouseId, print: print);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// حسابُ استلام المبلغ، أو `null` ليختار الخادم.
  ///
  /// النقد يتركه للخادم: يقيّده على صندوق عملة الفاتورة. أمّا البطاقة والتحويل
  /// والمحفظة فمالُها لا يدخل الدرج، فتُقيَّد على البنك — وإلّا زاد رصيدُ
  /// الصندوق عمّا فيه فعلاً عند الجرد.
  Future<String?> _receivingAccountId(PaymentMethod method, String currencyId) async {
    if (method == PaymentMethod.cash || method == PaymentMethod.credit) {
      return null;
    }
    final result = await ref.read(accountRepositoryProvider).getAll();
    final accounts = result.fold((list) => list, (_) => const <Account>[]);
    return bankAccountFor(accounts, currencyId)?.id;
  }

  /// الفاتورةُ كما يراها الكاشير على الشاشة: بأسطرها وعملتها ومبالغها.
  SaleInvoiceDoc _printable(
    String currencyCode,
    PaymentMethod method,
    DateTime date,
  ) {
    final customer = (ref.read(customersProvider).value ?? const <Customer>[])
        .where((c) => c.id == _customerId)
        .firstOrNull;
    return SaleInvoiceDoc(
      invoiceNumber: 0,
      date: date,
      customerName: customer?.fullName ?? '',
      paymentLabel: method.label,
      currencyCode: currencyCode,
      discount: _invoiceDiscount,
      total: _net,
      lines: mergeFreeLines([
        for (final l in _lines)
          (
            name: l.medicine.displayName,
            unit: l.unit.unitName,
            quantity: l.quantity,
            price: l.unitPrice,
            discount: l.discount,
            total: l.total,
          ),
      ]),
    );
  }

  /// يطبع بعد الحفظ دون أن يحبس الشاشة: الزبونُ التالي لا ينتظر الطابعة.
  /// الحفظُ تمّ، ففشلُ الطباعة رسالةٌ لا تراجُع — وتُعاد من سجلّ المبيعات.
  Future<void> _print(SaleInvoiceDoc doc, String saleId) async {
    try {
      final sales = ref.read(saleRepositoryProvider);
      final printer = ref.read(saleInvoicePrinterProvider);
      final pharmacyName = await ref.read(reportPharmacyNameProvider)();
      final saved =
          saleId.isEmpty ? null : (await sales.getSale(saleId)).valueOrNull;
      await printer(
        saved == null ? doc : doc.numbered(saved.invoiceNumber),
        pharmacyName: pharmacyName,
      );
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context,
            'حُفظت الفاتورة وتعذّرت طباعتها — تُطبع من سجلّ المبيعات');
      }
    }
  }

  Future<void> _submitInvoice(
    Currency base,
    String warehouseId, {
    required bool print,
  }) async {
    final selected = _selectedCurrency(base, _currencies);
    final payMethod = _payMethod;
    final paymentAccountId =
        await _receivingAccountId(payMethod, selected?.id ?? base.id);
    if (!mounted) return;
    final foreign = selected != null && selected.id != base.id;
    // لا تُرسَل المبالغ بعملتها الأصلية إلا إلى خادمٍ يفهم العلم: خادمٌ أقدم
    // يتجاهله فيقرأ ١٠٠ دولار على أنها ١٠٠ ليرة.
    final serverConverts =
        foreign &&
        ref.read(serverCapabilitiesProvider).value?.amountsInOriginalCurrency ==
            true;
    double toBase(double v) => convertToBase(v, base, selected);

    final input = CreateSaleInput(
      currencyId: base.id,
      customerId: (_customerId?.isNotEmpty ?? false) ? _customerId : null,
      warehouseId: warehouseId,
      saleDate: DateTime.now(),
      originalCurrencyId: foreign ? selected.id : null,
      exchangeRate: (foreign && base.exchangeRate > 0)
          ? selected.exchangeRate / base.exchangeRate
          : 1,
      amountsInOriginalCurrency: serverConverts,
      totalAmount: serverConverts ? _net : toBase(_net),
      discountAmount: serverConverts
          ? _invoiceDiscount
          : toBase(_invoiceDiscount),
      paymentMethod: payMethod,
      paymentAccountId: paymentAccountId,
      lines: [
        for (final l in _lines)
          CreateSaleLineInput(
            medicineId: l.medicine.id,
            unitId: l.unit.unitId,
            individual: serverConverts ? l.unitPrice : toBase(l.unitPrice),
            quantity: l.quantity,
            baseQuantity: l.quantity *
                (l.unit.conversionFactor > 0 ? l.unit.conversionFactor : 1),
            discount: serverConverts ? l.discount : toBase(l.discount),
            // الدفعة المختارة؛ و`null` تفويضٌ للخادم بتطبيق FEFO.
            stockId: l.selectedBatch?.stockId,
          ),
      ],
    );

    final result = await ref.read(saleRepositoryProvider).createSale(input);
    if (!mounted) return;

    result.fold((saleId) {
      if (print) {
        // تُلتقط قبل أن تُفرَّغ اللوحة.
        unawaited(_print(
          _printable(selected?.code ?? base.code, payMethod, input.saleDate),
          saleId,
        ));
      }
      _clearInvoice();
      setState(() {
        _customerId = null;
        _payMethod = PaymentMethod.cash;
      });
      refreshLedgerViews(ref);
      // المخزون وعدّاد فواتير اليوم تغيّرا بهذه البيعة — بلا إبطالٍ يبقى
      // الكرت يعد المباع ضمن المتاح حتى المزامنة التالية.
      ref
        ..invalidate(stockListProvider)
        ..invalidate(dashboardProvider);
      AppSnackbar.success(context, 'تم حفظ الفاتورة بنجاح');
    }, (failure) => showFailureSnackbar(context, failure));
  }

  // ── البناء ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final base = ref.watch(baseCurrencyProvider);
    final currencies =
        ref.watch(currenciesProvider).value ?? const <Currency>[];
    final customers = ref.watch(customersProvider).value ?? const <Customer>[];
    final selected = _selectedCurrency(base, currencies);
    final currencyCode = selected?.code ?? base?.code ?? '';

    return Column(
      children: [
        PosInvoiceToolbar(
          currencies: currencies,
          customers: customers,
          selectedCurrencyId: selected?.id,
          selectedCustomerId: _customerId,
          onCurrencySelected: _selectCurrency,
          onCustomerSelected: (c) => setState(() => _customerId = c.id),
          onCustomerCleared: () => setState(() => _customerId = null),
          onClearInvoice: _lines.isEmpty ? null : _clearInvoice,
        ),
        Expanded(
          child: PosInvoicePanel(
            lines: _lines,
            currencyCode: currencyCode,
            submitting: _submitting,
            onQuantityChanged: _onQuantityChanged,
            onPriceChanged: _onPriceChanged,
            onStep: _onStep,
            onRemove: _removeLine,
            onLineDiscount: _editLineDiscount,
            onPickBatch: pickBatch,
            invoiceDiscount: _invoiceDiscount,
            discountController: _discountCtrl,
            onInvoiceDiscountChanged: _onInvoiceDiscountChanged,
            paymentMethod: _payMethod,
            onPaymentMethodChanged: (m) => setState(() => _payMethod = m),
            onSave: _save,
            onSaveAndPrint: () => _save(print: true),
          ),
        ),
      ],
    );
  }
}
