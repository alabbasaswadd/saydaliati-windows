import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:saydaliati/app/router/app_routes.dart';
import 'package:saydaliati/app/shell/tabs/tabs_controller.dart';
import 'package:saydaliati/app/shell/widgets/exchange_rate_header.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/offline/connectivity/connectivity_service.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/customers/domain/entities/customer.dart';
import 'package:saydaliati/features/customers/presentation/widgets/customer_picker_field.dart';
import 'package:saydaliati/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:saydaliati/features/pos/pos_providers.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';
import 'package:saydaliati/features/pos/presentation/widgets/pos_currency_switch.dart';
import 'package:saydaliati/features/reports/domain/report_period.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:window_manager/window_manager.dart';

/// شريط أدوات **الشاشة** — ما لا يخصّ فاتورةً بعينها.
///
/// فُصل عن شريط الفاتورة حين صارت الفواتير عدّة: القائمة والتحديث والاستيراد
/// وحالة الاتصال واحدةٌ مهما تعدّدت الألسنة، وتكرارُها فوق كل فاتورة كان
/// يُوهم أن تحديثاً هنا لا يَمَسّ فاتورةً هناك.
class PosToolbar extends ConsumerWidget {
  const PosToolbar({
    required this.onImportFromCatalog,
    required this.onRefresh,
    required this.refreshing,
    super.key,
  });

  /// يفتح منتقي الكاتلوغ العام لاستيراد دواءٍ ليس في المخزون بعد.
  final VoidCallback onImportFromCatalog;

  /// يُعيد قراءة الأدوية والمخزون والشركات.
  final VoidCallback onRefresh;

  /// جارٍ التحديث — يُستبدل الزرّ بمؤشّر دوّار.
  final bool refreshing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = context.pos;
    final online = ref.watch(onlineStatusProvider).value ?? true;
    final sidebarOpen = ref.watch(posSidebarVisibleProvider);

    return Container(
      height: AppPosSizes.toolbarHeight,
      decoration: BoxDecoration(
        color: pos.invoiceSurface,
        border: Border(bottom: pos.hairlineSide),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      // الشريط يتكيّف مع عرضه لا بمقاساتٍ ثابتة: كلّ ما فيه يبقى، لكن زرّ
      // الاستيراد يصير أيقونةً حين يضيق المكان، وسعرُ الصرف يتصاغر ثم
      // يختفي قبل أن يدفع الأزرار خارج الشاشة.
      child: LayoutBuilder(
        builder: (context, box) =>
            _row(context, ref, box.maxWidth, online, sidebarOpen),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    WidgetRef ref,
    double width,
    bool online,
    bool sidebarOpen,
  ) {
    final pos = context.pos;
    // الاستيراد بنصّه يحتاج نحو ثلث الشريط في نافذةٍ متوسطة؛ فإن ضاق
    // الشريط عن ثلاثة أضعاف ذلك صار أيقونة.
    final compactImport = width < 620;
    // أضيق من ذلك: الاستيراد والإعدادات تنتقلان إلى قائمة «المزيد»، فيبقى
    // في الشريط ما يُضغَط في كل بيعة.
    final tight = width < 420;
    return Row(
      children: [
        IconButton(
          icon: Icon(sidebarOpen ? Icons.menu_open : Icons.menu),
          // أيقونات الشريط رصاصيّةٌ لا سوداء: الشريط إطارٌ لا محتوى، والأسودُ
          // فيه يُنافس اسم الدواء على الكرت وهو ما يُقصَد بالنظر.
          color: pos.textMuted,
          tooltip: sidebarOpen ? 'إخفاء القائمة' : 'إظهار القائمة',
          onPressed: ref.read(posSidebarVisibleProvider.notifier).toggle,
        ),
        AppSpacing.hSm,
        // الشارة تتصاغر عند الضيق بدل أن تدفع ما بعدها.
        const Flexible(
          child: FittedBox(fit: BoxFit.scaleDown, child: _InvoiceCountBadge()),
        ),
        AppSpacing.hSm,
        // مخرجٌ من انتظارٍ لا نهاية له: أول إقلاعٍ يُنزّل الكاتلوغ والمخزون،
        // وإن تأخّر طلبٌ أو فشل صامتاً بقيت الشبكة فارغة بلا ما يُحرّكها.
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
        AppSpacing.hSm,
        // الاستيراد في الشريط لا في قائمةٍ فرعية: الصيدلي يحتاجه وهو واقفٌ
        // أمام زبون يحمل علبةً ليست في مخزونه — لحظةٌ لا تحتمل بحثاً عن زرّ.
        if (tight)
          const SizedBox.shrink()
        else if (compactImport)
          IconButton(
            onPressed: onImportFromCatalog,
            tooltip: 'استيراد من الكاتلوغ',
            icon: const Icon(Icons.library_books_outlined),
            iconSize: AppSizes.iconMd,
            color: pos.primary,
          )
        else
          Flexible(
            child: SizedBox(
              height: AppSizes.buttonHeightSm,
              child: OutlinedButton.icon(
                onPressed: onImportFromCatalog,
                icon: const Icon(
                  Icons.library_books_outlined,
                  size: AppSizes.iconSm,
                ),
                label: const Text(
                  'استيراد من الكاتلوغ',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                // الزرّ الوحيد الملوّن في الشريط: هو الفعل الذي يُقصَد منه،
                // وبقيّةُ ما فيه أيقوناتٌ رصاصية.
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: pos.primary,
                  side: BorderSide(color: pos.primary.withValues(alpha: 0.45)),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.brSm,
                  ),
                  textStyle: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ),
          ),
        // سعر الصرف يأخذ ما تبقّى: يتصاغر ليتّسع، ويُخفى إن لم يبقَ له ما
        // يُقرأ فيه — والأزرار على طرفه لا تُدفَع أبداً.
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth < 72
                ? const SizedBox.shrink()
                : const Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ExchangeRateHeader(),
                    ),
                  ),
          ),
        ),
        _ConnectionDot(online: online),
        const _FullscreenButton(),
        if (tight)
          PopupMenuButton<String>(
            tooltip: 'المزيد',
            icon: Icon(Icons.more_vert, color: pos.textMuted),
            onSelected: (v) => v == 'import'
                ? onImportFromCatalog()
                : context.go(AppRoutes.settings),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'import',
                child: Text('استيراد من الكاتلوغ'),
              ),
              PopupMenuItem(
                value: 'settings',
                child: Text(AppStrings.settings),
              ),
            ],
          )
        else
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            color: pos.textMuted,
            tooltip: AppStrings.settings,
            onPressed: () => context.go(AppRoutes.settings),
          ),
      ],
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

/// عدد فواتير اليوم — ونافذةٌ إليها.
///
/// الرقم وحده يقول «سبع» ولا يقول أيُّها: مَن رآه مرتفعاً أو منخفضاً عمّا
/// يتوقّع يريد أن ينظر فيها، لا أن يبحث عن الشاشة في القائمة.
///
/// يُفتَح **تابٌّ جديد** لا تُستبدَل الشاشة: الكاشير في منتصف فاتورة، وأخذُه
/// منها لرؤية قائمةٍ ثم إعادتُه يُفقده موضعه. والتابّ يُبقي البيع حيث تركه.
class _InvoiceCountBadge extends ConsumerWidget {
  const _InvoiceCountBadge();

  void _openTodayInvoices(BuildContext context, WidgetRef ref) {
    // الفلترة تُوضَع قبل الانتقال: الصفحة تقرؤها عند ظهورها — انظر
    // [PendingSalesFilter].
    ref.read(pendingSalesFilterProvider.notifier).request(ReportPeriod.today());
    ref.read(openTabsProvider.notifier).openWith(AppRoutes.salesInvoices);
    context.go(AppRoutes.salesInvoices);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final pos = context.pos;
    final count = ref.watch(dashboardProvider).value?.salesInvoicesToday ?? 0;
    return Tooltip(
      message: 'فواتير اليوم — انقر لعرضها',
      child: InkWell(
        borderRadius: AppRadius.brSm,
        onTap: () => _openTodayInvoices(context, ref),
        child: Container(
          height: AppPosSizes.chipHeight,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: pos.primarySoft,
            borderRadius: AppRadius.brSm,
            border: Border.all(color: pos.primary.withValues(alpha: 0.22)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: AppSizes.iconXs,
                color: pos.primaryDeep,
              ),
              AppSpacing.gapXs,
              Text(
                Formatters.integer(count),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: pos.primaryDeep,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// حالة الاتصال — نقطة لا جملة: الحالة الطبيعية (متصل) لا تستحقّ سطراً في
/// شريطٍ يُنظَر إليه آلاف المرّات في اليوم، والانقطاع يكفيه لونٌ وتلميح.
class _ConnectionDot extends StatelessWidget {
  const _ConnectionDot({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final color = online ? pos.priceColor : pos.dangerColor;
    return Tooltip(
      message: online ? 'متّصل بالخادم' : 'غير متّصل — العمل دون اتصال',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Icon(
          online ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
          size: AppSizes.iconSm,
          color: color,
        ),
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

/// ملء الشاشة — يُخفي شريط عنوان النافذة وحدودها.
///
/// صندوقُ صيدليةٍ يعمل طول اليوم على شاشةٍ واحدة: كل بكسلٍ يأخذه إطارُ
/// النافذة هو صفُّ أدويةٍ أقلّ في الشبكة. والخروج بالزرّ نفسه أو بـEsc.
class _FullscreenButton extends ConsumerStatefulWidget {
  const _FullscreenButton();

  @override
  ConsumerState<_FullscreenButton> createState() => _FullscreenButtonState();
}

class _FullscreenButtonState extends ConsumerState<_FullscreenButton> {
  bool _full = false;

  /// الويب لا نافذةَ له يُديرها `window_manager`.
  bool get _supported => !kIsWeb;

  @override
  void initState() {
    super.initState();
    if (_supported) unawaited(_readState());
  }

  Future<void> _readState() async {
    try {
      final value = await windowManager.isFullScreen();
      if (mounted) setState(() => _full = value);
    } catch (_) {
      // نافذةٌ لم تُهيَّأ بعد — تبقى الحالة على افتراضها.
    }
  }

  Future<void> _toggle() async {
    final next = !_full;
    try {
      await windowManager.setFullScreen(next);
      if (!mounted) return;
      setState(() => _full = next);
      // الدخول يُغلق الشريط الجانبي: طالبُ ملء الشاشة يطلب مساحةً للبيع،
      // وعمودٌ بعرض ٢٤٠ يبقى مفتوحاً يُبطل نصفَ ما كسبه.
      //
      // والخروج لا يُعيده: إغلاقُه صار قراراً قائماً بذاته بعد أن رآه
      // المستخدم يُغلَق، وفتحُه من تلقائه يسلبه مساحةً قد لا يريد استعادتها.
      // و«☰» بجانبه متى أرادها.
      if (next) ref.read(posSidebarVisibleProvider.notifier).hide();
    } catch (_) {
      if (mounted) AppSnackbar.error(context, 'تعذّر تبديل ملء الشاشة');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported) return const SizedBox.shrink();
    return IconButton(
      icon: Icon(_full ? Icons.fullscreen_exit : Icons.fullscreen),
      iconSize: AppSizes.iconMd,
      color: context.pos.textMuted,
      tooltip: _full ? 'إنهاء ملء الشاشة' : 'ملء الشاشة',
      onPressed: _toggle,
    );
  }
}
