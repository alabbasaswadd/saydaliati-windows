import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/money/money_precision.dart';
import 'package:saydaliati/core/refresh/ledger_refresh.dart';
import 'package:saydaliati/core/theme/app_breakpoints.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/domain/net_price_hint.dart';
import 'package:saydaliati/features/catalog/presentation/add_catalog_with_opening_quantity.dart';
import 'package:saydaliati/features/catalog/presentation/ensure_catalog_rate.dart';
import 'package:saydaliati/features/catalog/presentation/widgets/net_price_hint_bar.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/medicine_scan_actions.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/medicines/presentation/widgets/medicine_picker_field.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_catalog_import_dialog.dart';
import 'package:saydaliati/features/purchases/domain/entities/create_purchase_input.dart';
import 'package:saydaliati/features/purchases/domain/expiry_month.dart';
import 'package:saydaliati/features/purchases/domain/opening_balance_pricing.dart';
import 'package:saydaliati/features/purchases/presentation/widgets/month_year_picker.dart';
import 'package:saydaliati/features/purchases/purchase_providers.dart';
import 'package:saydaliati/features/reports/report_providers.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/shortcuts/presentation/widgets/save_shortcut.dart';
import 'package:saydaliati/features/stock/stock_providers.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/services/barcode_scanner.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/inputs/app_date_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// مفتاح مسودة الجرد في التفضيلات المحلية.
const _draftKey = 'stocktake_entry_draft_v1';

/// سطر جرد: صنفٌ بوحدته، وانتهاءٌ (شهر/سنة)، وكميةٌ وكلفة.
class _CountLine {
  _CountLine({
    required this.medicine,
    required this.unitId,
    required double quantity,
    required double cost,
    DateTime? expiry,
  }) {
    qty.text = Formatters.editable(quantity);
    suggest(cost);
    this.expiry.text = expiry == null ? '' : ExpiryMonth.format(expiry);
  }

  final Medicine medicine;
  String unitId;
  final qty = TextEditingController();
  final cost = TextEditingController();
  final expiry = TextEditingController();

  NetPriceHint netHint = NetPriceHint.none;

  /// ما كتبه البرنامجُ في خانة الكلفة — ما خالفه كتبه الصيدلي فلا يُمسّ.
  String suggested = '';

  void suggest(double value) =>
      cost.text = suggested = value > 0 ? Formatters.editable(value) : '';

  MedicineUnit? get unit =>
      medicine.units.where((u) => u.unitId == unitId).firstOrNull;

  double get quantity => Formatters.parse(qty.text) ?? 0;
  double get unitCost => Formatters.parse(cost.text) ?? 0;
  double get total => quantity * unitCost;

  /// `null` إذا كان الحقل فارغاً — مسموح: بعض ما على الرفّ بلا تاريخ مقروء.
  DateTime? get expiryDate => ExpiryMonth.parse(expiry.text);

  /// نصٌّ مكتوب لا يُقرأ تاريخاً — يمنع الحفظ حتى يُصحَّح.
  bool get hasInvalidExpiry =>
      expiry.text.trim().isNotEmpty && expiryDate == null;

  String get unitName =>
      medicine.units.where((u) => u.unitId == unitId).firstOrNull?.unitName ??
      '';

  Map<String, dynamic> toJson() => {
    'medicineId': medicine.id,
    'unitId': unitId,
    'qty': qty.text,
    'cost': cost.text,
    'expiry': expiry.text,
  };

  void dispose() {
    qty.dispose();
    cost.dispose();
    expiry.dispose();
  }
}

/// الجرد — إدخالٌ سريع للمخزون الموجود على الرفّ: **الصنف ← الانتهاء (شهر/سنة)
/// ← الكمية**، ثم Enter، كما في تطبيق الموبايل.
///
/// يُحفَظ الجرد **فاتورةَ أول مدة**: مخزونٌ بلا مورّد يُقيَّد مقابل رأس المال،
/// بدفعاتٍ منفصلة لكل تاريخ انتهاء — فالعلب التي تنتهي في أيار لا تختفي خلف
/// التي تنتهي في تشرين، ويبقى تنبيه الصلاحية صادقاً.
///
/// الكلفة تُقترَح من سعر النت، وإلا من سعر المبيع ناقص هامش الصيدلية
/// ([OpeningBalancePricing])، وتبقى قابلة للتعديل في الجدول. ومَن لا تشمل
/// باقتُه سعرَ النت يكتبها بنفسه.
///
/// الجرد عملٌ طويل، فالأسطر تُحفظ **مسودةً محلية** بعد كل تعديل وتُستعاد عند
/// العودة إلى الشاشة — إغلاق التطبيق أو انقطاع الكهرباء لا يُضيّع ساعة عدّ.
class StocktakeEntryPage extends ConsumerStatefulWidget {
  const StocktakeEntryPage({this.embedded = false, super.key});

  /// داخل شاشة «الجرد» الموحّدة — بلا شريط عنوانٍ خاص.
  final bool embedded;

  @override
  ConsumerState<StocktakeEntryPage> createState() => _StocktakeEntryPageState();
}

class _StocktakeEntryPageState extends ConsumerState<StocktakeEntryPage> {
  final List<_CountLine> _lines = [];

  // ── سطر الإدخال ─────────────────────────────────────────────────────
  Medicine? _picked;
  String? _pickedUnitId;
  final _expiryCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _pickFocus = FocusNode(debugLabel: 'stocktake-pick');
  final _expiryFocus = FocusNode(debugLabel: 'stocktake-expiry');
  final _qtyFocus = FocusNode(debugLabel: 'stocktake-qty');
  String? _expiryError;

  DateTime _date = DateTime.now();
  bool _saving = false;
  bool _draftRestored = false;
  Timer? _draftTimer;

  /// السطر الذي أُضيف أو زِيدت كميته للتوّ — يُبرَز لحظةً ليُرى أين ذهب.
  _CountLine? _flash;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pickFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _expiryCtrl.dispose();
    _qtyCtrl.dispose();
    _pickFocus.dispose();
    _expiryFocus.dispose();
    _qtyFocus.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  // ── المسودة ─────────────────────────────────────────────────────────

  Future<void> _restoreDraft(List<Medicine> catalog) async {
    _draftRestored = true;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_draftKey);
    if (raw == null || !mounted) return;
    try {
      final byId = {for (final m in catalog) m.id: m};
      final restored = <_CountLine>[];
      for (final item
          in (jsonDecode(raw) as List).cast<Map<String, dynamic>>()) {
        final med = byId[item['medicineId']];
        if (med == null || med.units.isEmpty) continue;
        final unitId = med.units.any((u) => u.unitId == item['unitId'])
            ? item['unitId'] as String
            : med.units.first.unitId;
        final line = _CountLine(
          medicine: med,
          unitId: unitId,
          quantity: 0,
          cost: 0,
        );
        line.qty.text = item['qty'] as String? ?? '';
        line.cost.text = item['cost'] as String? ?? '';
        line.expiry.text = item['expiry'] as String? ?? '';
        restored.add(line);
      }
      if (restored.isEmpty) return;
      setState(() => _lines.addAll(restored));
      unawaited(_loadNetPrices(restored));
      AppSnackbar.success(
        context,
        'استُعيدت مسودة جرد غير محفوظة (${restored.length} سطر)',
      );
    } catch (_) {
      // مسودة تالفة لا تُعطّل الشاشة — تُهمَل.
      await prefs.remove(_draftKey);
    }
  }

  /// يحفظ المسودة بعد هدوء الكتابة — لا كتابة على القرص مع كل حرف.
  void _scheduleDraftSave() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 600), _writeDraft);
  }

  Future<void> _writeDraft() async {
    final prefs = await SharedPreferences.getInstance();
    if (_lines.isEmpty) {
      await prefs.remove(_draftKey);
    } else {
      await prefs.setString(
        _draftKey,
        jsonEncode([for (final l in _lines) l.toJson()]),
      );
    }
  }

  // ── سعر النت ────────────────────────────────────────────────────────

  bool get _netDenied =>
      ref.read(planAccessProvider).denies(PlanKeys.netPrices);

  Future<void> _loadNetPrices(List<_CountLine> lines) async {
    final hints = <_CountLine, NetPriceHint>{};
    for (final l in lines) {
      final hint = await netPriceHintOfMedicine(ref, l.medicine);
      if (!mounted) return;
      if (!hint.isEmpty) hints[l] = hint;
    }
    if (hints.isEmpty) return;
    setState(() {
      hints.forEach((l, hint) {
        if (!_lines.contains(l)) return;
        l.netHint = hint;
        if (l.cost.text == l.suggested) l.suggest(_suggestedCost(l));
      });
    });
    _scheduleDraftSave();
  }

  /// سعرُ النت لوحدة السطر، أو `null` حين لا يُعرف.
  double? _netPriceOf(_CountLine l) {
    final net = l.netHint.forUnit(l.unit);
    return net == null
        ? null
        : MoneyPrecision.round(net, ref.read(baseCurrencyProvider)?.code);
  }

  double _suggestedCost(_CountLine l) =>
      _netPriceOf(l) ??
      (_netDenied
          ? 0
          : OpeningBalancePricing.suggestedCost(l.unit?.salePrice ?? 0, ''));

  // ── الإدخال ─────────────────────────────────────────────────────────

  MedicineUnit _defaultUnit(Medicine m) =>
      m.units.firstWhere((u) => u.isDefault, orElse: () => m.units.first);

  void _select(Medicine m) {
    if (m.units.isEmpty) {
      AppSnackbar.error(context, AppStrings.noPricedUnitForProduct);
      return;
    }
    setState(() {
      _picked = m;
      _pickedUnitId = _defaultUnit(m).unitId;
      _expiryError = null;
    });
    // الانتهاء يُختار لا يُكتب: المنتقي يظهر من تلقائه بعد الصنف.
    unawaited(_pickEntryExpiry());
  }

  /// يفتح منتقي الشهر/السنة لسطر الإدخال. الاختيار ← الكمية مباشرة؛
  /// والإغلاق بلا اختيار ← حقل الانتهاء لمن يفضّل الكتابة.
  Future<void> _pickEntryExpiry() async {
    final pick = await showMonthYearPicker(
      context,
      initial: ExpiryMonth.parse(_expiryCtrl.text),
      title: _picked == null ? null : 'انتهاء ${_picked!.displayName}',
    );
    if (!mounted) return;
    if (pick == null) {
      _expiryFocus.requestFocus();
      _expiryCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _expiryCtrl.text.length,
      );
      return;
    }
    setState(() {
      _expiryCtrl.text = pick.date == null
          ? ''
          : ExpiryMonth.format(pick.date!);
      _expiryError = null;
    });
    _qtyFocus.requestFocus();
    _qtyCtrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _qtyCtrl.text.length,
    );
  }

  /// تغيير انتهاء سطرٍ في الجدول — بالمنتقي نفسه.
  Future<void> _pickLineExpiry(_CountLine l) async {
    final pick = await showMonthYearPicker(
      context,
      initial: l.expiryDate,
      title: 'انتهاء ${l.medicine.displayName}',
    );
    if (pick == null || !mounted) return;
    setState(
      () => l.expiry.text = pick.date == null
          ? ''
          : ExpiryMonth.format(pick.date!),
    );
    _scheduleDraftSave();
  }

  Future<void> _openPicker(List<Medicine> catalog) async {
    final m = await showMedicinePicker(context, catalog);
    if (m != null && mounted) _select(m);
  }

  /// يُنشَأ دواءٌ من الكاتلوغ الآن — يمنع طلباً مزدوجاً ويُظهر مؤشّراً.
  bool _catalogBusy = false;

  /// الكاتلوغ العام. يُغلَق بعد الاختيار: الجرد صنفٌ واحد في كل مرّة، ويتبعه
  /// منتقي الشهر/السنة مباشرةً.
  Future<void> _openCatalogPicker() => showPosCatalogImportDialog(
        context,
        closeOnPick: true,
        onPick: _selectFromCatalog,
      );

  /// صنفٌ من الكاتلوغ → دواءٌ في «أدويتي» بلا مخزون → يُختار للجرد.
  ///
  /// الكمية تأتي من سطر الجرد نفسه فتُقيَّد في فاتورة أول المدة عند الحفظ،
  /// لا مخزوناً بلا مستند. صنفٌ مُضاف سلفاً لا يتكرّر: الخادم يعيد الدواء
  /// نفسه. [scannedCode] يُلحَق بالدواء إن لم يحمل الكاتلوغ باركوداً.
  Future<bool> _selectFromCatalog(CatalogItem item, {String? scannedCode}) async {
    if (_catalogBusy) return false;
    setState(() => _catalogBusy = true);
    try {
      await ensureCatalogRate(context, ref, [item]);
      if (!mounted) return false;
      final created = await createMedicineFromCatalog(
        ref: ref,
        item: item,
        scannedBarcode: scannedCode,
      );
      if (!mounted) return false;
      if (created == null) {
        AppSnackbar.error(
            context, 'تعذّر إضافة «${item.displayName}» من الكاتلوغ');
        return false;
      }
      // بعد إغلاق نافذة الكاتلوغ، لا فوقها: _select يفتح منتقي الانتهاء.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _select(created);
      });
      return true;
    } catch (e) {
      if (mounted) showFailureSnackbar(context, e);
      return false;
    } finally {
      if (mounted) setState(() => _catalogBusy = false);
    }
  }

  /// Enter في حقل الانتهاء: يُقبَل الفارغ (بلا تاريخ) أو تاريخٌ مقروء.
  void _submitExpiry() {
    final text = _expiryCtrl.text.trim();
    if (text.isNotEmpty && ExpiryMonth.parse(text) == null) {
      setState(() => _expiryError = 'اكتب الشهر/السنة مثل 05/2027');
      _expiryFocus.requestFocus();
      return;
    }
    if (text.isNotEmpty) {
      _expiryCtrl.text = ExpiryMonth.format(ExpiryMonth.parse(text)!);
    }
    setState(() => _expiryError = null);
    _qtyFocus.requestFocus();
    _qtyCtrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _qtyCtrl.text.length,
    );
  }

  void _addLine() {
    final m = _picked;
    if (m == null) {
      AppSnackbar.error(context, 'اختر الصنف أولاً');
      _pickFocus.requestFocus();
      return;
    }
    final expiryText = _expiryCtrl.text.trim();
    final expiry = ExpiryMonth.parse(expiryText);
    if (expiryText.isNotEmpty && expiry == null) {
      setState(() => _expiryError = 'اكتب الشهر/السنة مثل 05/2027');
      _expiryFocus.requestFocus();
      return;
    }
    final qty = Formatters.parse(_qtyCtrl.text) ?? 0;
    if (qty <= 0) {
      AppSnackbar.error(context, 'اكتب الكمية');
      _qtyFocus.requestFocus();
      return;
    }
    final unit = m.units.firstWhere(
      (u) => u.unitId == _pickedUnitId,
      orElse: () => _defaultUnit(m),
    );

    // الصنف نفسه بالوحدة نفسها والانتهاء نفسه = الدفعة نفسها: تُجمَع الكمية
    // بدل سطرٍ مكرَّر (عُلبٌ من الدفعة نفسها على رفّين). وانتهاءٌ مختلف =
    // دفعة مستقلّة بسطرها.
    final existing = _lines
        .where(
          (l) =>
              l.medicine.id == m.id &&
              l.unitId == unit.unitId &&
              l.expiryDate == expiry,
        )
        .firstOrNull;

    setState(() {
      if (existing != null) {
        existing.qty.text = Formatters.editable(existing.quantity + qty);
        _flash = existing;
      } else {
        final line = _CountLine(
          medicine: m,
          unitId: unit.unitId,
          quantity: qty,
          cost: 0,
          expiry: expiry,
        );
        line.suggest(_suggestedCost(line));
        unawaited(_loadNetPrices([line]));
        _lines.insert(0, line);
        _flash = line;
      }
      _picked = null;
      _pickedUnitId = null;
      _expiryCtrl.clear();
      _qtyCtrl.clear();
      _expiryError = null;
    });
    _scheduleDraftSave();
    _pickFocus.requestFocus();
  }

  void _removeLine(_CountLine line) {
    setState(() {
      _lines.remove(line);
      if (identical(_flash, line)) _flash = null;
    });
    line.dispose();
    _scheduleDraftSave();
  }

  Future<void> _clearAll() async {
    if (_lines.isEmpty) return;
    final ok = await showConfirmationDialog(
      context,
      title: 'مسح الجرد',
      message: 'سيُحذف ${_lines.length} سطر من هذه المسودة. متابعة؟',
      confirmLabel: 'مسح',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final old = List<_CountLine>.of(_lines);
    setState(() {
      _lines.clear();
      _flash = null;
    });
    for (final l in old) {
      l.dispose();
    }
    await _writeDraft();
  }

  Future<void> _pickDate() async {
    final day = await showAppDatePicker(
      context,
      initial: _date,
      helpText: 'تاريخ الجرد',
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (day == null || !mounted) return;
    final now = DateTime.now();
    var picked = DateTime(day.year, day.month, day.day, now.hour, now.minute);
    if (picked.isAfter(now)) picked = now;
    setState(() => _date = picked);
  }

  // ── الحفظ ───────────────────────────────────────────────────────────

  double get _totalValue => _lines.fold(0, (s, l) => s + l.total);
  double get _totalQty => _lines.fold(0, (s, l) => s + l.quantity);

  /// مفتاحُ حماية التكرار — ثابتٌ عبر محاولات الجردة الواحدة (مهلةُ
  /// شبكةٍ وإعادةُ «حفظ» لا تُنشئان فاتورتَي أول مدةٍ مزدوجتين)،
  /// ويتجدّد بعد كل حفظٍ ناجح: الشاشة تبقى حيّةً للجردة التالية.
  String _clientRequestId = const Uuid().v4();

  Future<void> _save() async {
    if (_saving) return;
    final warehouseId = ref.read(defaultWarehouseIdProvider).value;
    final base = ref.read(baseCurrencyProvider);
    if (warehouseId == null || warehouseId.isEmpty) {
      AppSnackbar.error(context, AppStrings.warehouseNotSet);
      return;
    }
    if (base == null) {
      AppSnackbar.error(context, AppStrings.selectCurrency);
      return;
    }
    if (_lines.isEmpty) {
      AppSnackbar.error(context, 'لا أسطر في الجرد بعد');
      return;
    }
    if (_lines.any((l) => l.quantity <= 0)) {
      AppSnackbar.error(context, 'يوجد سطر بلا كمية');
      return;
    }
    if (_lines.any((l) => l.hasInvalidExpiry)) {
      AppSnackbar.error(context, 'يوجد تاريخ انتهاء غير صحيح (الصيغة 05/2027)');
      return;
    }
    // نسيانُ الخانة الفارغة يُسجّل البضاعةَ بكلفة صفر، والصفرُ المكتوب مقبول.
    if (_netDenied) {
      final blank =
          _lines.where((l) => l.cost.text.trim().isEmpty).firstOrNull;
      if (blank != null) {
        AppSnackbar.error(context,
            AppStrings.purchasePriceMissing(blank.medicine.displayName));
        return;
      }
    }

    final ok = await showConfirmationDialog(
      context,
      title: 'حفظ الجرد',
      message:
          'سيُحفظ ${_lines.length} سطر (${Formatters.qty(_totalQty)} قطعة) '
          'فاتورةَ أول مدة بقيمة ${Formatters.money(_totalValue)}.',
      confirmLabel: 'حفظ',
      icon: Icons.fact_check_outlined,
    );
    if (!ok || !mounted) return;

    setState(() => _saving = true);
    final input = CreatePurchaseInput(
      clientRequestId: _clientRequestId,
      currencyId: base.id,
      warehouseId: warehouseId,
      purchaseDate: _date,
      totalAmount: _totalValue,
      paymentMethod: PaymentMethod.cash,
      isOpeningBalance: true,
      note: 'جرد',
      lines: [
        // بالترتيب الذي أُدخِل به (الجدول يعرض الأحدث أولاً).
        for (final l in _lines.reversed)
          CreatePurchaseLineInput(
            medicineId: l.medicine.id,
            unitId: l.unitId,
            unitPrice: l.unitCost,
            quantity: l.quantity,
            expiryDate: l.expiryDate,
          ),
      ],
    );
    final result = await ref.read(purchaseRepositoryProvider).create(input);
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold((_) async {
      ref.invalidate(purchasesListProvider);
      ref.invalidate(openingBalancesListProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(medicineCatalogProvider);
      // تبويب «عرض الجرد» وتقرير المخزون يعرضان ما حُفظ للتوّ.
      ref.invalidate(stocktakeProvider);
      ref.invalidate(inventoryReportProvider);
      ref.invalidate(stockListProvider);
      refreshLedgerViews(ref);
      final old = List<_CountLine>.of(_lines);
      // جردةٌ جديدة = مفتاحُ تكرارٍ جديد (انظر تعليق الحقل).
      _clientRequestId = const Uuid().v4();
      setState(() {
        _lines.clear();
        _flash = null;
        _date = DateTime.now();
      });
      for (final l in old) {
        l.dispose();
      }
      await _writeDraft();
      if (!mounted) return;
      AppSnackbar.success(context, 'حُفظ الجرد فاتورةَ أول مدة');
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      } else {
        _pickFocus.requestFocus();
      }
    }, (failure) => showFailureSnackbar(context, failure));
  }

  // ── البناء ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(medicineCatalogProvider).value ?? const [];
    // يُراقَبان ليكونا حاضرَين لحظةَ اقتراح سعر النت.
    ref
      ..watch(baseCurrencyProvider)
      ..watch(planAccessProvider);
    if (!_draftRestored && catalog.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _restoreDraft(catalog),
      );
    }

    return BarcodeScannerListener(
      onScan: (code) => handleScannedBarcode(
        context: context,
        ref: ref,
        catalog: catalog,
        code: code,
        onFound: _select,
        // علبةٌ ليست في «أدويتي»: تُبحث في الكاتلوغ وتُختار للجرد مباشرةً.
        onCatalogItem: (item, scanned) async {
          await _selectFromCatalog(item, scannedCode: scanned);
        },
      ),
      child: SaveShortcut(
        enabled: !_saving && _lines.isNotEmpty,
        onSave: _save,
        child: Scaffold(
          // داخل شاشة «الجرد» الموحّدة العنوانُ للشاشة الأم؛ و«مسح الكل» في
          // التذييل بجانب الحفظ في الحالتين.
          appBar: widget.embedded
              ? null
              : AppBar(title: const Text('إدخال الجرد')),
          body: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _entryBar(catalog),
                const SizedBox(height: AppSpacing.md),
                if (_lines.any((l) => l.netHint.locked)) ...[
                  const NetPriceUpsell(),
                  const SizedBox(height: AppSpacing.md),
                ],
                Expanded(child: _table()),
                const SizedBox(height: AppSpacing.md),
                _footer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _entryBar(List<Medicine> catalog) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'اختر الصنف ← اختر الشهر والسنة ← الكمية، ثم Enter. '
              'يمكن مسح الباركود مباشرةً.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.hintColor,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // بلا أبعادٍ ثابتة: الحقول تتقاسم العرض المتاح بنِسَب، وتنكسر
            // إلى سطرين حين يضيق الشريط نفسه (الشاشة قد تكون مضمَّنة).
            LayoutBuilder(
              builder: (context, constraints) => _entryFields(
                catalog,
                compact: constraints.maxWidth < AppBreakpoints.medium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// حقول شريط الإدخال.
  ///
  /// عريض: سطرٌ واحد بنِسَب (الصنف أعرضها). ضيّق: الصنف وزرّ الكاتلوغ في
  /// سطر، والوحدة والانتهاء والكمية والإضافة في سطرٍ تحته. كل حقلٍ داخل
  /// [_Labeled] — وزرّ الإضافة أيضاً بعنوانٍ فارغ — فتصطفّ كلّها على خطٍّ
  /// واحد دون إزاحةٍ يدوية.
  Widget _entryFields(List<Medicine> catalog, {required bool compact}) {
    final theme = Theme.of(context);
    final m = _picked;
    const gap = SizedBox(width: AppSpacing.sm);
    final hasUnits = m != null && m.units.length > 1;

    final item = _Labeled(
                    label: 'الصنف',
                    child: InkWell(
                      focusNode: _pickFocus,
                      borderRadius: AppRadius.brMd,
                      onTap: () => _openPicker(catalog),
                      child: InputDecorator(
                        isFocused: _pickFocus.hasFocus,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                        child: Text(
                          m == null
                              ? 'اضغط Enter للبحث عن صنف…'
                              : m.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: m == null
                              ? theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.hintColor,
                                )
                              : theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                        ),
                      ),
                    ),
                  );

    // الكاتلوغ العام: صنفٌ ليس في «أدويتي» يُضاف منه ويُختار مباشرةً.
    final fromCatalog = _Labeled(
      label: '',
      child: OutlinedButton.icon(
        onPressed: _catalogBusy ? null : _openCatalogPicker,
        icon: _catalogBusy
            ? SizedBox.square(
                dimension: IconTheme.of(context).size ?? 18,
                child: const CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.travel_explore),
        label: const Text('من الكاتلوغ'),
      ),
    );

    // ── الوحدة (حين يكون للصنف أكثر من وحدة) ──
    final unit = hasUnits
        ? _Labeled(
            label: 'الوحدة',
            child: DropdownButtonFormField<String>(
              initialValue: _pickedUnitId,
              isDense: true,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true),
              items: [
                for (final u in m.units)
                  DropdownMenuItem(
                    value: u.unitId,
                    child: Text(u.unitName, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _pickedUnitId = v),
            ),
          )
        : null;

    // ── الانتهاء ──
    final expiry = _Labeled(
                    label: 'الانتهاء (شهر/سنة أو يوم/شهر/سنة)',
                    child: TextField(
                      controller: _expiryCtrl,
                      focusNode: _expiryFocus,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.ltr,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9٠-٩۰-۹/\-. ]'),
                        ),
                        LengthLimitingTextInputFormatter(10),
                      ],
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'MM/YYYY',
                        errorText: _expiryError,
                        errorMaxLines: 2,
                        suffixIcon: IconButton(
                          tooltip: 'اختيار الشهر والسنة',
                          icon: const Icon(
                            Icons.calendar_month_outlined,
                            size: 18,
                          ),
                          onPressed: _pickEntryExpiry,
                        ),
                      ),
                      onChanged: (_) {
                        if (_expiryError != null) {
                          setState(() => _expiryError = null);
                        }
                      },
                      onSubmitted: (_) => _submitExpiry(),
                    ),
                  );

    // ── الكمية ──
    final qty = _Labeled(
      label: 'الكمية',
      child: TextField(
        controller: _qtyCtrl,
        focusNode: _qtyFocus,
        textAlign: TextAlign.center,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(isDense: true),
        onSubmitted: (_) => _addLine(),
      ),
    );

    final add = _Labeled(
      label: '',
      child: FilledButton.icon(
        onPressed: _addLine,
        icon: const Icon(Icons.add),
        label: const Text('إضافة'),
      ),
    );

    // الوحدة والانتهاء والكمية بنِسَبٍ من العرض لا بعروضٍ ثابتة.
    final details = <Widget>[
      if (unit != null) ...[Expanded(flex: 2, child: unit), gap],
      Expanded(flex: 3, child: expiry),
      gap,
      Expanded(flex: 2, child: qty),
      gap,
      add,
    ];

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: item), gap, fromCatalog],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: details),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 6, child: item),
        gap,
        fromCatalog,
        gap,
        ...details,
      ],
    );
  }

  Widget _table() {
    final theme = Theme.of(context);
    if (_lines.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.fact_check_outlined,
              size: 56,
              color: theme.hintColor.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'لم يُجرَد شيء بعد',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.hintColor,
              ),
            ),
          ],
        ),
      );
    }
    final headerStyle = theme.textTheme.labelLarge?.copyWith(
      color: theme.hintColor,
      fontWeight: FontWeight.w600,
    );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: 0.5,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                SizedBox(width: 40, child: Text('#', style: headerStyle)),
                Expanded(flex: 5, child: Text('الصنف', style: headerStyle)),
                SizedBox(width: 120, child: Text('الوحدة', style: headerStyle)),
                SizedBox(
                  width: 120,
                  child: Text(
                    'الانتهاء',
                    textAlign: TextAlign.center,
                    style: headerStyle,
                  ),
                ),
                SizedBox(
                  width: 100,
                  child: Text(
                    'الكمية',
                    textAlign: TextAlign.center,
                    style: headerStyle,
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: Text(
                    'الكلفة',
                    textAlign: TextAlign.center,
                    style: headerStyle,
                  ),
                ),
                SizedBox(
                  width: 130,
                  child: Text(
                    'الإجمالي',
                    textAlign: TextAlign.end,
                    style: headerStyle,
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: _lines.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) => _row(_lines[i], _lines.length - i),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(_CountLine l, int number) {
    final theme = Theme.of(context);
    final expiry = l.expiryDate;
    final expired = expiry != null && expiry.isBefore(DateTime.now());
    final flashing = identical(_flash, l);
    InputDecoration cellDeco({String? error}) => InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      errorText: error,
      errorStyle: const TextStyle(height: 0, fontSize: 0),
    );

    return AnimatedContainer(
      key: ObjectKey(l),
      duration: const Duration(milliseconds: 400),
      color: flashing
          ? theme.colorScheme.primary.withValues(alpha: 0.08)
          : Colors.transparent,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              '$number',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.hintColor,
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l.medicine.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if ((l.medicine.manufacturerName ?? '').isNotEmpty)
                  Text(
                    l.medicine.manufacturerName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.hintColor,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 120,
            child: l.medicine.units.length > 1
                ? DropdownButton<String>(
                    value: l.unitId,
                    isDense: true,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final u in l.medicine.units)
                        DropdownMenuItem(
                          value: u.unitId,
                          child: Text(u.unitName),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        l.unitId = v;
                        l.suggest(_suggestedCost(l));
                      });
                      _scheduleDraftSave();
                    },
                  )
                : Text(l.unitName),
          ),
          SizedBox(
            width: 120,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              // يُختار بالمنتقي لا يُكتب: النقر على الخلية يفتحه.
              child: TextField(
                controller: l.expiry,
                readOnly: true,
                onTap: () => _pickLineExpiry(l),
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: expired
                    ? TextStyle(color: theme.colorScheme.error)
                    : null,
                decoration: cellDeco(error: l.hasInvalidExpiry ? '' : null)
                    .copyWith(hintText: 'بلا تاريخ'),
              ),
            ),
          ),
          SizedBox(
            width: 100,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: TextField(
                controller: l.qty,
                textAlign: TextAlign.center,
                decoration: cellDeco(error: l.quantity <= 0 ? '' : null),
                onChanged: (_) {
                  setState(() {});
                  _scheduleDraftSave();
                },
              ),
            ),
          ),
          SizedBox(
            width: 120,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: TextField(
                controller: l.cost,
                textAlign: TextAlign.center,
                decoration: cellDeco().copyWith(
                  hintText:
                      l.netHint.locked ? AppStrings.purchasePriceHint : null,
                  suffixIconConstraints: const BoxConstraints(),
                  suffixIcon: l.netHint.isEmpty ? null : _netMark(l),
                ),
                onChanged: (_) {
                  setState(() {});
                  _scheduleDraftSave();
                },
              ),
            ),
          ),
          SizedBox(
            width: 130,
            child: Text(
              Formatters.money(l.total),
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 48,
            child: IconButton(
              tooltip: AppStrings.delete,
              icon: Icon(Icons.close, size: 18, color: theme.colorScheme.error),
              onPressed: () => _removeLine(l),
            ),
          ),
        ],
      ),
    );
  }

  Widget _netMark(_CountLine l) {
    final net = _netPriceOf(l);
    return NetPriceMark(
      hint: l.netHint,
      applied: net != null && l.unitCost == net,
      amountLabel: net == null ? null : Formatters.number(net),
      onApply: () {
        setState(() => l.suggest(net!));
        _scheduleDraftSave();
      },
    );
  }

  Widget _footer() {
    final items = _lines.map((l) => l.medicine.id).toSet().length;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        // التفاف لا صفٌّ جامد: في نافذةٍ ضيّقة تنزل الأزرار تحت الأرقام بدل
        // أن تُدفَع خارج الشاشة.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: AppSpacing.sm,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: AppSpacing.xs,
              children: [
                _Stat(label: 'الأصناف', value: Formatters.integer(items)),
                _Stat(
                  label: 'الدفعات',
                  value: Formatters.integer(_lines.length),
                ),
                _Stat(label: 'الكمية', value: Formatters.qty(_totalQty)),
                _Stat(
                  label: 'القيمة (كلفة)',
                  value: Formatters.money(_totalValue),
                ),
              ],
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                if (_lines.isNotEmpty)
                  TextButton.icon(
                    onPressed: _saving ? null : _clearAll,
                    icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                    label: const Text('مسح الكل'),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                  ),
                TextButton.icon(
                  onPressed: _saving ? null : _pickDate,
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(AppDate.ymd(_date)),
                ),
                Tooltip(
                  message: 'يُحفظ الجرد فاتورةَ أول مدة',
                  child: FilledButton.icon(
                    onPressed: _saving || _lines.isEmpty ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: const Text('حفظ الجرد (Ctrl+S)'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor),
        ),
        const SizedBox(height: 4),
        child,
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
          ),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
