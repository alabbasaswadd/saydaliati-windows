import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/app/shell/widgets/window_controls.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/errors/failure_mapper.dart';
import 'package:saydaliati/core/session/session_controller.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/features/subscription/windows_access.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:window_manager/window_manager.dart';

/// مكانَ البرنامج كلِّه حين لا تشمل الباقةُ نسخةَ ويندوز. ما سُجّل بلا اتصال
/// يُرفع في الخلفية كالمعتاد، والموجّهُ يفتح البرنامجَ لحظةَ تتغيّر الباقة.
class WindowsLockedPage extends ConsumerStatefulWidget {
  const WindowsLockedPage({super.key});

  @override
  ConsumerState<WindowsLockedPage> createState() => _WindowsLockedPageState();
}

class _WindowsLockedPageState extends ConsumerState<WindowsLockedPage> {
  bool _checking = false;

  Future<void> _recheck() async {
    setState(() => _checking = true);
    try {
      ref.invalidate(currentUserProvider);
      await ref.read(currentUserProvider.future);
      if (mounted && ref.read(windowsLockedProvider)) {
        AppSnackbar.info(context, SubscriptionStrings.stillLocked);
      }
    } on Object catch (e) {
      if (mounted) showFailureSnackbar(context, mapExceptionToFailure(e));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _logout() async {
    final ok = await showConfirmationDialog(
      context,
      title: AppStrings.logout,
      message: AppStrings.logoutConfirm,
      confirmLabel: AppStrings.logout,
      icon: Icons.logout,
      destructive: true,
    );
    if (ok) await ref.read(sessionControllerProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PlanNotice(featureKey: PlanKeys.windows),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: AppSpacing.md,
                        children: [
                          TextButton.icon(
                            onPressed: _checking ? null : _recheck,
                            icon: const Icon(Icons.refresh),
                            label: const Text(SubscriptionStrings.recheck),
                          ),
                          TextButton.icon(
                            onPressed: _logout,
                            icon: const Icon(Icons.logout),
                            label: const Text(AppStrings.logout),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // النافذةُ بلا إطار نظام: السحبُ والأزرارُ من صنعنا.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 32,
              // ignore: prefer_const_constructors
              child: DragToMoveArea(child: const SizedBox.expand()),
            ),
            const Positioned(
              top: 0,
              right: 0,
              child: WindowControls(height: 32),
            ),
          ],
        ),
      );
}
