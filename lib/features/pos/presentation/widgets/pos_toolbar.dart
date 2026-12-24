import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/customers/domain/entities/customer.dart';
import 'package:saydaliati/features/customers/presentation/widgets/customer_picker_field.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/pos/pos_providers.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_currency_switch.dart';
import 'package:saydaliati/features/shortages/shortages.dart';
import 'package:saydaliati/features/shortages/shortages_page.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';

/// شريط أدوات **الشاشة** — يعبر عرضها كلّه فوق اللوحتين.
///
/// لم يبقَ فيه إلا «☰» والتحديث. وما كان فيه (عدّاد فواتير اليوم، الاستيراد
/// من الكاتلوغ، سعر الصرف، حالة الاتصال، ملء الشاشة، الإعدادات) نُزع: شريطٌ
/// فوق الكتالوج يُنظَر إليه آلاف المرّات في اليوم، وكلّ أيقونةٍ فيه تُزاحم
/// اسم الدواء على النظر وهو ما جاء الكاشير يقرؤه.
///
/// والاثنان الباقيان لا غنى عنهما:
///  * **«☰»** هو المخرج الوحيد من هذه الشاشة. نقطة البيع واجهةُ الإقلاع،
///    و[PosSidebarVisible] يبدأ مُغلقاً، والقشرةُ لا ترسم الشريط الجانبي على
///    هذا المسار إلا به — فنزعُه يحبس فاتحَ التطبيق في شاشةٍ واحدة بلا
///    قائمة. نُزع مرّةً فاختفت القائمة، فعاد.
///  * **التحديث** مخرجٌ من انتظارٍ لا نهاية له: أول إقلاعٍ يُنزّل الكاتلوغ
///    والمخزون، وإن تأخّر طلبٌ أو فشل صامتاً بقيت الشبكة فارغة بلا ما
///    يُحرّكها.
///
/// وثالثٌ يُظهر أزرارَ التسوية على الكروت ويُخفيها — مخفيّةٌ افتراضاً، فلا
/// تزاحم البيعَ إلا حين يُجرَد الرفّ.
class PosToolbar extends ConsumerWidget {
  const PosToolbar({
    required this.onRefresh,
    required this.refreshing,
    super.key,
  });

  /// يُعيد قراءة الأدوية والمخزون والشركات.
  final VoidCallback onRefresh;

  /// جارٍ التحديث — يُستبدل الزرّ بمؤشّر دوّار.
  final bool refreshing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = context.pos;
    final sidebarOpen = ref.watch(posSidebarVisibleProvider);
    final adjustVisible = ref.watch(posAdjustVisibleProvider);

    return Container(
      height: AppPosSizes.toolbarHeight,
      decoration: BoxDecoration(
        color: pos.invoiceSurface,
        border: Border(bottom: pos.hairlineSide),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      alignment: AlignmentDirectional.centerStart,
      // `min` لا `max`: الصفّ يحتضن زرّيه على أوّل الشريط بدل أن يمدّهما
      // على عرض الشاشة كلّه.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // أيقونات الشريط رصاصيّةٌ لا سوداء: الشريط إطارٌ لا محتوى،
          // والأسودُ فيه يُنافس اسم الدواء على الكرت وهو ما يُقصَد بالنظر.
          IconButton(
            icon: Icon(sidebarOpen ? Icons.menu_open : Icons.menu),
            iconSize: AppSizes.iconMd,
            color: pos.textMuted,
            tooltip: sidebarOpen ? 'إخفاء القائمة' : 'إظهار القائمة',
            onPressed: ref.read(posSidebarVisibleProvider.notifier).toggle,
          ),
          if (refreshing)
            // بمقاس الزرّ نفسه: استبدالٌ لا يُزحزح ما حوله، فلا يرتجف الشريط.
            const SizedBox(
              width: kMinInteractiveDimension,
              height: kMinInteractiveDimension,
              child: Center(
                child: SizedBox(
                  width: AppSizes.iconMd,
                  height: AppSizes.iconMd,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh),
              iconSize: AppSizes.iconMd,
              color: pos.textMuted,
              tooltip: 'تحديث الأدوية والمخزون',
              onPressed: onRefresh,
            ),
          // «طلب نواقص» نصاً لا أيقونة (بطلب المستخدم): يبدأ وضعَ تحديد
          // الأصناف من الكروت، ثم «حفظ (N)» يفتح نافذةَ الكميات.
          if (!ref.watch(posShortageModeProvider))
            TextButton.icon(
              onPressed: () =>
                  ref.read(posShortageModeProvider.notifier).start(),
              icon: const Icon(Icons.playlist_add, size: 18),
              label: const Text('طلب نواقص'),
            )
          else ...[
            FilledButton.tonalIcon(
              onPressed: () async {
                final ids = ref.read(posShortageSelectionProvider);
                if (ids.isEmpty) {
                  AppSnackbar.info(context, 'انقر الكروت لتحديد الأصناف أولاً');
                  return;
                }
                final all = ref.read(medicineCatalogProvider).value ?? const [];
                final picked = [
                  for (final m in all)
                    if (ids.contains(m.id)) (id: m.id, name: m.displayName),
                ];
                final saved = await showShortageQuantitiesDialog(
                  context,
                  ref,
                  picked,
                );
                if (saved) {
                  ref.read(posShortageModeProvider.notifier).stop();
                }
              },
              icon: const Icon(Icons.check, size: 18),
              label: Text(
                'حفظ (${ref.watch(posShortageSelectionProvider).length})',
              ),
            ),
            TextButton(
              onPressed: () =>
                  ref.read(posShortageModeProvider.notifier).stop(),
              child: const Text('إلغاء'),
            ),
          ],
          // مفتاحُ أزرار التسوية — يُضاء حين تكون ظاهرة، فتُعرَف حالتُه بلا
          // نظرٍ إلى الكروت.
          IconButton(
            icon: Icon(adjustVisible ? Icons.tune : Icons.tune_outlined),
            iconSize: AppSizes.iconMd,
            color: adjustVisible
                ? Theme.of(context).colorScheme.primary
                : pos.textMuted,
            tooltip: adjustVisible
                ? 'إخفاء أزرار التسوية'
                : 'إظهار أزرار التسوية على الكروت',
            onPressed: ref.read(posAdjustVisibleProvider.notifier).toggle,
          ),
          IconButton(
            icon: const Icon(Icons.playlist_add_check_outlined),
            iconSize: AppSizes.iconMd,
            color: pos.textMuted,
            tooltip: 'دفتر النواقص',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ShortagesPage()),
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط أدوات **فاتورةٍ واحدة** — العميل، عملتها، تحديث سعر الصرف، ومسحها.
///
/// يعيش داخل لسانها لا فوق الشاشة: كلّ ما فيه يُغيّر هذه الفاتورة وحدها،
/// وموضعُه فوقها يجعل ذلك مرئياً بلا شرح.
class PosInvoiceToolbar extends StatelessWidget {
  const PosInvoiceToolbar({
    required this.currencies,
    required this.customers,
    required this.selectedCurrencyId,
    required this.selectedCustomerId,
    required this.onCurrencySelected,
    required this.onCustomerSelected,
    required this.onCustomerCleared,
    required this.onClearInvoice,
    super.key,
  });

  final List<Currency> currencies;
  final List<Customer> customers;
  final String? selectedCurrencyId;
  final String? selectedCustomerId;

  final ValueChanged<Currency> onCurrencySelected;
  final ValueChanged<Customer> onCustomerSelected;
  final VoidCallback onCustomerCleared;

  /// مسح كل أسطر الفاتورة — `null` حين تكون فارغة أصلاً.
  final VoidCallback? onClearInvoice;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;

    return Container(
      height: AppPosSizes.toolbarHeight,
      decoration: BoxDecoration(
        color: pos.invoiceSurface,
        border: Border(bottom: pos.hairlineSide),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      // نسبٌ لا عروضٌ ثابتة: العميل ثلاثة أخماس والعملة خُمسان، فيضيقان
      // معاً مع لوحة الفاتورة بدل أن تأكل العملةُ الثابتة حقلَ العميل.
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: CustomerPickerField(
              compact: true,
              label: AppStrings.customer,
              hint: AppStrings.noCustomer,
              customers: customers,
              selectedId: selectedCustomerId,
              allowClear: true,
              onCleared: onCustomerCleared,
              onSelected: onCustomerSelected,
            ),
          ),
          AppSpacing.hSm,
          Expanded(
            flex: 2,
            // مبدّلٌ بخانات لا حقلٌ منسدل: التبديل بين الليرة والدولار يقع
            // مرّاتٍ في الساعة، وثلاثُ نقراتٍ له كانت تُضرَب في عدد فواتير
            // اليوم. ويبقى الحقلُ المنسدل خلفه حين تكثر العملات — انظر
            // [PosCurrencySwitch].
            child: PosCurrencySwitch(
              // عملة بلا سعر صرف لا يصحّ التحويل إليها، فتُخفى من القائمة.
              currencies: currencies
                  .where((c) => c.isBaseCurrency || c.exchangeRate > 0)
                  .toList(),
              selectedId: selectedCurrencyId,
              onSelected: onCurrencySelected,
            ),
          ),
          // تحديث أسعار الصرف بجانب العميل والعملة: الثلاثة تخصّ هذه الفاتورة،
          // ومَن بدّل عملتها يحتاج سعراً حديثاً في اللحظة نفسها — لا بعد رحلةٍ
          // إلى شاشة العملات.
          const _RateRefreshButton(),
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'مسح الفاتورة',
            color: pos.dangerColor,
            onPressed: onClearInvoice,
          ),
        ],
      ),
    );
  }
}

/// تحديث أسعار الصرف — يُعيد قراءة العملات من الخادم.
///
/// سعرُ الصرف يتبدّل في اليوم مرّاتٍ، والعملاتُ تُقرأ مرّةً عند الإقلاع: مَن
/// غيّره على جهازٍ آخر (أو من شاشة العملات) لا يراه هنا حتى إعادة التشغيل،
/// فيُسعِّر فاتورةً بسعر الأمس بلا أن يدري.
class _RateRefreshButton extends ConsumerStatefulWidget {
  const _RateRefreshButton();

  @override
  ConsumerState<_RateRefreshButton> createState() => _RateRefreshButtonState();
}

class _RateRefreshButtonState extends ConsumerState<_RateRefreshButton> {
  bool _busy = false;

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    ref.invalidate(currenciesProvider);
    var ok = true;
    try {
      await ref.read(currenciesProvider.future);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      AppSnackbar.success(context, 'تم تحديث أسعار الصرف');
    } else {
      AppSnackbar.error(context, 'تعذّر تحديث أسعار الصرف');
    }
  }

  @override
  Widget build(BuildContext context) {
    // بمقاس الزرّ نفسه: استبدالٌ لا يُزحزح ما حوله.
    if (_busy) {
      return const SizedBox(
        width: kMinInteractiveDimension,
        height: kMinInteractiveDimension,
        child: Center(
          child: SizedBox(
            width: AppSizes.iconSm,
            height: AppSizes.iconSm,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    return IconButton(
      icon: const Icon(Icons.currency_exchange),
      iconSize: AppSizes.iconSm,
      color: context.pos.textMuted,
      tooltip: 'تحديث أسعار الصرف',
      onPressed: _refresh,
    );
  }
}
