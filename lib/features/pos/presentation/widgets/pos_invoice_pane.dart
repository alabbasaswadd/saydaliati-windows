import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/network/server_capabilities.dart';
import 'package:saydaliati/features/currencies/domain/currency_conversion.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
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
import 'package:saydaliati/features/sales/sale_providers.dart';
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
/// الكتالوج **ليس** هنا: الرفّ واحدٌ مهما تعدّدت الفواتير، ونسخُه مع كل لسان
/// كان سيحمّل ٢٢ ألف صنفٍ مرّةً لكل فاتورة.
class PosInvoicePane extends ConsumerStatefulWidget {
  const PosInvoicePane({super.key});

  @override
  ConsumerState<PosInvoicePane> createState() => PosInvoicePaneState();
}

/// علنيّة عمداً: الأب ينادي [addMedicine] حين يُنقَر كرتٌ في الكتالوج، ويقرأ
/// [hasLines] ليرسم نقطة اللسان. وما عدا ذلك خاصٌّ بها.
class PosInvoicePaneState extends ConsumerState<PosInvoicePane> {
  final List<PosLine> _lines = [];
  final TextEditingController _discountCtrl = TextEditingController();

  String? _customerId;
  String? _currencyId;
  bool _submitting = false;

  /// خصم على مستوى الفاتورة — مبلغ بعملة الفاتورة.
  double _invoiceDiscount = 0;

  /// فيها أسطر؟ يقرؤه الأب لنقطة اللسان ولتأكيد الإغلاق.
  bool get hasLines => _lines.isNotEmpty;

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
      line.unitPrice = convertFromBase(line.unit.salePrice, base, to);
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

  // ── الأسطر ───────────────────────────────────────────────────────────────

  /// يُضيف دواءً إلى **هذه** الفاتورة. ينادِيه الأب عن الكتالوج المشترك.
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
      return;
    }

    final line = PosLine(
      medicine: medicine,
      unit: unit,
      price: convertFromBase(unit.salePrice, base, selected),
    );
    setState(() => _lines.add(line));
    // بعد الإضافة لا قبلها: السطر يظهر فوراً، والدفعة تلحق به.
    unawaited(_loadBatches(line));
  }

  /// يجلب دفعات الدواء ويختار أقربَها انتهاءً افتراضاً.
  ///
  /// الفشل يُبتلَع عمداً: اختيار الدفعة **تحسينٌ** لا شرط — الخادم يطبّق
  /// FEFO بنفسه حين لا يصله `stockId`. وإيقافُ البيع لأن قائمة الدفعات لم
  /// تصل يُعطّل الصندوق على عطلٍ لا أثر له في النتيجة.
  Future<void> _loadBatches(PosLine line) async {
    final warehouseId = await ref.read(defaultWarehouseIdProvider.future);
    if (!mounted || warehouseId == null || warehouseId.isEmpty) return;
    try {
      final batches = await ref
          .read(batchRepositoryProvider)
          .forMedicine(line.medicine.id, warehouseId);
      if (!mounted) return;
      setState(() {
        line.batches = batches;
        line.selectedBatch = batches.isNotEmpty ? batches.first : null;
      });
    } catch (_) {
      // تُترك الدفعة بلا اختيار — انظر التوثيق أعلاه.
    }
  }

  /// «اختيار الدفعة» من قائمة السطر.
  ///
  /// يُحاول الجلب أوّلاً حين تكون القائمة فارغة: الجلبُ الأول قد يكون فشل
  /// (الشبكة، أو مستودعٌ لم يصل بعد)، ورفضُ الفتح حينها يترك المستخدم أمام
  /// بندٍ لا يفعل شيئاً بلا سبب ظاهر.
  Future<void> pickBatch(PosLine line) async {
    if (line.batches.isEmpty) {
      await _loadBatches(line);
      if (!mounted) return;
    }
    if (line.batches.isEmpty) {
      AppSnackbar.error(context, 'لا توجد دفعات متاحة لهذا الدواء');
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
  }

  void _onQuantityChanged(PosLine line, String raw) {
    // لا `syncQuantityText` هنا: الكتابة مصدرُها الحقل نفسه، وإعادةُ كتابته
    // أثناء الكتابة تقفز بالمؤشّر إلى آخر النصّ عند كل حرف.
    setState(() => line.quantity = Formatters.parse(raw) ?? 0);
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
  }

  void _removeLine(PosLine line) {
    setState(() => _lines.remove(line));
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final line in removed) {
        line.dispose();
      }
    });
  }

  // ── الحفظ ────────────────────────────────────────────────────────────────

  /// مجموع الأسطر بعد خصوماتها، قبل خصم الفاتورة.
  double get _total => _lines.fold(0.0, (sum, l) => sum + l.total);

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

  Future<void> _save() async {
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

    final base = _base;
    if (base == null) {
      AppSnackbar.error(context, 'لا توجد عملة أساسية، تحقق من الإعدادات');
      return;
    }
    final warehouseId = await ref.read(defaultWarehouseIdProvider.future);
    if (!mounted) return;
    if (warehouseId == null || warehouseId.isEmpty) {
      AppSnackbar.error(context, 'لم يُحدَّد المستودع، تحقق من الإعدادات');
      return;
    }

    // آخر حارسٍ قبل الإرسال: بعده يُستهلك المخزون فعلاً.
    if (!await _passesStockGuard()) return;
    if (!mounted) return;

    final selected = _selectedCurrency(base, _currencies);
    final foreign = selected != null && selected.id != base.id;
    // لا تُرسَل المبالغ بعملتها الأصلية إلا إلى خادمٍ يفهم العلم: خادمٌ أقدم
    // يتجاهله فيقرأ ١٠٠ دولار على أنها ١٠٠ ليرة.
    final serverConverts =
        foreign &&
        ref.read(serverCapabilitiesProvider).value?.amountsInOriginalCurrency ==
            true;
    double toBase(double v) => convertToBase(v, base, selected);

    setState(() => _submitting = true);
    FocusScope.of(context).unfocus();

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
      paymentMethod: PaymentMethod.cash,
      lines: [
        for (final l in _lines)
          CreateSaleLineInput(
            medicineId: l.medicine.id,
            unitId: l.unit.unitId,
            individual: serverConverts ? l.unitPrice : toBase(l.unitPrice),
            quantity: l.quantity,
            discount: serverConverts ? l.discount : toBase(l.discount),
            // الدفعة المختارة؛ و`null` تفويضٌ للخادم بتطبيق FEFO.
            stockId: l.selectedBatch?.stockId,
          ),
      ],
    );

    final result = await ref.read(saleRepositoryProvider).createSale(input);
    if (!mounted) return;
    setState(() => _submitting = false);

    result.fold((_) {
      _clearInvoice();
      setState(() => _customerId = null);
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
          onCurrencySelected: (c) => setState(() {
            final from = selected;
            _currencyId = c.id;
            _repriceLines(base, from, c);
          }),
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
            onSave: _save,
          ),
        ),
      ],
    );
  }
}
