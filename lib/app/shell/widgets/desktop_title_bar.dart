import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/app/shell/app_window.dart';
import 'package:saydaliati/app/shell/widgets/exchange_rate_header.dart';
import 'package:saydaliati/app/shell/widgets/window_controls.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/offline/sync/sync_service.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/sales/presentation/pages/pending_invoices_page.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:window_manager/window_manager.dart';

/// Custom 40-px title bar for the desktop shell.
///
/// Layout (LTR, Windows-standard):
///   LEFT: Drag area                   RIGHT: Exchange rate | Sync badge |
///                                            Window controls
///
/// The title bar lives in [Directionality.ltr] so window controls stay in the
/// top-right corner regardless of the app's RTL locale.
class DesktopTitleBar extends ConsumerStatefulWidget {
  const DesktopTitleBar({
    required this.sidebarExpanded,
    super.key,
  });

  final bool sidebarExpanded;

  @override
  ConsumerState<DesktopTitleBar> createState() => _DesktopTitleBarState();
}

class _DesktopTitleBarState extends ConsumerState<DesktopTitleBar> {
  /// تأكيدٌ قبل الإغلاق — فاتورةٌ نصف مكتوبة تضيع بنقرةٍ واحدة بلا سؤال.
  Future<void> _close() async {
    final shouldExit = await showConfirmationDialog(
      context,
      title: AppStrings.exitTitle,
      message: AppStrings.exitMessage,
      confirmLabel: AppStrings.exit,
      icon: Icons.logout_outlined,
    );
    if (shouldExit) {
      appWindow?.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pending =
        ref.watch(pendingOperationsCountProvider).value ?? 0;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        height: AppDesktopSizes.titleBarHeight,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            bottom: BorderSide(
              color: theme.extension<AppSemanticColors>()!.border,
            ),
          ),
        ),
        child: Row(
          children: [
            // Draggable area fills the available space (search field removed).
            // ليس const: مُترجِم Flutter 3.47 يرفض `const DragToMoveArea`
            // («A const constructor can't have a body») رغم سلامة المحلّل.
            // ignore: prefer_const_constructors
            Expanded(
              child: kIsWeb
                  ? const SizedBox.expand()
                  // ignore: prefer_const_constructors
                  : DragToMoveArea(child: const SizedBox.expand()),
            ),

            const _TrialBadge(),
            const ExchangeRateHeader(),
            const SizedBox(width: AppSpacing.xs),

            // عدّاد ما ينتظر الترحيل — ظاهرٌ على كل الشاشات (نقطة البيع
            // تُخفي الشريط الجانبي، فالهيدر هو موضعه الوحيد الذي يُرى دوماً).
            //
            // النقر **يعرض** الفواتير لا يُرحّلها فوراً: الرقم وحده يقول «ثمّة
            // ثلاث»، ولا يقول أيّها ولا لماذا تأخّرت — ومَن يرى عدّاداً عالقاً
            // يحتاج أن ينظر في الصفّ قبل أن يضغط إعادة الإرسال. والترحيل
            // بزرّه داخل الصفحة.
            if (pending > 0)
              Tooltip(
                message: AppStrings.pendingOperations,
                child: IconButton(
                  iconSize: AppSizes.iconSm,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PendingInvoicesPage(),
                    ),
                  ),
                  icon: Badge(
                    label: Text('$pending'),
                    child: const Icon(Icons.cloud_upload_outlined),
                  ),
                ),
              ),

            // Window controls — always LTR, top-right corner
            WindowControls(onClose: _close),
          ],
        ),
      ),
    );
  }
}

/// «نسخة تجريبية · يبقى ٥ أيام» — ظاهرةٌ على كل الشاشات ما دامت تجربةُ برنامج
/// ويندوز جارية، فلا يفاجأ الصيدلي بانتهائها. وضغطتُها تفتح الباقات.
class _TrialBadge extends ConsumerStatefulWidget {
  const _TrialBadge();

  @override
  ConsumerState<_TrialBadge> createState() => _TrialBadgeState();
}

class _TrialBadgeState extends ConsumerState<_TrialBadge> {
  /// المتبقّي يتغيّر بمرور الوقت لا بتغيّر مزوِّد: يُعاد الرسمُ كل دقيقة.
  late final Timer _tick = Timer.periodic(
    const Duration(minutes: 1),
    (_) {
      if (mounted) setState(() {});
    },
  );

  @override
  void initState() {
    super.initState();
    _tick; // يبدأ المؤقّت.
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final end = ref.watch(windowsTrialEndsOnProvider);
    if (end == null) return const SizedBox.shrink();
    final left = end.difference(DateTime.now());
    if (left <= Duration.zero) return const SizedBox.shrink();

    final theme = Theme.of(context);
    // آخرُ يومين بلون التحذير: الأسبوعُ يوشك أن ينتهي.
    final urgent = left.inHours < 48;
    final color =
        urgent ? theme.colorScheme.error : theme.colorScheme.tertiary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Tooltip(
        message: SubscriptionStrings.trialHint,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => openPlans(context),
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.hourglass_bottom_rounded, size: 14, color: color),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '${SubscriptionStrings.trialVersion} · '
                    '${SubscriptionStrings.trialLeft(left)}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
