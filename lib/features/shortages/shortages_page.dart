import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/permissions/permission_codes.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/settings/report_pharmacy_name.dart';
import 'package:saydaliati/features/shortages/shortages.dart';
import 'package:saydaliati/features/shortages/shortages_export.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/buttons/app_refresh_button.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/dialogs/entity_form_dialog.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:trina_grid/trina_grid.dart';

/// حوارُ «أضف إلى النواقص» — يُستدعى من كرت POS (باسم الدواء جاهزاً) أو من
/// صفحة النواقص (اسمٌ حرّ لصنفٍ ليس في أدويتي أصلاً).
Future<void> showAddShortageDialog(
  BuildContext context,
  WidgetRef ref, {
  String? medicineId,
  String? medicineName,
}) async {
  final result = await showEntityFormDialog(
    context,
    title: medicineName == null ? 'إضافة نقص' : 'نقص: $medicineName',
    icon: Icons.playlist_add_outlined,
    fields: [
      if (medicineName == null)
        const EntityField(key: 'name', label: 'اسم الصنف', isRequired: true),
      const EntityField(key: 'qty', label: 'الكمية المطلوبة', initial: '1'),
      const EntityField(key: 'note', label: 'ملاحظة (اختياري)'),
    ],
  );
  if (result == null || !context.mounted) return;

  final name = medicineName ?? (result['name'] ?? '').trim();
  final qty = Formatters.parse(result['qty'] ?? '') ?? 0;
  if (name.isEmpty || qty <= 0) {
    AppSnackbar.error(context, 'أدخل اسماً وكميةً أكبر من صفر');
    return;
  }
  try {
    await ref
        .read(shortageRemoteDataSourceProvider)
        .create(
          medicineId: medicineId,
          medicineName: name,
          quantity: qty,
          note: (result['note'] ?? '').trim(),
        );
    ref.invalidate(shortagesProvider);
    if (context.mounted) {
      AppSnackbar.success(context, 'أُضيف «$name» إلى النواقص');
    }
  } catch (e) {
    if (context.mounted) showFailureSnackbar(context, e);
  }
}

/// نافذةُ كمياتِ وضع «طلب نواقص»: الأصنافُ المحدَّدة من كروت POS صفاً
/// صفاً مع حقل كميةٍ لكلٍّ منها وملاحظةٍ واحدةٍ اختيارية — حفظٌ واحد
/// يدوّنها كلَّها في الدفتر.
Future<bool> showShortageQuantitiesDialog(
  BuildContext context,
  WidgetRef ref,
  List<({String id, String name})> picked,
) async {
  final qtyCtrls = {
    for (final m in picked) m.id: TextEditingController(text: '1'),
  };
  // ملاحظةٌ لكل صنفٍ على حدة — «العبوة الكبيرة» لصنفٍ و«بديل X» لآخر.
  final noteCtrls = {for (final m in picked) m.id: TextEditingController()};

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('طلب نواقص (${picked.length})'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final m in picked)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  m.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              SizedBox(
                                width: 90,
                                child: TextField(
                                  controller: qtyCtrls[m.id],
                                  textAlign: TextAlign.center,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'الكمية',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          TextField(
                            controller: noteCtrls[m.id],
                            decoration: const InputDecoration(
                              labelText: 'ملاحظة (اختياري)',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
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
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('حفظ في الدفتر'),
        ),
      ],
    ),
  );

  var saved = false;
  if (confirmed == true) {
    final ds = ref.read(shortageRemoteDataSourceProvider);
    var okCount = 0;
    for (final m in picked) {
      final qty = Formatters.parse(qtyCtrls[m.id]!.text) ?? 0;
      if (qty <= 0) continue;
      try {
        await ds.create(
          medicineId: m.id,
          medicineName: m.name,
          quantity: qty,
          note: noteCtrls[m.id]!.text.trim(),
        );
        okCount++;
      } catch (_) {
        /* يُقال المجموع أدناه */
      }
    }
    ref.invalidate(shortagesProvider);
    saved = okCount > 0;
    if (context.mounted) {
      if (okCount == picked.length) {
        AppSnackbar.success(context, 'دُوّن $okCount صنفاً في دفتر النواقص');
      } else {
        AppSnackbar.error(
          context,
          'دُوّن $okCount من ${picked.length} — تحقّق من الاتصال للباقي',
        );
      }
    }
  }
  for (final c in qtyCtrls.values) {
    c.dispose();
  }
  for (final c in noteCtrls.values) {
    c.dispose();
  }
  return saved;
}

/// دفترُ النواقص: ما لاحظه الكاشير ناقصاً أثناء البيع — قائمةٌ تُحرَّر
/// وتُصدَّر للمورّد (Excel/PDF) ويُحذف منها ما تأمّن.
class ShortagesPage extends ConsumerStatefulWidget {
  const ShortagesPage({super.key});

  @override
  ConsumerState<ShortagesPage> createState() => _ShortagesPageState();
}

class _ShortagesPageState extends ConsumerState<ShortagesPage> {
  /// صلاحية إخراج الأصناف من الدفتر («تمّ» و«تمّ الكل»).
  ///
  /// التدوينُ والتعديل لكل مَن على الصندوق عمداً — مَن يلاحظ النقص يدوّنه.
  /// أمّا الحذف فيعني «وصلت البضاعة»، وقرارُه لمن يستلم الطلبيات: صلاحيةُ
  /// إنشاء فاتورة مشتريات. والخادم يفرض الشرطَ نفسه على `DELETE`.
  static const _clearPermission = PermissionCodes.purchasesCreate;

  /// يُحدَّث في كل `build` — تقرؤه خلايا الغريد عند رسمها.
  bool _canClear = false;

  static const _fId = 'id';
  static const _fName = 'name';
  static const _fQty = 'qty';
  static const _fNote = 'note';
  static const _fDate = 'date';
  static const _fBy = 'by';
  static const _fActions = 'actions';

  Future<void> _edit(Shortage s) async {
    final result = await showEntityFormDialog(
      context,
      title: 'تعديل: ${s.medicineName}',
      icon: Icons.edit_outlined,
      fields: [
        EntityField(
          key: 'qty',
          label: 'الكمية المطلوبة',
          initial: Formatters.qty(s.quantity),
        ),
        EntityField(key: 'note', label: 'ملاحظة', initial: s.note),
      ],
    );
    if (result == null || !mounted) return;
    final qty = Formatters.parse(result['qty'] ?? '') ?? 0;
    if (qty <= 0) {
      AppSnackbar.error(context, 'أدخل كميةً أكبر من صفر');
      return;
    }
    try {
      await ref
          .read(shortageRemoteDataSourceProvider)
          .update(s.id, quantity: qty, note: (result['note'] ?? '').trim());
      ref.invalidate(shortagesProvider);
      if (mounted) AppSnackbar.success(context, 'حُفظ التعديل');
    } catch (e) {
      if (mounted) showFailureSnackbar(context, e);
    }
  }

  Future<void> _delete(Shortage s) async {
    // «تمّ» لا «حذف»: السطر يغادر الدفتر لأن البضاعة وصلت — والسؤال
    // تأكيدُ وصولٍ بطلب المستخدم، لا تحذيرَ إتلاف.
    final ok = await showConfirmationDialog(
      context,
      title: 'تمّ تأمين الصنف؟',
      message:
          'هل تأكدتَ أنّ «${s.medicineName}» وصل فعلاً؟\n'
          'سيُحذف من دفتر النواقص.',
      confirmLabel: 'نعم، تمّ',
      icon: Icons.check_circle_outline,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(shortageRemoteDataSourceProvider).delete(s.id);
      ref.invalidate(shortagesProvider);
      if (mounted) {
        AppSnackbar.success(context, 'حُذف — تأمّن «${s.medicineName}»');
      }
    } catch (e) {
      if (mounted) showFailureSnackbar(context, e);
    }
  }

  /// «تمّ الكل»: وصلت الطلبيةُ كاملةً — تأكيدٌ واحد يفرّغ الدفتر.
  Future<void> _doneAll(List<Shortage> items) async {
    final ok = await showConfirmationDialog(
      context,
      title: 'تمّ تأمين الكل؟',
      message:
          'هل تأكدتَ أن الأصناف الـ ${items.length} وصلت كلُّها؟\n'
          'سيُفرَّغ دفترُ النواقص بالكامل.',
      confirmLabel: 'نعم، تمّ الكل',
      icon: Icons.done_all,
    );
    if (!ok || !mounted) return;
    final ds = ref.read(shortageRemoteDataSourceProvider);
    var done = 0;
    for (final s in items) {
      try {
        await ds.delete(s.id);
        done++;
      } catch (_) {
        /* يُقال المجموع أدناه */
      }
    }
    ref.invalidate(shortagesProvider);
    if (!mounted) return;
    if (done == items.length) {
      AppSnackbar.success(context, 'تأمّنت القائمة كلها — فُرّغ الدفتر');
    } else {
      AppSnackbar.error(
        context,
        'حُذف $done من ${items.length} — تحقّق من الاتصال للباقي',
      );
    }
  }

  Future<void> _exportPdf(List<Shortage> items) async {
    if (!planAllows(context, PlanKeys.export)) return;
    if (items.isEmpty) {
      AppSnackbar.warning(context, 'القائمة فارغة — لا شيء يُصدَّر');
      return;
    }
    try {
      final path = await shareShortagesPdf(
        items,
        pharmacyName: await ref.read(reportPharmacyNameProvider)(),
      );
      if (mounted) AppSnackbar.success(context, 'حُفظ: $path');
    } catch (e) {
      // نصُّ العلّة بعينه: «حدث خطأ ما» العامّة تُعمي عن سببٍ قابلٍ للإصلاح
      // (مجلدُ تنزيلاتٍ محجوب، عارضُ PDF غائب...).
      if (mounted) AppSnackbar.error(context, failureWithContext('تعذّر التصدير', e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(shortagesProvider);
    final items = async.value ?? const <Shortage>[];
    _canClear = ref.hasPermission(_clearPermission);

    return Scaffold(
      appBar: AppBar(
        title: Text('النواقص${items.isEmpty ? '' : ' (${items.length})'}'),
        actions: [
          IconButton(
            tooltip: 'إضافة نقص (اسم حرّ)',
            icon: const Icon(Icons.playlist_add_outlined),
            onPressed: () => showAddShortageDialog(context, ref),
          ),
          // ظاهرٌ معطَّلٌ لا مخفيّ لمن لا يملك الصلاحية: التلميحُ يقول لماذا
          // — زرٌّ يختفي يُفهَم عطلاً.
          IconButton(
            tooltip: _canClear
                ? 'تمّ الكل — تأمّنت القائمة كلها'
                : 'تفريغ الدفتر يتطلب صلاحية إنشاء المشتريات',
            icon: const Icon(Icons.done_all),
            onPressed: items.isEmpty || !_canClear
                ? null
                : () => _doneAll(items),
          ),
          IconButton(
            tooltip: 'تصدير PDF للمورّد',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => _exportPdf(items),
          ),
          IconButton(
            tooltip: 'تصدير Excel',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () async {
              if (!planAllows(context, PlanKeys.export)) return;
              final path = await exportShortagesExcel(items,
                  pharmacyName: await ref.read(reportPharmacyNameProvider)());
              if (!context.mounted) return;
              if (path == null) {
                AppSnackbar.warning(context, 'القائمة فارغة — لا شيء يُصدَّر');
              } else {
                AppSnackbar.success(context, 'حُفظ: $path');
              }
            },
          ),
          AppRefreshButton(
            onRefresh: () => ref.refresh(shortagesProvider.future),
          ),
        ],
      ),
      body: async.when(
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState.fromError(
          e,
          onRetry: () => ref.invalidate(shortagesProvider),
        ),
        data: (rows) => rows.isEmpty
            ? const EmptyState(
                icon: Icons.fact_check_outlined,
                message:
                    'لا نواقص مدوَّنة — دوِّنها من كرت الدواء في نقطة البيع '
                    'لحظةَ ملاحظتها',
              )
            : Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: AppGrid(
                  key: ValueKey(Object.hash(rows.length, rows.hashCode)),
                  columns: _columns(rows),
                  rows: [for (final s in rows) _row(s)],
                  onRowDoubleTap: (e) {
                    final id = e.row.cells[_fId]?.value?.toString();
                    final s = rows.where((x) => x.id == id).firstOrNull;
                    if (s != null) _edit(s);
                  },
                ),
              ),
      ),
    );
  }

  List<TrinaColumn> _columns(List<Shortage> rows) => [
    appGridTextColumn('', _fId, width: 1, hide: true),
    appGridTextColumn('الصنف', _fName, width: 260),
    appGridNumberColumn('الكمية المطلوبة', _fQty, width: 130),
    appGridTextColumn('ملاحظة', _fNote, width: 220),
    appGridTextColumn('تاريخ التدوين', _fDate, width: 150),
    appGridTextColumn('دوّنه', _fBy, width: 120),
    TrinaColumn(
      title: '',
      field: _fActions,
      type: TrinaColumnType.text(),
      width: 100,
      enableEditingMode: false,
      enableContextMenu: false,
      enableFilterMenuItem: false,
      enableSorting: false,
      renderer: (ctx) {
        final id = ctx.row.cells[_fId]?.value?.toString();
        final s = rows.where((x) => x.id == id).firstOrNull;
        if (s == null) return const SizedBox.shrink();
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 16),
              visualDensity: VisualDensity.compact,
              tooltip: 'تعديل',
              onPressed: () => _edit(s),
            ),
            if (_canClear)
              IconButton(
                icon: const Icon(Icons.check_circle_outline, size: 16),
                visualDensity: VisualDensity.compact,
                tooltip: 'تأمّن — حذف من القائمة',
                color: Theme.of(context).colorScheme.error,
                onPressed: () => _delete(s),
              ),
          ],
        );
      },
    ),
  ];

  TrinaRow<dynamic> _row(Shortage s) => TrinaRow(
    cells: {
      _fId: TrinaCell(value: s.id),
      _fName: TrinaCell(value: s.medicineName),
      _fQty: TrinaCell(value: s.quantity),
      _fNote: TrinaCell(value: s.note),
      _fDate: TrinaCell(value: AppDate.ymdHm(s.createdOn)),
      _fBy: TrinaCell(value: s.createdBy),
    },
  );
}
