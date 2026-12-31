import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/money/money_precision.dart';
import 'package:saydaliati/core/network/server_capabilities.dart';
import 'package:saydaliati/core/refresh/ledger_refresh.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/accounts/account_providers.dart';
import 'package:saydaliati/features/accounts/domain/entities/account.dart';
import 'package:saydaliati/features/accounts/presentation/widgets/account_picker_field.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/domain/net_price_hint.dart';
import 'package:saydaliati/features/catalog/presentation/add_catalog_with_opening_quantity.dart';
import 'package:saydaliati/features/catalog/presentation/ensure_catalog_rate.dart';
import 'package:saydaliati/features/catalog/presentation/widgets/net_price_hint_bar.dart';
import 'package:saydaliati/features/currencies/domain/currency_conversion.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currency_freshness.dart';
import 'package:saydaliati/features/currencies/presentation/widgets/currency_picker_field.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/medicine_providers.dart';
import 'package:saydaliati/features/medicines/presentation/medicine_scan_actions.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/medicines/presentation/widgets/medicine_picker_field.dart';
import 'package:saydaliati/features/medicines/presentation/widgets/medicine_source_picker.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_catalog_import_dialog.dart';
import 'package:saydaliati/features/purchases/domain/entities/create_purchase_input.dart';
import 'package:saydaliati/features/purchases/domain/entities/purchase.dart';
import 'package:saydaliati/features/purchases/domain/expiry_month.dart';
import 'package:saydaliati/features/purchases/presentation/pages/purchases_page.dart';
import 'package:saydaliati/features/purchases/presentation/widgets/month_year_picker.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/shortcuts/domain/shortcut_action.dart';
import 'package:saydaliati/features/shortcuts/presentation/shortcuts_scope.dart';
import 'package:saydaliati/features/shortcuts/presentation/widgets/save_shortcut.dart';
import 'package:saydaliati/features/shortcuts/presentation/widgets/shortcut_hints_bar.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/suppliers/domain/entities/supplier.dart';
import 'package:saydaliati/features/suppliers/presentation/widgets/supplier_picker_field.dart';
import 'package:saydaliati/features/suppliers/supplier_providers.dart';
import 'package:saydaliati/features/tutorials/presentation/tutorial_help.dart';
import 'package:saydaliati/services/barcode_scanner.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/buttons/app_button.dart';
import 'package:saydaliati/shared/widgets/cards/app_cards.dart';
import 'package:saydaliati/shared/widgets/cards/invoice_total_badge.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/dialogs/entity_form_dialog.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/filters/header_fields.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/grids/grid_line_focus.dart';
import 'package:saydaliati/shared/widgets/inputs/app_date_picker.dart';
import 'package:saydaliati/shared/widgets/inputs/app_dropdown.dart';
import 'package:saydaliati/shared/widgets/inputs/app_number_field.dart';
import 'package:saydaliati/shared/widgets/inputs/app_toolbar_field.dart';
import 'package:trina_grid/trina_grid.dart';
import 'package:uuid/uuid.dart';

/// Plain, parse-safe number string (no thousands separators) — the price/qty
/// fields are read back with `double.tryParse`, which rejects grouped values.
String _plainNum(num v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

class _PurLine {
  _PurLine({required this.medicine, required this.unitId, double unitPrice = 0}) {
    suggest(unitPrice);
    qty.text = '1';
  }

  void suggest(double unitPrice) {
    price.text = unitPrice == 0 ? '' : _plainNum(unitPrice);
    suggested = unitPrice == 0 ? null : unitPrice;
  }

  NetPriceHint netHint = NetPriceHint.none;

  /// هل ما زالت القيمة هي المقترَحة (لم يلمسها المستخدم)؟
  bool get holdsSuggestion {
    final s = suggested;
    if (s == null) return price.text.trim().isEmpty;
    final current = double.tryParse(price.text.trim());
    return current != null && (current - s).abs() < 0.005;
  }

  final Medicine medicine;
  String unitId;

  /// آخر تكلفة اقترحها البرنامج لهذا السطر (بعملة الفاتورة). تُقارَن بالقيمة
  /// الحالية لمعرفة ما إذا كان المستخدم قد عدّلها يدوياً — فتغيير النسبة لا
  /// يدوس على تعديل متعمَّد.
  double? suggested;

  DateTime? expiry;
  // باركود لدواء بلا باركود (يُرسَل مع الفاتورة ويُحدّث الدواء).
  String? scannedBarcode;
  final price = TextEditingController();
  final qty = TextEditingController();

  /// كمية البونص — منفصلة عن الكمية المدفوعة: دمجهما يُفقد أثر البونص في
  /// الفاتورة وفي التقارير، وهو بيتُ القصيد.
  final bonus = TextEditingController();
  final discount = TextEditingController();

  final barcodeCtrl = TextEditingController();

  /// سعر البيع للعموم لوحدة هذا السطر.
  ///
  /// يُهيّأ من سعر الدواء الحالي ويُرسَل مع الفاتورة — الخادم يكتبه على
  /// `MedicineUnitPrice.SalePrice` إن تغيّر (راجع `ApplySalePricesAsync`).
  /// فالاستلام والتسعير فعلٌ واحد بدل رحلةٍ ثانية إلى شاشة الأدوية.
  final salePrice = TextEditingController();

  double get salePriceAmt => double.tryParse(salePrice.text.trim()) ?? 0;

  double get discountAmt => double.tryParse(discount.text.trim()) ?? 0;

  double get lineTotal =>
      (double.tryParse(price.text.trim()) ?? 0) *
          (double.tryParse(qty.text.trim()) ?? 0) -
      discountAmt;

  double get bonusQty => double.tryParse(bonus.text.trim()) ?? 0;

  /// سطرٌ بلا كمية مدفوعة — كلفته لا معنى لها فتُقفَل خليّته ويُمَيَّز
  /// بإشارة بجانب اسم المادة. **محسوبة لا عَلَماً يُضبَط يدوياً**: تصحّ فور
  /// الإضافة عبر زرّ «قلم بونص» (كميته صفر منذ الإنشاء)، وتصحّ أيضاً لسطرٍ
  /// استُرجِع من فاتورة محفوظة (`_prefillFromPurchase` يكتب الكمية المحفوظة
  /// كما هي)، ولسطر عادي صفّر المستخدم كميته يدوياً — بلا حاجة لعلَمٍ منفصل
  /// قد يغيب في أحد هذه المسارات فيُفلِت القفلَ والتمييز.
  bool get isBonusOnly => (double.tryParse(qty.text.trim()) ?? 0) <= 0;

  void dispose() {
    price.dispose();
    qty.dispose();
    bonus.dispose();
    discount.dispose();
    barcodeCtrl.dispose();
    salePrice.dispose();
  }
}

/// Create a purchase invoice (POS-style): pick medicines, set cost + quantity +
/// expiry per line, then save. Feeds stock on the backend.
class PurchaseCreatePage extends ConsumerStatefulWidget {
  const PurchaseCreatePage({
    this.purchaseToEdit,
    this.isOpeningBalance = false,
    super.key,
  });

  /// When set, the page edits this existing invoice (prefills its lines and saves
  /// via update) instead of creating a new one.
  final Purchase? purchaseToEdit;

  /// وضع "فاتورة أول المدة": بلا مورّد ولا عملة ولا حساب دفع — المبلغ يُقيَّد
  /// مقابل رأس المال مباشرة (راجع `CreatePurchaseHandler`)، فلا معنى لهذه
  /// الحقول هنا أصلاً. عند التعديل تُشتقّ القيمة من `purchaseToEdit.isOpeningBalance`
  /// في نقطة الفتح (قائمة الفواتير)، لا هنا.
  final bool isOpeningBalance;

  @override
  ConsumerState<PurchaseCreatePage> createState() => _PurchaseCreatePageState();
}

class _PurchaseCreatePageState extends ConsumerState<PurchaseCreatePage> {
  final List<_PurLine> _lines = [];

  /// مفتاح تكرار واحد لعمر هذه الفاتورة على الشاشة: «انتهت المهلة» بعد
  /// نجاح الخادم فعلياً ثم ضغطُ «حفظ» ثانيةً كان يسجّل فاتورتين — الخادم
  /// يكتشف المفتاح المكرر ويعيد الموجودة (نفس آلية البيع).
  /// مفتاحُ حماية التكرار — ثابتٌ عبر **محاولات** الفاتورة الواحدة (مهلةُ
  /// شبكةٍ فإعادةُ ضغط «حفظ» لا تُنشئ نسخةً ثانية)، ويتجدّد بعد كل حفظٍ
  /// ناجح: الشاشةُ تُصفَّر للفاتورة التالية ولا تُعاد بناؤها، وبقاؤه كما
  /// هو كان يجعل الخادمَ يعيد الفاتورةَ الأولى بصمتٍ لكلِّ ما بعدها —
  /// «تم الحفظ» على الشاشة ولا فاتورةَ في الدفاتر.
  String _clientRequestId = const Uuid().v4();

  /// آخر كاتلوغ أدوية معروف — اختصار «إضافة مادة» يُستدعى من خارج دورة
  /// البناء فيحتاج آخر قيمة معروفة (نفس حل فاتورة المبيعات).
  List<Medicine> _lastCatalog = const [];

  /// نسبة سعر الشراء المقترَح من سعر المبيع. الافتراضي 82%، ويغيّره
  /// المستخدم من شريحة النسبة في ترويسة الفاتورة.
  double _costPercent = _defaultCostPercent;
  static const double _defaultCostPercent = 82;

  /// سعرُ بيع الوحدة (العموم) نصّاً، محوَّلاً إلى عملة الفاتورة. فارغٌ إن
  /// لم يُسعَّر بعد — فلا يُكتب صفرٌ يبدو سعراً.
  String _salePriceText(MedicineUnit unit, Currency? base, Currency? selected) {
    if (unit.salePrice <= 0) return '';
    return _plainNum(convertFromBase(unit.salePrice, base, selected));
  }

  /// التكلفة المقترَحة لوحدة بعملة الفاتورة: سعرُ النت إن عُرف، وإلا سعر
  /// مبيعها × النسبة. ومَن لا تشمل باقتُه سعرَ النت يكتب سعرَه بنفسه: صفرٌ
  /// هنا خانةٌ فارغة.
  double _suggestedCost(MedicineUnit unit, NetPriceHint hint, Currency? base,
          Currency? selected) =>
      _netPriceOf(unit, hint, base, selected) ??
      (_netDenied
          ? 0
          : convertFromBase(unit.salePrice * _costPercent / 100, base, selected));

  bool get _netDenied =>
      ref.read(planAccessProvider).denies(PlanKeys.netPrices);

  /// سعرُ النت لوحدةٍ بعملة الفاتورة، أو `null` حين لا يُعرف.
  double? _netPriceOf(MedicineUnit? unit, NetPriceHint hint, Currency? base,
      Currency? selected) {
    final net = hint.forUnit(unit);
    return net == null
        ? null
        : MoneyPrecision.round(
            convertFromBase(net, base, selected), selected?.code);
  }

  MedicineUnit? _unitOf(_PurLine line) =>
      line.medicine.units.where((u) => u.unitId == line.unitId).firstOrNull;

  Currency? _selectedCurrency(Currency? base) =>
      (ref.read(currenciesProvider).value ?? const <Currency>[])
          .where((c) => c.id == _effectiveCurrencyId(base))
          .firstOrNull;

  /// تبديل عملة الفاتورة: يُحوِّل أسعار الأسطر المكتوبة بسعر الصرف.
  ///
  /// الكلفة المكتوبة قيمةٌ اقتصادية لا رقمٌ مجرَّد: مَن كتب ١٥٠٠ ليرة ثم
  /// بدّل إلى الدولار يقصد **ما يعادلها**، لا ١٥٠٠ دولاراً. وكان الرقم يبقى
  /// كما هو فيُضاعَف ثمن الفاتورة آلاف المرّات بتبديل حقلٍ واحد — ولا شيء
  /// يُنبّه.
  ///
  /// والأسطر التي ما زالت تحمل الكلفة المقترَحة تُحسَب من جديد بالعملة
  /// الجديدة (لا تُحوَّل) فتبقى مطابقة للنسبة بالضبط بلا انحراف تدوير.
  void _changeCurrency(String newCurrencyId, Currency? base) {
    // تعديلُ فاتورةٍ محفوظة لا يُبدّل عملتَها — انظر تعليقَ `enabled` على
    // مُنتقي العملة. والحارسُ هنا لا هناك وحدَه لأنّ مُنتقيَ حساب الدفع
    // يستدعي هذه الدالة أيضاً، فاختيارُ صندوقٍ بالدولار كان يُبدّل عملةَ
    // الفاتورة من وراء حقلٍ مُقفَل.
    if (_isEdit) return;
    final currencies = ref.read(currenciesProvider).value ?? const <Currency>[];
    final from = currencies
        .where((c) => c.id == _effectiveCurrencyId(base))
        .firstOrNull;
    final to = currencies.where((c) => c.id == newCurrencyId).firstOrNull;

    setState(() {
      _currencyId = newCurrencyId;

      if (from == null || to == null || from.id == to.id) return;

      for (final line in _lines) {
        // حسمُ السطر مبلغٌ بعملة الفاتورة فيُحوَّل معها — قبل فرعَي السعر
        // لأن فرع الكلفة المقترَحة يقطع الحلقة بـ continue فكان الحسم
        // يبقى برقمه: حسمُ ألفَي ليرةٍ يصير ألفَي دولارٍ يقلب السطر سالباً
        // ويُفسد توزيعَ الحسم على كلفة الدفعات.
        // سعرُ العموم مبلغٌ بعملة الفاتورة فيُحوَّل معها — وإلا صار سعرُ
        // بيعٍ بالليرة معروضاً كأنّه بالدولار عند التبديل.
        final typedSale = double.tryParse(line.salePrice.text.trim());
        if (typedSale != null && typedSale != 0) {
          line.salePrice.text = _plainNum(
              convertFromBase(convertToBase(typedSale, base, from), base, to));
        }

        final typedDisc = double.tryParse(line.discount.text.trim());
        if (typedDisc != null && typedDisc != 0) {
          final convertedDisc =
              convertFromBase(convertToBase(typedDisc, base, from), base, to);
          line.discount.text = _plainNum(convertedDisc);
        }

        final unit =
            line.medicine.units.where((u) => u.unitId == line.unitId).firstOrNull;

        if (line.holdsSuggestion && unit != null) {
          line.suggest(_suggestedCost(unit, line.netHint, base, to));
          continue;
        }

        final typed = double.tryParse(line.price.text.trim());
        if (typed == null || typed == 0) continue;

        // من عملة إلى أخرى عبر الأساسية — نفس مسار بقية التحويلات.
        final converted =
            convertFromBase(convertToBase(typed, base, from), base, to);
        line.price.text = _plainNum(converted);
      }

      // حسمُ الفاتورة كذلك بعملتها.
      if (_discountAmount != 0) {
        _discountAmount = convertFromBase(
            convertToBase(_discountAmount, base, from), base, to);
        _discountAmountCtrl.text =
            _discountAmount > 0 ? _plainNum(_discountAmount) : '';
      }
    });
  }

  /// تغيير النسبة يعيد تسعير الأسطر التي ما زالت تحمل القيمة المقترَحة فقط —
  /// أي سطر عدّله المستخدم يدوياً يبقى كما تركه.
  void _applyPercent(double percent) {
    final base = ref.read(baseCurrencyProvider);
    final currencies = ref.read(currenciesProvider).value ?? const <Currency>[];
    final selected =
        currencies.where((c) => c.id == _effectiveCurrencyId(base)).firstOrNull;

    setState(() {
      _costPercent = percent;
      for (final line in _lines) {
        if (!line.holdsSuggestion) continue;
        final unit = line.medicine.units
            .where((u) => u.unitId == line.unitId)
            .firstOrNull;
        if (unit == null) continue;
        line.suggest(_suggestedCost(unit, line.netHint, base, selected));
      }
    });
  }

  /// يفتح نافذة تغيير النسبة.
  Future<void> _editPercent() async {
    final value = await showDialog<double>(
      context: context,
      builder: (_) => _CostPercentDialog(initial: _costPercent),
    );
    if (value == null || !mounted) return;
    _applyPercent(value);
  }
  String? _currencyId;
  /// تتبُّع السطر النشِط لاختصارات السطر — آخر سطر هو النشِط حين لا تحديد.
  late final GridLineFocus _focus = GridLineFocus(
    idField: _fId,
    qtyField: _fQty,
    skipRowId: _newRowId,
    rowIds: () => [for (final l in _lines) _lineId(l)],
    isMounted: () => mounted,
  );

  late final ShortcutRegistration _shortcuts = ShortcutRegistration(ref, this);

  String? _supplierId; // المورّد (اختياري)

  /// تاريخ الفاتورة ووقتها.
  ///
  /// كان `DateTime.now()` يُحقَن لحظةَ الحفظ بلا حقلٍ ولا عرض: فاتورةُ أمسِ
  /// تُدخَل اليوم فتُقيَّد باليوم، ويختلّ ترتيب الكشف والرصيد المتراكم ولا
  /// سبيل إلى تصحيحها. الافتراضي الآن لحظةُ الفتح — وهو الغالب — ويبقى
  /// قابلاً للتغيير.
  DateTime _purchaseDate = DateTime.now();
  PaymentMethod _payMethod = PaymentMethod.cash;
  String? _paymentAccountId;
  String? _lastSuggestedPaymentAccountId;
  bool _saving = false;
  bool _prefilled = false;

  /// أقلامٌ في الفاتورة المفتوحة للتعديل لم يُعثَر على أدويتها في الكاتلوغ،
  /// فلم تُعرَض. كانت تُتخطّى بـ`continue` صامت ثمّ يُسقطها الحفظُ من الفاتورة
  /// نهائياً. تُسمّى الآن في شريطٍ فوق الفاتورة، ويُستأذَن عليها قبل الحفظ.
  final List<String> _droppedLines = [];
  bool _prefillStarted = false;
  double _discountAmount = 0;
  late final _discountAmountCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // اختصارات السطر — كانت تعمل في المبيعات وحدها.
    //
    // «إضافة مادة» (Ctrl+Z) كان غائباً هنا: الاختصار موجود بالكاتلوغ ويعمل
    // بفاتورة المبيعات، لكن فاتورة المشتريات لم تربط له معالجاً فكان
    // الضغط عليه لا يفعل شيئاً — فتح المنتقي واختيار مادة لم يكن يحدث أصلاً.
    _shortcuts.bind({
      ShortcutAction.invoiceAddItem: () =>
          _pickMedicineForLine(_lastCatalog, null),
      ShortcutAction.invoiceEditQty: _editCurrentQuantity,
      ShortcutAction.invoiceEditPrice: _editCurrentPrice,
      ShortcutAction.invoiceDeleteLine: _deleteCurrentLine,
    });
    // الفاتورة تُسعَّر بسعر الصرف — نُحدِّثه إن قَدُم قبل أن يبدأ الإدخال.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) CurrencyFreshness.refreshIfStale(ref);
    });
  }

  bool get _isEdit => widget.purchaseToEdit != null;

  /// يلفّ [child] بتلميحٍ إن كان له سبب. تلميحٌ بنصٍّ فارغ يبقى حيّاً فيومض
  /// صندوقاً خالياً عند الضغط المطوّل — فلا يُركَّب أصلاً إلا عند الحاجة.
  static Widget _maybeTooltip(String? message, Widget child) =>
      message == null ? child : Tooltip(message: message, child: child);

  /// Ensures the edited invoice's lines are loaded: the list row carries no line
  /// items, so when they're missing we fetch the FULL invoice by id first, then
  /// prefill. Guarded so it runs once.
  Future<void> _ensurePrefill(List<Medicine> catalog) async {
    if (_prefillStarted || !mounted) return;
    _prefillStarted = true;
    var purchase = widget.purchaseToEdit!;
    if (purchase.items.isEmpty) {
      final r =
          await ref.read(purchaseRepositoryProvider).getPurchase(purchase.id);
      if (!mounted) return;
      purchase = r.fold((full) => full, (_) => purchase);
    }
    if (!mounted) return;
    setState(() => _prefillFromPurchase(purchase, catalog));
  }

  /// Prefills the lines from an existing purchase (amounts are stored in the
  /// base currency, so the editor stays in base and shows them as-is).
  void _prefillFromPurchase(Purchase p, List<Medicine> catalog) {
    _prefilled = true;
    // تاريخ الفاتورة الأصليّ لا تاريخ اليوم: تعديلُ فاتورةٍ لا يُغيّر يومها.
    _purchaseDate = p.purchaseDate.toLocal();
    _currencyId = null; // base
    // المورّد وطريقة الدفع الأصليّان — بدونهما تُفتح فاتورة آجلة «نقدية»
    // بلا مورّد، فيطلب الحفظ حساب دفعٍ يتجاهله الخادم (الطريقة لا تتغيّر
    // بالتعديل).
    _supplierId = p.supplierId.isNotEmpty ? p.supplierId : null;
    _payMethod = PaymentMethod.fromWire(p.paymentMethod);
    _paymentAccountId =
        p.paymentAccountId.isNotEmpty ? p.paymentAccountId : null;
    _lastSuggestedPaymentAccountId = null;
    _discountAmount = p.discountAmount;
    _discountAmountCtrl.text =
        p.discountAmount > 0 ? p.discountAmount.toString() : '';
    _droppedLines.clear();
    for (final it in p.items) {
      final med = catalog.where((m) => m.id == it.medicineId).firstOrNull;
      if (med == null || med.units.isEmpty) {
        // لا `continue` صامت: القلم يُسمّى ليُقال للمستخدم ما الذي لم يُحمَّل.
        _droppedLines.add(
            it.medicineName.isNotEmpty ? it.medicineName : it.medicineId);
        continue;
      }
      final unitId = med.units.any((u) => u.unitId == it.unitId)
          ? it.unitId
          : med.units.first.unitId;
      final line = _PurLine(medicine: med, unitId: unitId);
      line.price.text = _plainNum(it.unitPrice);
      line.qty.text = _plainNum(it.quantity);
      if (it.bonusQuantity > 0) line.bonus.text = _plainNum(it.bonusQuantity);
      if (it.discount > 0) line.discount.text = _plainNum(it.discount);
      line.expiry = it.expiryDate;
      // سعرُ العموم من الدواء نفسه لا من الفاتورة: الفاتورة تسجّل الكلفة،
      // والسعر صفةٌ حاليّةٌ للدواء يراها المستخدم ليقرّر تعديلها.
      // والمحرّر يعمل بالأساسية (العملة مُقفَلة في التعديل).
      final u = med.units.where((x) => x.unitId == unitId).firstOrNull;
      if (u != null) line.salePrice.text = _plainNum(u.salePrice);
      _lines.add(line);
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _shortcuts.dispose();
    _discountAmountCtrl.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  String _effectiveCurrencyId(Currency? base) => _currencyId ?? base?.id ?? '';

  /// إجمالي أسطر الفاتورة قبل خصم الفاتورة.
  double get _subTotal => _lines.fold(0, (s, l) => s + l.lineTotal);

  /// الإجمالي الصافي بعد خصم الفاتورة.
  double get _total => _subTotal - _discountAmount;


  /// يقترح صندوق العملة المختارة (الحساب المرتبط بها)، أو صندوق العملة
  /// الأساسية إن لم يوجد صندوق مخصَّص لها. لا يلمس اختياراً صريحاً للمستخدم.
  void _suggestPaymentAccountForCurrency(
      String? currencyId, List<Account> accounts, String? baseCurrencyId) {
    if (accounts.isEmpty) return;
    final untouched = _paymentAccountId == null ||
        _paymentAccountId == _lastSuggestedPaymentAccountId;
    if (!untouched) return;

    final matching = accounts.where((a) => a.currencyId == currencyId).firstOrNull;
    final fallbackCash = accounts.where((a) => a.currencyId == baseCurrencyId).firstOrNull;
    final suggested = matching ?? fallbackCash;
    if (suggested == null) return;

    _lastSuggestedPaymentAccountId = suggested.id;
    _paymentAccountId = suggested.id;
  }

  /// [fromScanner] = قراءة بالماسح لا اختيار يدويّ.
  ///
  /// الماسح **يزيد الكمية** على سطرٍ قائم للمادة نفسها بدل إنشاء سطر: مسحُ
  /// عشر علب يعني كمية ١٠ لا عشرة سطور. والاختيار اليدوي بالعكس يُنشئ سطراً
  /// مستقلاً دائماً — فمَن يفتح المنتقي ويختار المادة ثانيةً قصد سطراً
  /// ثانياً بسعره ودفعته.
  ///
  /// والدمج **مشروط بتطابق الوحدة**: الباركود للمادة لا للوحدة، فزيادةُ
  /// سطرٍ بالعلبة من مسحٍ يقصد حبّة تُفسد الكمية والكلفة. فإن لم يوجد سطر
  /// بالوحدة الافتراضية أُنشئ سطر جديد.
  Future<void> _add(Medicine m, {bool fromScanner = false}) async {
    // ── كل سطر مادةٌ لحالها ──────────────────────────────────────────
    // لا دمج بحال: نفس المادة تُضاف سطراً ثانياً مستقلاً.
    //
    // كان ثمّة دمجان: «نفس آخر سطر» و«أي سطر بنفس المادة والوحدة» — والثاني
    // كان يجعل إضافة المادة مرّةً ثانية **ترفع كمية سطرٍ قديم** حتى لو كان
    // أعلى الفاتورة. والسطران قد يختلفان في السعر أو الحسم أو الدفعة
    // المختارة، فدمجُهما يُفقد ذلك بلا رجعة ويُخفي قصد المستخدم.
    if (m.units.isEmpty) {
      AppSnackbar.error(context, AppStrings.noPricedUnitForProduct);
      return;
    }
    // قبل السطر لا بعده: تغيّرُ السعر يعيد بناء الشبكة، فيقطع الكتابةَ في
    // خليّة الكمية التي تُفتَح للتوّ.
    final hint = await netPriceHintOfMedicine(ref, m);
    if (!mounted) return;
    // اختيار الوحدة الافتراضية تلقائياً (وإلا الأولى) — ويمكن تغييرها من القائمة.
    final unit =
        m.units.firstWhere((u) => u.isDefault, orElse: () => m.units.first);
    final base = ref.read(baseCurrencyProvider);
    final currencies = ref.read(currenciesProvider).value ?? const <Currency>[];
    final selected =
        currencies.where((c) => c.id == _effectiveCurrencyId(base)).firstOrNull;
    // مجرّد اقتراح: المستخدم يغيّر النسبة أو يكتب القيمة في خلية السعر.
    final cost = _suggestedCost(unit, hint, base, selected);
    if (fromScanner) {
      _PurLine? match;
      for (var i = _lines.length - 1; i >= 0; i--) {
        final l = _lines[i];
        if (l.medicine.id == m.id && l.unitId == unit.unitId) {
          match = l;
          break;
        }
      }
      if (match != null) {
        final found = match;
        final q = double.tryParse(found.qty.text.trim()) ?? 0;
        setState(() => found.qty.text = _plainNum(q + 1));
        _focus.select(_lineId(found));
        return;
      }
    }

    final line = _PurLine(medicine: m, unitId: unit.unitId, unitPrice: cost)
      ..netHint = hint;
    // سعرُ العموم الحالي للوحدة، بعملة الفاتورة كالكلفة تماماً — فالعمودان
    // متجاوران ولا يصحّ أن يُقرأ أحدهما بالدولار والآخر بالليرة.
    line.salePrice.text = _salePriceText(unit, base, selected);
    setState(() => _lines.add(line));
    // السطر الجديد يصبح النشِط فوراً، وخليّةُ الكمية تُفتَح للكتابة: مَن اختار
    // مادةً قصد أن يكتب كميتَها، فلا نقرةَ بينهما.
    //
    // إلا في المسح: خدمةُ الماسح لا تبتلع ضغطاتِ المفاتيح (راجع
    // `BarcodeScannerService._onKey`)، فخليّةٌ مفتوحةٌ للكتابة تلتقط أرقامَ
    // الباركود التالي كمّيةً — فيُكتفى بتحديد السطر.
    _focus.select(_lineId(line), editField: fromScanner ? null : _fQty);
  }

  Future<void> _save(String? warehouseId, Currency? base) async {
    if (_saving) return;
    final currencyId = _effectiveCurrencyId(base);
    if (warehouseId == null || warehouseId.isEmpty) {
      AppSnackbar.error(context, AppStrings.warehouseNotSet);
      return;
    }
    if (currencyId.isEmpty) {
      AppSnackbar.error(context, AppStrings.selectCurrency);
      return;
    }
    // فاتورة أول المدة: بلا حساب دفع ولا مورّد — القيمة مقابل رأس المال.
    if (!widget.isOpeningBalance) {
      if (_payMethod != PaymentMethod.credit &&
          (_paymentAccountId == null || _paymentAccountId!.isEmpty)) {
        AppSnackbar.error(context, AppStrings.selectAccount);
        return;
      }
    }
    if (_lines.isEmpty) {
      AppSnackbar.error(context, AppStrings.purchaseEmptyHint);
      return;
    }
    // سطرٌ بكمية صفر صالح إن حمل بونصاً (قلم بونص)، لكن بلا الاثنين معاً
    // لا معنى له — نفس حارس الخادم، مُستبَق هنا لتوفير جولة شبكة.
    if (_lines.any((l) =>
        (double.tryParse(l.qty.text.trim()) ?? 0) <= 0 && l.bonusQty <= 0)) {
      AppSnackbar.error(context, AppStrings.purchaseLineNeedsQtyOrBonus);
      return;
    }
    // الشراء الآجل يتطلب مورّداً إجبارياً (يُنشئ حركة ذمّة بدل دفع فوري بالخادم).
    if (!widget.isOpeningBalance &&
        _payMethod.requiresParty &&
        (_supplierId == null || _supplierId!.isEmpty)) {
      AppSnackbar.error(context, AppStrings.creditPurchaseNeedsSupplier);
      return;
    }
    // نسيانُ الخانة الفارغة يُسجّل البضاعةَ بكلفة صفر فيصير كلُّ بيعٍ منها
    // ربحاً كاملاً. والصفرُ المكتوب مقبول.
    if (_netDenied) {
      final blank = _lines
          .where((l) => !l.isBonusOnly && l.price.text.trim().isEmpty)
          .firstOrNull;
      if (blank != null) {
        AppSnackbar.error(context,
            AppStrings.purchasePriceMissing(blank.medicine.displayName));
        return;
      }
    }
    // أقلامٌ لم تُحمَّل: يُستأذَن عليها بالاسم قبل أن يمحوها الحفظ. ولا يُمنَع
    // الحفظُ منعاً باتّاً — دواءٌ حُذف من الكاتلوغ فعلاً كان سيُجمّد فاتورتَه
    // إلى الأبد.
    if (_droppedLines.isNotEmpty) {
      final ok = await showConfirmationDialog(
        context,
        title: AppStrings.missingLinesTitle,
        message: '${AppStrings.missingLinesBody}\n'
            '${_droppedLines.map((n) => '• $n').join('\n')}',
        confirmLabel: AppStrings.saveAnyway,
        icon: Icons.report_problem_outlined,
        destructive: true,
      );
      if (!ok || !mounted) return;
    }

    setState(() => _saving = true);
    // Store costs in the BASE currency: convert the prices entered in the
    // selected currency back to base, and record the base currency id.
    final currencies = ref.read(currenciesProvider).value ?? const <Currency>[];
    final selected =
        currencies.where((c) => c.id == currencyId).firstOrNull;
    double toBase(double v) => convertToBase(v, base, selected);
    // عملة الفاتورة تُحفظ الآن بدل أن تُرمى، والمبالغ تُرسَل بها إن كان
    // الخادم يحوّلها بنفسه (خادم أقدم يتجاهل العلم فنحوّل نحن كما كان).
    final isForeign = selected != null && base != null && selected.id != base.id;
    final serverConverts = isForeign &&
        ref.read(serverCapabilitiesProvider).value?.amountsInOriginalCurrency ==
            true;

    final input = CreatePurchaseInput(
      clientRequestId: _clientRequestId,
      currencyId: base?.id ?? currencyId,
      originalCurrencyId: isForeign ? selected.id : null,
      amountsInOriginalCurrency: serverConverts,
      // مستودعُ الفاتورة نفسِها عند التعديل — انظر نظيرَه في `SalesPage._submit`.
      warehouseId: (_isEdit && widget.purchaseToEdit!.warehouseId.isNotEmpty)
          ? widget.purchaseToEdit!.warehouseId
          : warehouseId,
      supplierId: widget.isOpeningBalance ? null : _supplierId,
      purchaseDate: _purchaseDate,
      totalAmount: serverConverts ? _total : toBase(_total),
      discountAmount: serverConverts ? _discountAmount : toBase(_discountAmount),
      paymentMethod: _payMethod,
      paymentAccountId: widget.isOpeningBalance || _payMethod == PaymentMethod.credit
          ? null
          : _paymentAccountId,
      isOpeningBalance: widget.isOpeningBalance,
      lines: [
        for (final l in _lines)
          CreatePurchaseLineInput(
            medicineId: l.medicine.id,
            unitId: l.unitId,
            unitPrice: serverConverts
                ? (double.tryParse(l.price.text.trim()) ?? 0)
                : toBase(double.tryParse(l.price.text.trim()) ?? 0),
            quantity: double.tryParse(l.qty.text.trim()) ?? 0,
            // البونص بلا سعر — لا يُحوَّل ولا يدخل الإجمالي.
            bonusQuantity: l.bonusQty,
            discount: serverConverts ? l.discountAmt : toBase(l.discountAmt),
            expiryDate: l.expiry,
            scannedBarcode: l.scannedBarcode,
            // ترتيبُ السطر كما يراه المستخدم — يُحفَظ على الخادم فتعود
            // الأسطر بالترتيب نفسه في كل فتحة (PurchaseItem.SortOrder).
            sortOrder: _lines.indexOf(l),
            // سعرُ العموم بالأساسية دائماً: سعرُ الدواء صفةٌ في دفتر
            // الصيدلية لا رقمٌ في هذه الفاتورة، فلا يتبع علمَ
            // amountsInOriginalCurrency. فارغٌ ⇒ null ⇒ لا مساس بالتسعير.
            salePrice: l.salePriceAmt > 0 ? toBase(l.salePriceAmt) : null,
          ),
      ],
    );
    final repo = ref.read(purchaseRepositoryProvider);
    final result = _isEdit
        ? await repo.update(widget.purchaseToEdit!.id, input)
        : await repo.create(input);
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (_) {
        ref.invalidate(purchasesListProvider);
        ref.invalidate(openingBalancesListProvider);
        ref.invalidate(dashboardProvider);
        ref.invalidate(stockListProvider);
        refreshLedgerViews(ref);
        // Mirror any scanned barcodes into the offline cache (safety net for the
        // offline-fallback case); the catalog invalidate below re-pulls the
        // authoritative server copy which already carries them.
        final medRepo = ref.read(medicineRepositoryProvider);
        for (final l in _lines) {
          final bc = l.scannedBarcode?.trim() ?? '';
          if (bc.isNotEmpty && l.medicine.barcode.isEmpty) {
            medRepo.cacheBarcodeLocally(l.medicine.id, bc);
          }
        }
        // Editing changes stock + the medicine's weighted-average cost.
        ref.invalidate(medicineCatalogProvider);
        AppSnackbar.success(context, AppStrings.purchaseSavedSuccess);

        // تُغلَق الشاشة **إن كانت مدفوعة فوق غيرها** فقط (تعديل فاتورة من
        // قائمة الفواتير أو تفاصيلها). وهي في تبويب المشتريات جذرُ الفرع
        // نفسه، فإغلاقها يسحب آخر صفحة من مكدّس `go_router` فتنكسر مسلّمة
        // `currentConfiguration.isNotEmpty`، ويفشل بناء الشجرة بعدها
        // (`!_debugLocked`) — فتُسوَّد الشاشة ويُقفل التطبيق بعد كل حفظ.
        //
        // وهذا ما تفعله شاشة المبيعات أصلاً: تُغلِق في التعديل وتُصفّر في
        // الإنشاء. والتصفير هو الصواب سلوكياً أيضاً: مَن يُدخل فواتير
        // متتابعة يحتاج فاتورةً جديدة جاهزة لا شاشةً تُغلَق.
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
          return;
        }
        _resetForNextInvoice();
      },
      (failure) => showFailureSnackbar(context, failure),
    );
  }

  /// يختار تاريخ الفاتورة ووقتها — اليومُ والساعة افتراضاً.
  Future<void> _pickPurchaseDate() async {
    final day = await showAppDatePicker(
      context,
      initial: _purchaseDate,
      helpText: 'تاريخ الفاتورة',
      firstDate: DateTime(2020),
      // لا فاتورة بتاريخ مستقبليّ: تُفسد الترتيب ويرفضها الخادم.
      lastDate: DateTime.now(),
    );
    if (day == null || !mounted) return;

    // منتقي اليوم وحده كفاتورة المبيع — لا مِزولة ساعةٍ بعده: يُحتفَظ
    // بساعة الفاتورة الحالية على اليوم الجديد.
    var picked = DateTime(day.year, day.month, day.day,
        _purchaseDate.hour, _purchaseDate.minute);
    final now = DateTime.now();
    if (picked.isAfter(now)) picked = now;
    setState(() => _purchaseDate = picked);
  }

  /// يُفرِغ الفاتورة لإدخال التالية — بعد حفظٍ ناجح في تبويب المشتريات.
  ///
  /// يُحتفَظ بالمورّد والعملة وطريقة الدفع وحساب الصندوق: مَن يُدخل دفعة
  /// فواتير من مورّدٍ واحد لا يريد إعادة اختيارها في كل مرّة. وتُتلَف
  /// متحكّمات الأسطر صراحةً وإلّا بقيت مفتوحةً بلا مالك.
  void _resetForNextInvoice() {
    final old = List<_PurLine>.of(_lines);
    // فاتورةٌ جديدة = مفتاحُ تكرارٍ جديد (انظر تعليق الحقل).
    _clientRequestId = const Uuid().v4();
    setState(() {
      _lines.clear();
      // الفاتورة التالية بتاريخ اللحظة لا بتاريخ سابقتها.
      _purchaseDate = DateTime.now();
      // عمود البونص والإجمالي يختفيان مع فراغ الفاتورة، وتبديل الحقبة
      // يُجبر الشبكة على إعادة بناء أعمدتها.
      _gridEpoch++;
    });
    for (final l in old) {
      l.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(medicineCatalogProvider).value ?? const [];
    final currencies = ref.watch(currenciesProvider).value ?? const <Currency>[];
    final base = ref.watch(baseCurrencyProvider);
    final netDenied = ref.watch(planAccessProvider).denies(PlanKeys.netPrices);
    final warehouseAsync = ref.watch(defaultWarehouseIdProvider);
    final warehouseId = warehouseAsync.value;
    final selectedCurrency = currencies
        .where((c) => c.id == _effectiveCurrencyId(base))
        .firstOrNull;
    final accounts = ref.watch(accountsListProvider).value ?? const <Account>[];
    _suggestPaymentAccountForCurrency(_effectiveCurrencyId(base), accounts, base?.id);
    _lastCatalog = catalog;

    if (_isEdit && !_prefilled && catalog.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ensurePrefill(catalog));
    }

    return BarcodeScannerListener(
      onScan: (code) => handleScannedBarcode(
        context: context,
        ref: ref,
        catalog: catalog,
        code: code,
        onFound: (m) => unawaited(_add(m, fromScanner: true)),
        // علبةٌ ليست في «أدويتي»: تُبحث في الكاتلوغ وتصير سطراً هنا مباشرةً.
        onCatalogItem: (item, scanned) async {
          await _addFromCatalog(item, scannedCode: scanned, fromScanner: true);
        },
      ),
      child: SaveShortcut(
      onSave: () => _save(warehouseId, base),
      enabled: !_saving,
      child: Scaffold(
      appBar: AppBar(
          title: Text(widget.isOpeningBalance
              ? (_isEdit ? 'تعديل فاتورة أول المدة' : 'فاتورة أول المدة')
              : (_isEdit ? AppStrings.editPurchase : AppStrings.newPurchase)),
          actions: [
            if (!_isEdit)
              IconButton(
                tooltip: 'سجلّ المشتريات',
                icon: const Icon(Icons.history),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const PurchasesPage())),
              ),
            IconButton(
              tooltip: 'إعادة محاذاة الأعمدة',
              icon: const Icon(Icons.view_column_outlined),
              onPressed: () => setState(() => _gridEpoch++),
            ),
            const TutorialHelpButton(TutorialTopic.firstPurchase),
          ]),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
            child: Column(
              children: [
                // لا يظهر أثناء التحميل: المزوّد يبدأ بلا قيمة، فكان
                // التنويه يومض عند كل فتح للشاشة وكأن المستودع مفقود ثم
                // يختفي — إنذارٌ كاذب يُفقد التنويهَ مصداقيته حين يصحّ.
                if (!warehouseAsync.isLoading &&
                    (warehouseId == null || warehouseId.isEmpty)) ...[
                  InfoCard(
                    icon: Icons.warehouse_outlined,
                    color: Theme.of(context).colorScheme.error,
                    message: AppStrings.warehouseNotSet,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                // أقلامٌ لم يُعثَر على أدويتها في الكاتلوغ فلم تُعرَض. تُسمّى هنا
                // لا تُبتلع صامتةً: الحفظ يحذفها، ويُستأذَن عليها بالاسم مرّةً
                // أخرى عند الضغط على «حفظ».
                if (_droppedLines.isNotEmpty) ...[
                  InfoCard(
                    icon: Icons.report_problem_outlined,
                    color: Theme.of(context).colorScheme.error,
                    message: '${AppStrings.missingLinesBanner}: '
                        '${_droppedLines.join('، ')}',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (widget.isOpeningBalance) ...[
                  AppToolbarField(
                    label: 'تاريخ أول المدة',
                    icon: Icons.event_outlined,
                    value: AppDate.ymdHm(_purchaseDate),
                    onTap: _pickPurchaseDate,
                  ),
                ] else ...[
                  // **حقولُ الترويسة صفٌّ واحد يتكسّر عند الحاجة.** كانت
                  // أربعةً تتقاسم عرضَ الشاشة بالتساوي ثمّ «المورّد» وحدَه في
                  // سطرٍ بعرضها كلِّه: حقلُ تاريخٍ يأخذ أربعَمئة بكسلٍ لكلمتين،
                  // وأوّلُ ما يُسأل عن فاتورة شراء (مِمَّن؟) أبعدُ حقولها عن
                  // العين وأضعفُها.
                  //
                  // فصار الترتيبُ ترتيبَ السؤال — المورّد ثمّ العملة والتاريخ
                  // وطريقةُ الدفع وحسابُه — والعرضُ بالوزن لا بالتساوي،
                  // والتكسّرُ بعرض النافذة لا برقمٍ ثابت.
                  HeaderFields(
                    fields: [
                      (flex: 3, child: _supplierField()),
                      (
                        flex: 2,
                        child: CurrencyPickerField(
                          label: AppStrings.selectCurrency,
                          // عملات قابلة للاختيار فقط: الأساسية + أي عملة سعر
                          // صرفها موجب (عملة بلا سعر صرف تُخفى لأن التحويل
                          // يُرجِع المبلغ دون تحويل).
                          currencies: currencies
                              .where(
                                (c) => c.isBaseCurrency || c.exchangeRate > 0,
                              )
                              .toList(),
                          selectedId: _effectiveCurrencyId(base).isEmpty
                              ? null
                              : _effectiveCurrencyId(base),
                          // تعديلُ فاتورةٍ محفوظة يجري بالأساسية دائماً —
                          // و`toUpdateJson` لا يحمل `currencyId` ولا
                          // `originalCurrencyId` ولا علمَ
                          // `amountsInOriginalCurrency` إطلاقاً. فكان تبديلُ
                          // العملة هنا يُحوّل الأسعار المكتوبة إلى الدولار ثمّ
                          // يُرسلها خاماً، فتُقيَّد فاتورةُ المئة دولار مئةَ
                          // ليرة وتنحرف معها كلفةُ المخزون وذمّةُ المورّد.
                          enabled: !_isEdit,
                          disabledReason: AppStrings.currencyLockedOnEdit,
                          onSelected: (c) => _changeCurrency(c.id, base),
                        ),
                      ),
                      (
                        flex: 2,
                        child: AppToolbarField(
                          label: 'تاريخ الفاتورة',
                          icon: Icons.event_outlined,
                          value: AppDate.ymdHm(_purchaseDate),
                          onTap: _pickPurchaseDate,
                        ),
                      ),
                      (
                        flex: 2,
                        // `toUpdateJson` لا تحمل `paymentMethod` والخادمُ يُبقي
                        // الأصلية — فحقلٌ يقبل التبديل هنا كان يَعِد بما لا
                        // يحدث: يُبدّله المستخدم ويقرأ «تمّ الحفظ بنجاح» ولا
                        // يتغيّر شيء. فليُقفَل ويُقَل السبب في تلميحه.
                        child: _maybeTooltip(
                          _isEdit ? AppStrings.paymentMethodLockedOnEdit : null,
                          AppDropdown<PaymentMethod>(
                            label: AppStrings.paymentMethod,
                            value: _payMethod,
                            enabled: !_isEdit,
                            items: [
                              for (final m in PaymentMethod.values)
                                AppDropdownItem(value: m, label: m.label),
                            ],
                            onChanged: (v) => setState(
                              () => _payMethod = v ?? PaymentMethod.cash,
                            ),
                          ),
                        ),
                      ),
                      // نسبةُ الكلفة شريحةٌ في الصفّ لا شريطٌ فوقه: كانت
                      // تحجز سطراً كاملاً بعرض الشاشة لجملةٍ تُقرأ مرّةً
                      // ويُعمَل بها دائماً — ونصُّها الآن في تلميحها.
                      if (!netDenied)
                        (
                        flex: 2,
                        child: _CostPercentField(
                          percent: _costPercent,
                          isDefault: _costPercent == _defaultCostPercent,
                          onEdit: _editPercent,
                          onReset: _costPercent == _defaultCostPercent
                              ? null
                              : () => _applyPercent(_defaultCostPercent),
                        ),
                      ),
                      if (_payMethod != PaymentMethod.credit)
                        (
                          flex: 3,
                          child: AccountPickerField(
                            // «حساب الدفع» لا «الحساب»: هو الصندوق أو البنك
                            // الذي يخرج منه المال، ويُقيَّد دائناً في القيد.
                            label: 'حساب الدفع',
                            hint: 'الصندوق أو البنك',
                            accounts: accounts,
                            selectedId: _paymentAccountId,
                            onSelected: (a) {
                              final c = a.currencyId;
                              if (c != null && c.isNotEmpty) {
                                _changeCurrency(c, base);
                              }
                              setState(() => _paymentAccountId = a.id);
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const ShortcutHintsBar(),
          const Divider(height: 1),
          if (_lines.any((l) => l.netHint.locked && !l.isBonusOnly))
            const Padding(
              padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
              child: NetPriceUpsell(),
            ),
          // الجدول دائم الظهور: آخر صف فيه هو "صف جديد" تُختار المادة من خليته.
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: _linesGrid(catalog),
            ),
          ),
          _summaryBar(selectedCurrency, warehouseId, base),
        ],
      ),
      ),
    ),
    );
  }

  /// اختيار المادة من خليّة الجدول.
  ///
  /// كل اختيار يُنتج **سطراً مستقلاً** — فقد تختلف كلفة السطر الثاني أو
  /// دفعته أو صلاحيته. و[line] غير null يعني استبدال مادة صفٍّ قائم.
  Future<void> _pickMedicineForLine(
      List<Medicine> catalog, _PurLine? line) async {
    final Medicine? picked;
    if (widget.isOpeningBalance) {
      // أول المدة: «اختر المادة» بقسمين — أدويتي والكاتلوغ (كما في الموبايل).
      final choice = await showMedicineSourcePicker(context, catalog);
      if (!mounted) return;
      picked = switch (choice) {
        final Medicine m => m,
        final CatalogItem item => await _medicineFromCatalog(item),
        _ => null,
      };
    } else {
      picked = await showMedicinePicker(context, catalog);
    }
    if (picked == null || !mounted) return;
    if (line == null) {
      await _add(picked);
      return;
    }
    // استبدال مادة صف موجود: دائماً سطر جديد في نفس الموضع، بلا دمج.
    if (!_lines.contains(line)) return;
    final before = _lines.length;
    await _add(picked);
    final index = _lines.indexOf(line);
    if (mounted && index >= 0 && _lines.length > before) {
      setState(() {
        final fresh = _lines.removeLast();
        _lines[index] = fresh;
        line.dispose();
      });
    }
  }

  /// يُنشَأ دواءٌ من الكاتلوغ الآن — يمنع ضغطاً مزدوجاً ويُظهر مؤشّراً.
  bool _catalogBusy = false;

  /// قائمة الكاتلوغ العام، وتبقى مفتوحةً لإضافة عدّة أصناف متتالية.
  Future<void> _openCatalogPicker() => showPosCatalogImportDialog(
        context,
        onPick: (item) => _addFromCatalog(item),
      );

  /// صنفٌ من الكاتلوغ العام → دواءٌ في «أدويتي» (بلا مخزون) → سطرٌ هنا.
  ///
  /// الكمية لا تُسجَّل عند الإنشاء بل على سطر هذه الفاتورة، فتُقيَّد مرّةً
  /// واحدة (مقابل رأس المال في أول المدة، أو المورّد في الشراء). صنفٌ
  /// مُضاف سلفاً لا يتكرّر: الخادم يعيد الدواء نفسه.
  ///
  /// [scannedCode] باركودٌ ممسوح يُلحَق بالدواء إن لم يحمل الكاتلوغ باركوداً،
  /// و[fromScanner] يُبقي سلوك المسح: مسحٌ ثانٍ يزيد الكمية لا سطراً جديداً.
  Future<bool> _addFromCatalog(
    CatalogItem item, {
    String? scannedCode,
    bool fromScanner = false,
  }) async {
    final created = await _medicineFromCatalog(item, scannedCode: scannedCode);
    if (created == null || !mounted) return false;
    await _add(created, fromScanner: fromScanner);
    return true;
  }

  /// صنف الكاتلوغ ← دواؤه في «أدويتي» (يُنشأ بلا مخزون، أو يُعاد القائم).
  /// `null` إن تعذّر — والرسالة معروضة سلفاً.
  Future<Medicine?> _medicineFromCatalog(
    CatalogItem item, {
    String? scannedCode,
  }) async {
    if (_catalogBusy) return null;
    setState(() => _catalogBusy = true);
    try {
      await ensureCatalogRate(context, ref, [item]);
      if (!mounted) return null;
      final created = await createMedicineFromCatalog(
        ref: ref,
        item: item,
        scannedBarcode: scannedCode,
      );
      if (!mounted) return null;
      if (created == null) {
        AppSnackbar.error(
            context, 'تعذّر إضافة «${item.displayName}» من الكاتلوغ');
      }
      return created;
    } catch (e) {
      if (mounted) showFailureSnackbar(context, e);
      return null;
    } finally {
      if (mounted) setState(() => _catalogBusy = false);
    }
  }

  /// يفتح منتقي الدواء لإضافة «قلم بونص» — سطر بلا كمية مدفوعة، كلّه
  /// كمية مجّانية. يُستعمَل حين يمنح المورّد مادة كاملة مجّاناً على مستوى
  /// الفاتورة (لا على سبيل بونص لسطرٍ مشترى)، ويمكن تكرار الإضافة لعدّة
  /// مواد.
  ///
  /// الخادم يقبل سطراً بكمية صفر إن حمل بونصاً (راجع `CreatePurchaseHandler`)
  /// فلا تغيير على الواجهة الخلفية — العائق كان الواجهة وحدها: خليّة الكمية
  /// كانت ترفض الصفر، ولا طريقة لإضافة سطرٍ أساسه بونص لا كمية.
  Future<void> _pickBonusMedicine(List<Medicine> catalog) async {
    final picked = await showMedicinePicker(context, catalog);
    if (picked == null || !mounted) return;
    _addBonusLine(picked);
  }

  void _addBonusLine(Medicine m) {
    if (m.units.isEmpty) {
      AppSnackbar.error(context, AppStrings.noPricedUnitForProduct);
      return;
    }
    final unit =
        m.units.firstWhere((u) => u.isDefault, orElse: () => m.units.first);
    // بلا سعر مقترَح وبلا كمية مدفوعة — السطر كلّه بونص (isBonusOnly محسوبة
    // من الكمية فتصحّ فوراً).
    final line = _PurLine(medicine: m, unitId: unit.unitId);
    line.qty.text = '0';
    setState(() => _lines.add(line));
    // قلمُ بونصٍ خالص: كميتُه صفرٌ قصداً، فالخليّةُ المقصودة «بونص» لا
    // «الكمية» — تُفتَح هي للكتابة بدل أن يُقال للمستخدم أين يذهب.
    _focus.select(_lineId(line), editField: _fBonus);
  }

  // ─── جدول الفاتورة: غريد Trina حقيقي (نفس أسلوب فاتورة المبيعات) ──────────

  static const _fId = 'id';
  static const _fNo = 'no';
  static const _fMed = 'med';
  static const _fSale = 'sale';
  static const _fUnit = 'unit';
  static const _fCost = 'cost';
  static const _fQty = 'qty';
  static const _fBonus = 'bonus';
  static const _fDiscount = 'discount';
  static const _fReceived = 'received';
  static const _fExpiry = 'expiry';
  static const _fBarcode = 'barcode';
  static const _fTotal = 'total';
  static const _fDel = 'del';
  static const _newRowId = '__new__';

  String _lineId(_PurLine l) => identityHashCode(l).toString();

  _PurLine? get _currentLine {
    final id = _focus.currentId;
    if (id == null) return null;
    return _lines.where((l) => _lineId(l) == id).firstOrNull;
  }

  /// ينقل التحرير إلى خلية **سعر** السطر النشِط.
  void _editCurrentPrice() {
    if (_lines.isEmpty) {
      AppSnackbar.error(context, 'لا توجد أسطر في الفاتورة');
      return;
    }
    _focus.focusField(_fCost, startEditing: true);
  }

  /// ينقل التحرير إلى خلية الكمية في السطر النشِط.
  void _editCurrentQuantity() {
    if (_lines.isEmpty) {
      AppSnackbar.error(context, 'لا توجد أسطر في الفاتورة');
      return;
    }
    _focus.focusQty(startEditing: true);
  }

  void _deleteCurrentLine() {
    final line = _currentLine;
    if (line == null) {
      AppSnackbar.error(context, 'لا توجد أسطر في الفاتورة');
      return;
    }
    final before = [for (final l in _lines) _lineId(l)];
    final id = _lineId(line);
    setState(() {
      _lines.remove(line);
      line.dispose();
    });
    _focus.selectNeighbourOf(id, before);
  }

  /// بصمة بنيوية للأسطر: أي تغيير يعيد بناء الشبكة بقيم محدّثة
  /// (التحرير داخل الخلية يلتزم عند الخروج منها).
  /// عدّاد يُدخَل في مفتاح الشبكة لإعادة بنائها من الصفر.
  ///
  /// تغيير عرض عمود يسكن حالةَ الشبكة الداخلية لا الأعمدة المُعلَنة، فلا
  /// سبيل لإرجاعه إلّا ببناء شبكة جديدة. وزيادة هذا العدّاد تُغيّر المفتاح
  /// فتُستبدَل الشبكة بعروضها المُعلَنة — وحالة الأسطر محفوظة في `_lines`
  /// لا في الشبكة، فلا يضيع شيء.
  int _gridEpoch = 0;

  Key _gridKey() => ValueKey(Object.hashAll([
        _gridEpoch,
        for (final l in _lines) ...[
          identityHashCode(l),
          l.unitId,
          l.price.text,
          l.qty.text,
          l.bonus.text,
          l.discount.text,
          l.expiry,
          l.scannedBarcode,
        ],
      ]));

  /// حقلُ المورّد — **ظاهرٌ دائماً، وبابُ إضافةٍ في جوفه**.
  ///
  /// كان يُستبدَل برسالةٍ («لا موردون مسجَّلون — أضف من إدارة البيانات») حين
  /// لا موردين: حقلٌ يختفي ورسالةٌ تحجز مكانه وتُحيل صاحبَ فاتورةٍ نصفَ
  /// مكتوبة إلى شاشةٍ أخرى. والآن: الحقلُ قائمٌ في الحالين، ومَن بحث عن
  /// مورّدٍ لا يجده أضافه من المنتقي نفسِه بالاسم الذي كتبه.
  Widget _supplierField() {
    final suppliers = ref.watch(suppliersProvider).value ?? const <Supplier>[];
    final isCredit = _payMethod == PaymentMethod.credit;

    return SupplierPickerField(
      // الآجل يُنشئ ذمّة على مورّد بعينه، فلا يصحّ بلا مورّد.
      label: isCredit ? 'المورّد (إلزامي للآجل)' : 'المورّد',
      hint: suppliers.isEmpty ? '— أضف مورّداً —' : '— بلا مورّد —',
      suppliers: suppliers,
      selectedId: _supplierId,
      allowClear: !isCredit,
      onCleared: () => setState(() => _supplierId = null),
      onSelected: (s) => setState(() => _supplierId = s.id),
      onCreate: _createSupplier,
    );
  }

  /// يُنشئ مورّداً بالاسم المكتوب في البحث ويُعيده مختاراً.
  Future<Supplier?> _createSupplier(String name) async {
    final values = await showEntityFormDialog(
      context,
      title: AppStrings.addSupplier,
      fields: [
        EntityField(
          key: 'name',
          label: AppStrings.name,
          initial: name,
          isRequired: true,
        ),
        const EntityField(key: 'contactPerson', label: AppStrings.contactPerson),
        const EntityField(key: 'email', label: AppStrings.email),
      ],
    );
    if (values == null || !mounted) return null;

    final result = await ref.read(supplierRepositoryProvider).create(
          name: values['name']!,
          contactPerson: values['contactPerson'] ?? '',
          email: values['email'] ?? '',
        );
    if (!mounted) return null;

    return result.fold(
      (created) {
        ref.invalidate(suppliersProvider);
        AppSnackbar.success(context, AppStrings.createdSuccess);
        return created.id.isEmpty ? null : created;
      },
      (failure) {
        showFailureSnackbar(context, failure);
        return null;
      },
    );
  }

  Widget _linesGrid(List<Medicine> catalog) {
    final theme = Theme.of(context);
    // عمود الباركود يظهر فقط إذا كان في الفاتورة دواء بلا باركود.
    final needsBarcode = _lines.any((l) => l.medicine.barcode.isEmpty);
    // عمود الإجمالي يظهر **عند وجود بونص فقط**: بلا بونص يساوي الكمية
    // حرفياً، فعمودٌ مكرَّر يُشوّش لا يُفيد.
    final hasBonus = _lines.any((l) => l.bonusQty > 0);
    final byId = {for (final l in _lines) _lineId(l): l};

    bool isNewRow(TrinaRow<dynamic> row) => row.cells[_fId]?.value == _newRowId;
    _PurLine? lineOf(TrinaRow<dynamic> row) => byId[row.cells[_fId]?.value];

    return AppGrid(
      key: _gridKey(),
      onLoaded: _focus.attach,
      showColumnFilter: false,
      columns: [
        // رقمُ السطر — أوّلُ عمود، قبل الأصناف.
        //
        // ترتيبُه محفوظٌ على الخادم (`PurchaseItem.SortOrder`) فلا يتبدّل بين
        // فتحةٍ وأخرى: كانت الأسطر تعود من قاعدة البيانات بلا ترتيبٍ مضمون،
        // فرقمُ السطر الذي يقرؤه الصيدليّ ويُحيل إليه يتغيّر تحت يده.
        //
        // وهو **موضعُ السطر لا معرّفُه**: يُحسَب عند الرسم من ترتيب العرض،
        // فحذفُ سطرٍ من الوسط يُعيد ترقيم ما بعده فوراً بلا فجوات.
        TrinaColumn(
          title: '#',
          field: _fNo,
          type: TrinaColumnType.text(),
          width: 52,
          textAlign: TrinaColumnTextAlign.center,
          enableEditingMode: false,
          enableSorting: false,
          enableColumnDrag: false,
          renderer: (ctx) {
            if (isNewRow(ctx.row)) return const SizedBox.shrink();
            final i = ctx.stateManager.refRows.indexOf(ctx.row);
            return Text(
              '${i + 1}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            );
          },
        ),
        TrinaColumn(
          title: AppStrings.medicineName,
          field: _fMed,
          type: TrinaColumnType.text(),
          width: 300,
          enableEditingMode: false,
          renderer: (ctx) {
            if (isNewRow(ctx.row)) {
              // الأزرار تتقاسم عرض الخليّة: حين يضيق العمود تُختصر
              // العناوين (…) بدل أن يفيض الصفّ.
              return Row(
                children: [
                  Flexible(
                    child: TextButton.icon(
                      onPressed: () => _pickMedicineForLine(catalog, null),
                      icon: const Icon(Icons.add_circle_outline, size: 16),
                      label: const Text('اختر مادة…',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  // المصدر الثاني: الكاتلوغ العام. في أول المدة هو قسمٌ داخل
                  // «اختر مادة…» نفسها، فلا زرّ مستقلّ له.
                  if (!widget.isOpeningBalance)
                  Flexible(
                    child: Tooltip(
                      message: 'إضافة صنف من الكاتلوغ العام',
                      child: TextButton.icon(
                        onPressed: _openCatalogPicker,
                        icon: const Icon(Icons.travel_explore, size: 16),
                        label: const Text('من الكاتلوغ…',
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                  // سطر بلا كمية مدفوعة — كلّه كمية مجّانية من المورّد، على
                  // مستوى الفاتورة لا مقيَّداً بسطر مادة مشتراة بعينه.
                  // يمكن تكراره لعدّة مواد.
                  IconButton(
                    onPressed: () => _pickBonusMedicine(catalog),
                    icon: const Icon(Icons.card_giftcard_outlined, size: 16),
                    tooltip: 'إضافة قلم بونص',
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              );
            }
            final l = lineOf(ctx.row);
            if (l == null) return const SizedBox.shrink();
            return InkWell(
              onTap: () => _pickMedicineForLine(catalog, l),
              child: Row(
                children: [
                  // إشارة «قلم بونص» — تُميِّزه عن أسطر الفاتورة العادية
                  // بلمحة، بلا فتح السطر أو قراءة خليّة الكلفة.
                  if (l.isBonusOnly) ...[
                    Tooltip(
                      message: 'قلم بونص — بلا كلفة',
                      child: Icon(Icons.card_giftcard,
                          size: 14, color: context.semantic.success),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Expanded(
                    child: Text(l.medicine.displayName,
                        overflow: TextOverflow.ellipsis),
                  ),
                  Icon(Icons.edit_outlined, size: 13, color: theme.hintColor),
                ],
              ),
            );
          },
        ),
        TrinaColumn(
          title: AppStrings.unitLabel,
          field: _fUnit,
          type: TrinaColumnType.text(),
          width: 120,
          enableEditingMode: false,
          renderer: (ctx) {
            final l = lineOf(ctx.row);
            if (l == null) return const SizedBox.shrink();
            return PopupMenuButton<String>(
              tooltip: AppStrings.unitLabel,
              onSelected: (v) => setState(() {
                final untouched = l.holdsSuggestion && !l.isBonusOnly;
                l.unitId = v;
                final unit = _unitOf(l);
                if (untouched && !l.netHint.isEmpty && unit != null) {
                  final base = ref.read(baseCurrencyProvider);
                  l.suggest(_suggestedCost(
                      unit, l.netHint, base, _selectedCurrency(base)));
                }
              }),
              itemBuilder: (_) => [
                for (final u in l.medicine.units)
                  PopupMenuItem(value: u.unitId, child: Text(u.unitName)),
              ],
              child: Row(
                children: [
                  Expanded(
                    child: Text(ctx.cell.value?.toString() ?? '',
                        overflow: TextOverflow.ellipsis),
                  ),
                  Icon(Icons.arrow_drop_down, size: 16, color: theme.hintColor),
                ],
              ),
            );
          },
        ),
        TrinaColumn(
          title: AppStrings.unitCost,
          field: _fCost,
          type: TrinaColumnType.number(
              format: '#,##0.##', locale: 'en', applyFormatOnInit: false),
          width: 110,
          textAlign: TrinaColumnTextAlign.center,
          enableEditingMode: true,
          checkReadOnly: (row, cell) => isNewRow(row),
          renderer: (ctx) {
            final l = lineOf(ctx.row);
            final v = ctx.cell.value;
            final amount =
                v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');
            final value = Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                amount == null ? '' : Formatters.number(amount),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
            if (l == null || l.isBonusOnly || l.netHint.isEmpty) return value;
            final base = ref.read(baseCurrencyProvider);
            final net = _netPriceOf(
                _unitOf(l), l.netHint, base, _selectedCurrency(base));
            return Row(
              children: [
                Expanded(
                  child: amount == null
                      ? Text(
                          AppStrings.purchasePriceHint,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: theme.hintColor, fontSize: 12),
                        )
                      : value,
                ),
                NetPriceMark(
                  hint: l.netHint,
                  applied: net != null && amount == net,
                  amountLabel: net == null ? null : Formatters.number(net),
                  onApply: () => setState(() => l.suggest(net!)),
                ),
              ],
            );
          },
        ),
        // سعرُ العموم — سعرُ بيع وحدةِ السطر، قابلٌ للتعديل من هنا.
        //
        // الفاتورةُ مناسبةُ التسعير الطبيعية: البضاعة تُستلَم ويُقرَّر سعرُ
        // بيعها في النَّفَس نفسه، بدل رحلةٍ ثانية إلى شاشة الأدوية صنفاً صنفاً.
        // وما يُكتب هنا يُرسَل مع الفاتورة فيُحدّث سعرَ الدواء على الخادم —
        // تركُه كما هو لا يمسّ التسعير.
        TrinaColumn(
          title: 'سعر العموم',
          field: _fSale,
          type: TrinaColumnType.number(
              format: '#,##0.##', locale: 'en', applyFormatOnInit: false),
          width: 110,
          textAlign: TrinaColumnTextAlign.center,
          enableEditingMode: true,
          checkReadOnly: (row, cell) => isNewRow(row),
        ),
        TrinaColumn(
          title: AppStrings.quantity,
          field: _fQty,
          type: TrinaColumnType.number(
              format: '#,##0.##', locale: 'en', applyFormatOnInit: false),
          width: 95,
          textAlign: TrinaColumnTextAlign.center,
          enableEditingMode: true,
          checkReadOnly: (row, cell) => isNewRow(row),
        ),
        // البونص عمود مستقلّ بجانب الكمية: المدفوعة والمجّانية تختلفان في
        // الكلفة (صفر للبونص)، فدمجهما يُفقد أثره في الفاتورة وفي الربح.
        TrinaColumn(
          title: 'بونص',
          field: _fBonus,
          type: TrinaColumnType.number(
              format: '#,##0.##', locale: 'en', applyFormatOnInit: false),
          width: 85,
          textAlign: TrinaColumnTextAlign.center,
          enableEditingMode: true,
          checkReadOnly: (row, cell) => isNewRow(row),
          renderer: (ctx) {
            final v = ctx.cell.value;
            final n =
                v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');
            if (n == null || n == 0) return const SizedBox.shrink();
            return Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                Formatters.number(n),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.semantic.success,
                  fontWeight: FontWeight.w700,
                ),
              ),
            );
          },
        ),
        TrinaColumn(
          title: 'خصم السطر',
          field: _fDiscount,
          type: TrinaColumnType.number(
              format: '#,##0.##', locale: 'en', applyFormatOnInit: false),
          width: 100,
          textAlign: TrinaColumnTextAlign.center,
          enableEditingMode: true,
          checkReadOnly: (row, cell) => isNewRow(row),
        ),
        if (hasBonus)
          appGridNumberColumn('إجمالي الكميات', _fReceived, width: 110,
              renderer: (ctx) {
            final v = ctx.cell.value;
            final n = v is num ? v.toDouble() : 0.0;
            if (n == 0) return const SizedBox.shrink();
            return Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                Formatters.number(n),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            );
          }),
        TrinaColumn(
          title: AppStrings.expiryDateLabel,
          field: _fExpiry,
          type: TrinaColumnType.text(),
          width: 130,
          enableEditingMode: false,
          renderer: (ctx) {
            final l = lineOf(ctx.row);
            if (l == null) return const SizedBox.shrink();
            return InkWell(
              onTap: () async {
                // الانتهاء شهرٌ وسنة كما على العلبة (كالجرد).
                final pick = await showMonthYearPicker(
                  context,
                  initial: l.expiry,
                  title: 'انتهاء ${l.medicine.displayName}',
                );
                if (pick != null && mounted) {
                  setState(() => l.expiry = pick.date);
                }
              },
              child: Row(
                children: [
                  Icon(Icons.event_outlined,
                      size: 14, color: theme.hintColor),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      ctx.cell.value?.toString().isNotEmpty == true
                          ? ctx.cell.value.toString()
                          : AppStrings.expirationDate,
                      overflow: TextOverflow.ellipsis,
                      style: ctx.cell.value?.toString().isNotEmpty == true
                          ? null
                          : TextStyle(
                              color: theme.hintColor, fontSize: 12),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        if (needsBarcode)
          TrinaColumn(
            title: 'الباركود',
            field: _fBarcode,
            type: TrinaColumnType.text(),
            width: 130,
            enableEditingMode: true,
            // يُحرَّر فقط لدواء بلا باركود.
            checkReadOnly: (row, cell) {
              if (isNewRow(row)) return true;
              final l = lineOf(row);
              return l == null || l.medicine.barcode.isNotEmpty;
            },
          ),
        appGridNumberColumn(AppStrings.total, _fTotal, width: 120,
            renderer: (ctx) {
          if (isNewRow(ctx.row)) return const SizedBox.shrink();
          final v = ctx.cell.value;
          final n = v is num ? v.toDouble() : 0.0;
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              Formatters.number(n),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }),
        TrinaColumn(
          title: '',
          field: _fDel,
          type: TrinaColumnType.text(),
          width: 50,
          enableEditingMode: false,
          enableContextMenu: false,
          enableFilterMenuItem: false,
          enableSorting: false,
          renderer: (ctx) {
            final l = lineOf(ctx.row);
            if (l == null) return const SizedBox.shrink();
            return IconButton(
              icon: Icon(Icons.delete_outline,
                  size: 16, color: theme.colorScheme.error),
              visualDensity: VisualDensity.compact,
              tooltip: AppStrings.delete,
              onPressed: () => setState(() {
                _lines.remove(l);
                l.dispose();
              }),
            );
          },
        ),
        TrinaColumn(
            title: '', field: _fId, type: TrinaColumnType.text(), hide: true),
      ],
      rows: [
        for (final l in _lines)
          TrinaRow(cells: {
            _fId: TrinaCell(value: _lineId(l)),
            // القيمة شكليّة: العمود يرسم موضعَ الصفّ لا هذه الخليّة.
            _fNo: TrinaCell(value: ''),
            _fMed: TrinaCell(value: l.medicine.displayName),
            _fUnit: TrinaCell(
                value: l.medicine.units
                        .where((u) => u.unitId == l.unitId)
                        .map((u) => u.unitName)
                        .firstOrNull ??
                    ''),
            _fCost: TrinaCell(
                value: double.tryParse(l.price.text.trim()) ?? ''),
            _fSale: TrinaCell(
                value: double.tryParse(l.salePrice.text.trim()) ?? ''),
            _fQty: TrinaCell(value: double.tryParse(l.qty.text.trim()) ?? ''),
            _fBonus:
                TrinaCell(value: double.tryParse(l.bonus.text.trim()) ?? ''),
            _fDiscount:
                TrinaCell(value: double.tryParse(l.discount.text.trim()) ?? 0),
            // الداخل للمخزون فعلاً: المدفوعة + البونص. البونص كمية إضافية
            // لا جزءٌ من الكمية، فـ«١٠ + ٥» تُدخل ١٥.
            if (hasBonus)
              _fReceived: TrinaCell(
                  value: (double.tryParse(l.qty.text.trim()) ?? 0) + l.bonusQty),
            _fExpiry: TrinaCell(
                value: l.expiry == null ? '' : ExpiryMonth.format(l.expiry!)),
            if (needsBarcode)
              _fBarcode: TrinaCell(
                  value: l.medicine.barcode.isNotEmpty
                      ? l.medicine.barcode
                      : (l.scannedBarcode ?? '')),
            _fTotal: TrinaCell(value: l.lineTotal),
            _fDel: TrinaCell(value: ''),
          }),
        // صف الإضافة الدائم.
        TrinaRow(cells: {
          _fId: TrinaCell(value: _newRowId),
          _fNo: TrinaCell(value: ''),
          _fMed: TrinaCell(value: ''),
          _fUnit: TrinaCell(value: ''),
          _fCost: TrinaCell(value: ''),
          _fSale: TrinaCell(value: ''),
          _fQty: TrinaCell(value: ''),
          _fBonus: TrinaCell(value: ''),
          _fDiscount: TrinaCell(value: 0),
          if (hasBonus) _fReceived: TrinaCell(value: ''),
          _fExpiry: TrinaCell(value: ''),
          if (needsBarcode) _fBarcode: TrinaCell(value: ''),
          _fTotal: TrinaCell(value: ''),
          _fDel: TrinaCell(value: ''),
        }),
      ],
      onChanged: (e) {
        final l = lineOf(e.row);
        if (l == null) return;
        // قلم بونص: الكلفة ممنوعة لا مُهمَلة — رسالة صريحة بدل تجاهل صامت،
        // وإعادة بناء الشبكة (`_gridEpoch`) تُطابق خليّة الكلفة قيمتها
        // الحقيقية (صفر) بدل إبقاء ما كُتب للتوّ معروضاً بلا أثر فعلي.
        if (e.column.field == _fCost && l.isBonusOnly) {
          AppSnackbar.error(context, AppStrings.bonusLineHasNoCost);
          setState(() => _gridEpoch++);
          return;
        }
        setState(() {
          switch (e.column.field) {
            case _fCost:
              final v = e.value is num
                  ? (e.value as num).toDouble()
                  : double.tryParse(e.value?.toString() ?? '');
              if (v != null && v >= 0) l.price.text = _plainNum(v);
            case _fSale:
              // سعرُ العموم مسموحٌ على قلم البونص أيضاً، بخلاف الكلفة:
              // البونص بضاعةٌ تُباع وإن دخلت بكلفة صفر.
              final v = e.value is num
                  ? (e.value as num).toDouble()
                  : double.tryParse(e.value?.toString() ?? '');
              if (v != null && v >= 0) l.salePrice.text = _plainNum(v);
            case _fQty:
              final v = e.value is num
                  ? (e.value as num).toDouble()
                  : double.tryParse(e.value?.toString() ?? '');
              // الصفر مسموح الآن: يحوّل السطر إلى «قلم بونص» بلا كمية
              // مدفوعة (الخادم يقبل سطراً بكمية صفر إن حمل بونصاً).
              if (v != null && v >= 0) {
                l.qty.text = _plainNum(v);
                // تصفير الكمية يجعل السطر قلم بونص فوراً (isBonusOnly
                // محسوبة) — أي كلفة سابقة عليه تُصفَّر معه فلا تبقى معروضة
                // بلا معنى.
                if (v == 0) {
                  l.price.text = '';
                  l.suggested = null;
                }
              }
            case _fBonus:
              // البونص لا يدخل الإجمالي، فلا يُعاد حساب المبالغ بتغييره.
              final b = e.value is num
                  ? (e.value as num).toDouble()
                  : double.tryParse(e.value?.toString() ?? '');
              l.bonus.text = b == null || b <= 0 ? '' : _plainNum(b);
            case _fDiscount:
              final v = e.value is num
                  ? (e.value as num).toDouble()
                  : double.tryParse(e.value?.toString() ?? '');
              if (v != null && v >= 0) l.discount.text = _plainNum(v);
            case _fBarcode:
              final s = e.value?.toString().trim() ?? '';
              l.barcodeCtrl.text = s;
              l.scannedBarcode = s.isEmpty ? null : s;
          }
        });
      },
    );
  }

  Widget _summaryBar(Currency? selected, String? warehouseId, Currency? base) {
    final theme = Theme.of(context);
    return Container(
      // شريط ملخص بأسلوب سطح المكتب (مطابق لفاتورة المبيعات).
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: context.semantic.border)),
      ),
      child: Row(
        children: [
          InvoiceTotalBadge(total: _total, selected: selected, base: base),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: 130,
            child: AppNumberField(
              controller: _discountAmountCtrl,
              label: 'خصم الفاتورة',
              enabled: !_saving,
              onChanged: (String v) =>
                  setState(() => _discountAmount = double.tryParse(v) ?? 0),
            ),
          ),
          const Spacer(),
          SizedBox(
            width: 180,
            child: AppButton.primary(
              label: _saving ? AppStrings.saving : AppStrings.save,
              icon: Icons.save_outlined,
              isLoading: _saving,
              onPressed: () => _save(warehouseId, base),
            ),
          ),
        ],
      ),
    );
  }
}


/// تنويه أعلى فاتورة الشراء: يشرح أن سعر الشراء مقترَح تلقائياً من سعر المبيع،
/// ويتيح تغيير النسبة أو إعادتها لافتراضيّها. القيمة نفسها تبقى قابلة للتعديل
/// مباشرةً في خلية السعر داخل الجدول.
/// شريحةُ نسبة الكلفة — في صفّ الترويسة لا فوقه.
///
/// كانت شريطاً بعرض الشاشة يشرح القاعدة بجملةٍ كاملة؛ وهي قاعدةٌ تُقرأ مرّةً
/// ويُعمَل بها كلَّ يوم. فبقي منها ما يُنظر إليه فعلاً — الرقمُ وزرُّ تغييره —
/// وذهب الشرحُ إلى التلميح.
class _CostPercentField extends StatelessWidget {
  const _CostPercentField({
    required this.percent,
    required this.isDefault,
    required this.onEdit,
    required this.onReset,
  });

  final double percent;
  final bool isDefault;
  final VoidCallback onEdit;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = context.semantic.info;
    final shown = percent == percent.roundToDouble()
        ? percent.toInt().toString()
        : percent.toString();

    return Tooltip(
      message: 'سعر الشراء المقترَح = $shown٪ من سعر المبيع. '
          'غيّر النسبة، أو اكتب السعر مباشرةً في عمود «سعر التكلفة».',
      child: InkWell(
        onTap: onEdit,
        borderRadius: AppRadius.brMd,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: 'نسبة الكلفة من المبيع',
            prefixIcon: Icon(Icons.auto_awesome_outlined, color: accent),
            suffixIcon: isDefault
                ? const Padding(
                    padding: EdgeInsets.only(right: AppSpacing.sm),
                    child: Icon(Icons.edit_outlined, size: 18),
                  )
                : IconButton(
                    icon: const Icon(Icons.restart_alt, size: 18),
                    tooltip: 'إرجاع النسبة الافتراضية',
                    onPressed: onReset,
                  ),
          ),
          child: Text(
            '$shown٪',
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w700, color: accent),
          ),
        ),
      ),
    );
  }
}

class _CostPercentDialog extends StatefulWidget {
  const _CostPercentDialog({required this.initial});

  final double initial;

  @override
  State<_CostPercentDialog> createState() => _CostPercentDialogState();
}

class _CostPercentDialogState extends State<_CostPercentDialog> {
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.initial == widget.initial.roundToDouble()
        ? widget.initial.toInt().toString()
        : widget.initial.toString(),
  );
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final value = double.tryParse(_ctrl.text.trim().replaceAll('٪', ''));
    if (value == null || value <= 0 || value > 100) {
      setState(() => _error = 'أدخل نسبة بين 1 و 100');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('نسبة سعر الشراء'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'سعر الشراء المقترَح = النسبة × سعر المبيع. تُطبَّق على الأسطر التي '
            'لم تعدّل سعرها يدوياً، وعلى ما تضيفه بعدها.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'النسبة ٪',
              suffixText: '٪',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(onPressed: _submit, child: const Text(AppStrings.save)),
      ],
    );
  }
}

