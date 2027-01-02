import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/stocks/domain/stock_adjustment.dart';
import 'package:saydaliati/features/stocks/stock_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/inputs/app_date_picker.dart';
import 'package:saydaliati/shared/widgets/inputs/app_text_field.dart';

/// حوار تسوية جرد — يضبط كميةَ دفعةٍ أو أكثر إلى العدد الفعليّ.
///
/// **التسويةُ تُجرى على دفعاتٍ لا على دواء.** يُفتح الحوارُ على الدفعة التي
/// نُقرت، وتاريخُ صلاحيتها **قابلٌ للتغيير**، ويُضاف تحته ما شئتَ من دفعاتٍ
/// أخرى — لكلّ واحدةٍ كميتُها وتاريخُها. فجردٌ يجد ثلاث علبٍ بصلاحية ٢٠٢٧/٥
/// وعلبتين بـ٢٠٢٨/١ يُسجَّل كما وُجد، لا رقماً واحداً يُلصَق بتاريخٍ واحد.
///
/// وكلُّ سطرٍ يُصدِر فاتورتَه الحقيقية بالخادم (شراءٌ عند الزيادة، بيعٌ عند
/// النقص) كأيّ فاتورةٍ عادية — فيُعرض ما سيحدث سطراً سطراً قبل التأكيد.
Future<bool> showAdjustStockDialog(
  BuildContext context, {
  required String medicineId,
  required String medicineName,
  required String warehouseId,
  required String warehouseName,
  required DateTime? expiryDate,
  required double currentQuantity,
  List<({DateTime? expiry, double quantity})>? batches,
  Future<String?> Function(List<({DateTime? expiry, double quantity})>)?
      onCreateBatches,
}) async {
  final done = await showDialog<bool>(
    context: context,
    builder: (_) => _AdjustStockDialog(
      medicineId: medicineId,
      medicineName: medicineName,
      warehouseId: warehouseId,
      warehouseName: warehouseName,
      expiryDate: expiryDate,
      currentQuantity: currentQuantity,
      batches: batches,
      onCreateBatches: onCreateBatches,
    ),
  );
  return done ?? false;
}

class _AdjustStockDialog extends ConsumerStatefulWidget {
  const _AdjustStockDialog({
    required this.medicineId,
    required this.medicineName,
    required this.warehouseId,
    required this.warehouseName,
    required this.expiryDate,
    required this.currentQuantity,
    this.batches,
    this.onCreateBatches,
  });

  /// إنشاءُ دفعاتٍ جديدة (صلاحيةٌ لا وجودَ لها بعد) — يُرجع رسالةَ خطأٍ أو
  /// `null` عند النجاح.
  ///
  /// **التسويةُ تضبط الموجود ولا تُنشئ.** الخادمُ يردّ «لا توجد دفعة مطابقة
  /// للتسوية» على تاريخٍ ليس في المخزون، وهو محقّ: الضبطُ يفترض دفعةً قائمة.
  /// والصوابُ لِما وُجد على الرفّ ولا سجلَّ له أن يُقيَّد **فاتورةَ أول
  /// مدّة** — فيدخل المخزونَ بقيده المحاسبيّ كما يدخل أيُّ شراء.
  final Future<String?> Function(
    List<({DateTime? expiry, double quantity})> batches,
  )? onCreateBatches;

  /// دفعاتُ الدواء المعروفةُ كلُّها — يُفتح الحوارُ عليها جميعاً بدل دفعةٍ
  /// واحدة. يُمرَّرها مَن يعرفها (كرتُ نقطة البيع يرى دفعاتِ الدواء كلَّها)،
  /// وتُترك فارغةً لمن فتح على دفعةٍ بعينها (سطرُ تقرير المخزون).
  final List<({DateTime? expiry, double quantity})>? batches;

  final String medicineId;
  final String medicineName;
  final String warehouseId;
  final String warehouseName;
  final DateTime? expiryDate;
  final double currentQuantity;

  @override
  ConsumerState<_AdjustStockDialog> createState() => _AdjustStockDialogState();
}

/// سطرٌ في الحوار: كميةٌ وتاريخُ صلاحيتها.
class _BatchDraft {
  _BatchDraft({
    required this.quantity,
    this.expiry,
    this.known,
    this.removed = false,
  });

  /// سطرٌ لا يظهر في الحوار: دفعةٌ معروفة حذفها المستخدم ⇒ تُضبط إلى صفر.
  final bool removed;

  // ملاحظة: [known] تُعاد تسويتها في [_pending] بمطابقة التاريخ الحالي على
  // دفعات الخادم المعروفة — فتغييرُ تاريخ سطرٍ «معروف» يحوّله تلقائياً إلى
  // إنشاءٍ إن لم يطابق دفعةً قائمة، والعكس.

  final TextEditingController quantity;
  DateTime? expiry;

  /// الكميةُ المعروفة لهذه الدفعة قبل التسوية — تُعرف للدفعة المفتوحة وحدها،
  /// وتُجهَل لكلّ تاريخٍ يُضاف بعدها (الخادم هو من يحسب فرقَها).
  double? known;

  void dispose() => quantity.dispose();
}

class _AdjustStockDialogState extends ConsumerState<_AdjustStockDialog> {
  late final List<_BatchDraft> _batches = _seed();

  /// سطرٌ لكلّ دفعةٍ معروفة، أو سطرٌ واحدٌ للدفعة المفتوح عليها الحوار.
  ///
  /// والترتيبُ بالصلاحية: الأقربُ انتهاءً أوّلاً — هو ما يُعَدّ أوّلاً على
  /// الرفّ، وما بلا تاريخٍ في الآخر.
  List<_BatchDraft> _seed() {
    final batches = widget.batches;
    if (batches != null && batches.isEmpty) {
      // قائمةُ دفعاتٍ وصلت **فارغة**: لا شيءَ عند الخادم يُضبط — السطرُ
      // الأول إنشاءٌ من البداية (كان يُبذر «معروفاً» بكمية صفر، فيذهب
      // ضبطاً إلى الخادم ويرتدّ «لا توجد دفعة مطابقة للتسوية»).
      return [_BatchDraft(quantity: TextEditingController(text: '0'))];
    }
    if (batches == null) {
      return [
        _BatchDraft(
          quantity: TextEditingController(
            text: Formatters.number(widget.currentQuantity),
          ),
          expiry: widget.expiryDate,
          known: widget.currentQuantity,
        ),
      ];
    }
    final sorted = _mergedByDate(batches)..sort((a, b) {
      if (a.expiry == null) return b.expiry == null ? 0 : 1;
      if (b.expiry == null) return -1;
      return a.expiry!.compareTo(b.expiry!);
    });
    return [
      for (final b in sorted)
        _BatchDraft(
          quantity: TextEditingController(text: Formatters.number(b.quantity)),
          expiry: b.expiry,
          known: b.quantity,
        ),
    ];
  }

  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  /// دفعاتٌ معروفة حذفها المستخدم من الحوار، تُبنى عند كل إرسال — تُحرَّر
  /// متحكّماتها هنا لا تُترك.
  final _removalDrafts = <_BatchDraft>[];

  @override
  void dispose() {
    for (final b in _batches) {
      b.dispose();
    }
    for (final b in _removalDrafts) {
      b.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  static double? _parse(String raw) {
    final v = double.tryParse(raw.trim().replaceAll(',', ''));
    if (v == null || v < 0) return null;
    return v;
  }

  /// مفتاحُ الدفعة: التاريخُ الكامل — الدفعاتُ صارت قد تحمل يوماً بعينه
  /// (المنتقي الجديد)، فدفعتا 15/05 و31/05 دفعتان حقيقيتان لا واحدة.
  static String _key(DateTime? d) => d == null
      ? ''
      : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// دفعاتُ التاريخ الواحد مجموعةً في سطرٍ واحد، بترتيب أوّل ظهور.
  ///
  /// دواءٌ استُلم مرّتين بالصلاحية نفسها له صفّان عند الخادم، والخادمُ يسوّي
  /// التاريخَ لا الصفّ (يجمع كلَّ ما طابقه). فعرضُهما سطرين كان يفتح الحوارَ
  /// على «تاريخ صلاحية مكرَّر» قبل أن يلمس المستخدمُ شيئاً.
  static List<({DateTime? expiry, double quantity})> _mergedByDate(
    List<({DateTime? expiry, double quantity})> batches,
  ) {
    final byKey = <String, ({DateTime? expiry, double quantity})>{};
    for (final b in batches) {
      final merged = byKey[_key(b.expiry)];
      byKey[_key(b.expiry)] = (
        expiry: merged?.expiry ?? b.expiry,
        quantity: (merged?.quantity ?? 0) + b.quantity,
      );
    }
    return byKey.values.toList();
  }

  /// دفعاتُ الخادم المعروفة كما فُتح عليها الحوار — مجموعةً بالتاريخ.
  late final List<({DateTime? expiry, double quantity})> _knownBatches =
      _mergedByDate(
    widget.batches ??
        // فُتح الحوار على دفعةٍ بعينها من شاشة المخزون: هي وحدها المعروفة.
        [(expiry: widget.expiryDate, quantity: widget.currentQuantity)],
  );

  /// دفعاتُ الخادم المعروفة بمفاتيح تواريخها — مرجعُ التصنيف وقتَ الإرسال.
  late final Map<String, double> _knownByKey = {
    for (final b in _knownBatches) _key(b.expiry): b.quantity,
  };

  /// يدمج الأسطرَ ذاتَ التاريخ الواحد في أوّلها: كميتُه مجموعُها، والبقيةُ
  /// تُحذف. يُستدعى حين يُغيَّر تاريخُ سطرٍ إلى تاريخِ سطرٍ آخر، وقبل الإرسال —
  /// فلا يُطلب من المستخدم أن يجمع بيده ما يُجمع من تلقائه.
  ///
  /// سطرٌ كميتُه غيرُ مقروءة لا يُدمج: يُترك ليُقال خطؤه.
  void _mergeDuplicates() {
    final firstByKey = <String, _BatchDraft>{};
    final dropped = <_BatchDraft>[];
    for (final b in _batches) {
      final first = firstByKey[_key(b.expiry)];
      if (first == null) {
        firstByKey[_key(b.expiry)] = b;
        continue;
      }
      final a = _parse(first.quantity.text);
      final q = _parse(b.quantity.text);
      if (a == null || q == null) continue;
      first.quantity.text = Formatters.number(a + q);
      dropped.add(b);
    }
    if (dropped.isEmpty) return;
    _batches.removeWhere(dropped.contains);
    for (final b in dropped) {
      b.dispose();
    }
  }

  void _add() {
    setState(() {
      _error = null;
      _batches.add(_BatchDraft(quantity: TextEditingController(text: '0')));
    });
  }

  void _remove(int index) {
    setState(() {
      _error = null;
      _batches.removeAt(index).dispose();
    });
  }

  /// ما سيُرسَل فعلاً: أسطرٌ صالحةٌ تُغيّر شيئاً. يُرجع `null` مع ضبط [_error]
  /// حين لا يصحّ الإرسال.
  List<_BatchDraft>? _pending() {
    final seen = <String>{};
    final pending = <_BatchDraft>[];

    for (final b in _batches) {
      final qty = _parse(b.quantity.text);
      if (qty == null) {
        _error = 'أدخل كميةً صحيحة (صفر أو أكبر) في كلّ سطر';
        return null;
      }
      // المكرَّرُ دُمج قبل الوصول هنا ([_mergeDuplicates])؛ يبقى ما تعذّر دمجُه.
      if (!seen.add(_key(b.expiry))) {
        _error = 'تاريخُ صلاحيةٍ مكرَّر — صحّح كميةَ أحد السطرين ليُدمجا';
        return null;
      }
      // التصنيفُ بمطابقة التاريخ على دفعات الخادم لا بما بُذر عند الفتح:
      // سطرٌ عدّل المستخدمُ تاريخَه إلى تاريخٍ لا دفعةَ له صار إنشاءً،
      // وإلى تاريخِ دفعةٍ قائمة صار ضبطاً لها — صحيحٌ لكل الحالات.
      b.known = _knownByKey[_key(b.expiry)];
      // دفعةٌ جديدةٌ بصفر لا شيء فيها يُنشأ؛ والقائمةُ بكميتها نفسِها كذلك.
      if (b.known == null && qty == 0) continue;
      if (b.known != null && qty == b.known) continue;
      pending.add(b);
    }

    // **حذفُ سطرِ دفعةٍ معروفة = ضبطُها إلى صفر.** كان الحذف يُسقطها من
    // القائمة فلا تُعدّ تغييراً: صنفٌ بدفعتين بتاريخين، تُحذف إحداهما،
    // فيقول الحوار «لا شيء تغيّر» — والمستخدم أراد إخراجها من المخزون.
    for (final b in _removalDrafts) {
      b.dispose();
    }
    _removalDrafts.clear();
    for (final k in _knownBatches) {
      if (k.quantity <= 0 || seen.contains(_key(k.expiry))) continue;
      final removal = _BatchDraft(
        quantity: TextEditingController(text: '0'),
        expiry: k.expiry,
        known: k.quantity,
        removed: true,
      );
      _removalDrafts.add(removal);
      pending.add(removal);
    }

    if (pending.isEmpty) {
      _error = 'لا شيء تغيّر — لا داعي للتسوية';
      return null;
    }
    return pending;
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _error = null;
      _mergeDuplicates();
    });
    final pending = _pending();
    if (pending == null) {
      setState(() {});
      return;
    }

    final confirmed = await showConfirmationDialog(
      context,
      title: 'تأكيد التسوية',
      message: [
        'ستُضبط كميةُ كلّ دفعةٍ إلى الرقم المكتوب، والفرقُ يُصدِر فاتورةً '
            'حقيقية (شراءً عند الزيادة، بيعاً عند النقص):',
        '',
        for (final b in pending) '• ${_lineLabel(b)}',
      ].join('\n'),
      confirmLabel: 'إصدار الفواتير',
      icon: Icons.fact_check_outlined,
    );
    if (!confirmed || !mounted) return;

    setState(() => _saving = true);

    // ما نجح يُحذف من القائمة فور نجاحه: فشلٌ في منتصف الطريق كان يُبقي
    // كلَّ الأسطر — ومنها ما نُفِّذ فعلاً — فإعادةُ المحاولة تعيد إنشاء
    // دفعات «أول المدة» الجديدة مرةً ثانية (الإنشاءُ جمعيٌّ لا ضبطيّ،
    // فتكراره ازدواجُ مخزونٍ حقيقي). ضبطُ الكمية إلى هدفٍ متكرّرُ
    // التطبيق بطبيعته، أمّا الإنشاء فلا — فيُحمى بالحذف الفوري.
    final done = <_BatchDraft>{};
    var issued = 0;
    var moved = 0.0;

    void dropDone() {
      if (done.isEmpty) return;
      setState(() => _batches.removeWhere(done.contains));
      // سطورُ الحذف المُنفَّذة تُحرَّر هنا — تُخرَج من قائمتها فلا تُحرَّر مرّتين.
      _removalDrafts.removeWhere(done.contains);
      for (final b in done) {
        b.dispose();
      }
      done.clear();
    }

    try {
      final adjust = ref.read(adjustStockProvider);
      final note = _note.text.trim();

      // **دفعةٌ لا وجودَ لها تُقيَّد ولا تُسوَّى.** الضبطُ يفترض دفعةً قائمة،
      // فإرسالُه على تاريخٍ جديد يردّ «لا توجد دفعة مطابقة للتسوية».
      final freshDrafts = [
        for (final b in pending)
          if (b.known == null) b,
      ];
      if (freshDrafts.isNotEmpty) {
        final creator = widget.onCreateBatches;
        if (creator == null) {
          throw StateError(
            'دفعةٌ جديدة لا تُسوَّى — أدخلها من «أول المدة».',
          );
        }
        final fresh = [
          for (final b in freshDrafts)
            (expiry: b.expiry, quantity: _parse(b.quantity.text)!),
        ];
        final error = await creator(fresh);
        if (error != null) throw StateError(error);
        issued += fresh.length;
        moved += fresh.fold<double>(0, (t, b) => t + b.quantity);
        done.addAll(freshDrafts);
      }

      // سطراً سطراً لا دفعةً واحدة: لكلّ دفعةٍ فاتورتُها عند الخادم، وفشلُ
      // الثانية لا يُلغي الأولى — فيُقال ما تمّ ويُحذف من القائمة، ويبقى
      // ما فشل وما لم يبدأ لإعادة المحاولة.
      for (final b in pending) {
        if (b.known == null) continue;
        final result = await adjust(AdjustStockInput(
          medicineId: widget.medicineId,
          warehouseId: widget.warehouseId,
          expiryDate: b.expiry,
          newQuantity: _parse(b.quantity.text)!,
          note: note.isEmpty ? null : note,
        ));
        if (result.delta != 0) issued++;
        moved += result.delta.abs();
        done.add(b);
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
      AppSnackbar.success(
        context,
        issued == 0
            ? 'لم يتغيّر شيء'
            : '${arabicAdjustments(issued)} بمجموع '
                '${Formatters.number(moved)} وحدة',
      );
    } catch (error) {
      if (!mounted) return;
      final doneCount = done.length;
      dropDone();
      setState(() {
        _saving = false;
        if (doneCount > 0) {
          _error =
              'نجح $doneCount من ${pending.length} وحُذف من القائمة — '
              'أصلح العلّة وأعد المحاولة للباقي';
        }
      });
      showFailureSnackbar(context, error);
    }
  }

  String _lineLabel(_BatchDraft b) {
    final qty = _parse(b.quantity.text) ?? 0;
    final date = b.expiry == null
        ? 'بلا تاريخ صلاحية'
        : 'صلاحية ${Formatters.expiry(b.expiry!)}';
    if (b.known == null) {
      return '$date: دفعةٌ جديدة ← ${Formatters.number(qty)} (قيدُ أول مدّة)';
    }
    if (b.removed) {
      return '$date: حذف الدفعة — ${Formatters.number(b.known!)} ← 0 '
          '(−${Formatters.number(b.known!)})';
    }
    final delta = qty - b.known!;
    final sign = delta > 0 ? '+' : '−';
    return '$date: ${Formatters.number(b.known!)} ← '
        '${Formatters.number(qty)} ($sign${Formatters.number(delta.abs())})';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.fact_check_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(
            child: Text(
              'تسوية جرد',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BatchSummary(
                medicineName: widget.medicineName,
                warehouseName: widget.warehouseName,
                expiryDate: widget.expiryDate,
                currentQuantity: widget.currentQuantity,
              ),
              const SizedBox(height: AppSpacing.md),
              for (var i = 0; i < _batches.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                _BatchRow(
                  draft: _batches[i],
                  enabled: !_saving,
                  // سطرٌ وحيد لا يُحذف: الحوارُ بلا أسطرٍ لا معنى له.
                  onRemove: _batches.length > 1 && !_saving
                      ? () => _remove(i)
                      : null,
                  onChanged: () => setState(() => _error = null),
                  // تاريخٌ صار تاريخَ سطرٍ آخر: يُدمجان فوراً في سطرٍ واحد.
                  onDateChanged: () => setState(() {
                    _error = null;
                    _mergeDuplicates();
                  }),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _saving ? null : _add,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('إضافة دفعة بتاريخ آخر'),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    _error!,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.error),
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: _note, label: AppStrings.notes),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('تسوية'),
        ),
      ],
    );
  }
}

/// «سُجّلت تسويةٌ» / «تسويتان» / «٣ تسويات» — التمييزُ العربيّ على حاله.
///
/// كانت «صدرت فاتورة…»: الخادم كان يولّد للتسوية فاتورةَ بيعٍ/شراءٍ نقدية
/// (عيب ب6 — نقدٌ وإيرادٌ وهميان)، وصار يرحّل قيدَ تسويةٍ مخصّصاً وحركات
/// StockAdjustment — فالرسالة تسمّي ما يحدث فعلاً.
String arabicAdjustments(int n) {
  if (n == 1) return 'سُجّلت تسوية واحدة';
  if (n == 2) return 'سُجّلت تسويتان';
  if (n <= 10) return 'سُجّلت $n تسويات';
  return 'سُجّلت $n تسوية';
}

/// سطرُ دفعة: كميةٌ بزرّي زيادةٍ ونقصان، وتاريخُ صلاحيةٍ اختياريّ.
class _BatchRow extends StatelessWidget {
  const _BatchRow({
    required this.draft,
    required this.enabled,
    required this.onChanged,
    required this.onDateChanged,
    this.onRemove,
  });

  final _BatchDraft draft;
  final bool enabled;
  final VoidCallback onChanged;

  /// تغيّر التاريخُ — غيرُ [onChanged] لأنّه وحده ما قد يُنشئ تكراراً يُدمج.
  final VoidCallback onDateChanged;
  final VoidCallback? onRemove;

  void _step(int by) {
    final current =
        double.tryParse(draft.quantity.text.trim().replaceAll(',', '')) ?? 0;
    final next = current + by;
    draft.quantity.text = Formatters.number(next < 0 ? 0 : next);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        IconButton.filledTonal(
          icon: const Icon(Icons.remove),
          iconSize: AppSizes.iconSm,
          onPressed: enabled ? () => _step(-1) : null,
        ),
        SizedBox(
          width: 90,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: TextField(
              controller: draft.quantity,
              enabled: enabled,
              textAlign: TextAlign.center,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => onChanged(),
            ),
          ),
        ),
        IconButton.filledTonal(
          icon: const Icon(Icons.add),
          iconSize: AppSizes.iconSm,
          onPressed: enabled ? () => _step(1) : null,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: AppDatePicker.expiry(
            value: draft.expiry,
            label: 'تاريخ الصلاحية (اختياري)',
            hint: 'بلا تاريخ',
            enabled: enabled,
            onChanged: (value) {
              draft.expiry = value;
              onDateChanged();
            },
            onCleared: () {
              draft.expiry = null;
              onDateChanged();
            },
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close),
          iconSize: AppSizes.iconSm,
          tooltip: 'حذف السطر',
          color: theme.colorScheme.error,
          onPressed: onRemove,
        ),
      ],
    );
  }
}

class _BatchSummary extends StatelessWidget {
  const _BatchSummary({
    required this.medicineName,
    required this.warehouseName,
    required this.expiryDate,
    required this.currentQuantity,
  });

  final String medicineName;
  final String warehouseName;
  final DateTime? expiryDate;
  final double currentQuantity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: AppRadius.brSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            medicineName,
            style:
                theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            [
              warehouseName,
              expiryDate != null
                  ? 'صلاحية ${Formatters.expiry(expiryDate!)}'
                  : AppStrings.notSet,
            ].where((s) => s.isNotEmpty).join(' · '),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            'الكمية الحالية: ${Formatters.number(currentQuantity)}',
            style:
                theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
