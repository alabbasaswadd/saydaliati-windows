import 'package:flutter/material.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/errors/failure.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/shared/widgets/buttons/app_button.dart';

/// **مؤشّر التحميل الوحيد في البرنامج**: شعار صيدليتي يتنفّس وتحته «جارٍ
/// التحميل…». لا `CircularProgressIndicator` في منتصف صفحة أو نافذة — الدائرة
/// الدوّارة تبقى فقط داخل الأزرار الصغيرة (مكان الأيقونة) حيث لا يتّسع شعار.
///
/// - الافتراضي: لتحميل صفحة أو قسم أو نافذة كاملة.
/// - [LoadingState.compact]: شعار صغير بجانبه النص — لذيل قائمة تُحمّل
///   المزيد، أو مساحة ضيّقة.
class LoadingState extends StatefulWidget {
  const LoadingState({this.message, this.delayed = true, super.key})
      : compact = false;

  /// نسخة مصغّرة على سطر واحد (ذيل القوائم).
  const LoadingState.compact({this.message, this.delayed = true, super.key})
      : compact = true;

  final String? message;
  final bool compact;

  /// تأخير الظهور قليلاً حتى لا يومض لقراءةٍ تعود من الكاش فوراً. يُعطَّل
  /// حيث الانتظار مؤكَّد (نافذة مزامنة، شاشة البدء).
  final bool delayed;

  @override
  State<LoadingState> createState() => _LoadingStateState();
}

class _LoadingStateState extends State<LoadingState>
    with SingleTickerProviderStateMixin {
  /// أكثر القراءات تعود من الكاش في أجزاء من الثانية، وإظهار مؤشّر لها
  /// يُنتج وميضاً يجعل الشاشة تبدو مضطربة.
  static const _delay = Duration(milliseconds: 180);

  late bool _visible = !widget.delayed;
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    if (widget.delayed) {
      Future<void>.delayed(_delay, () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final compact = widget.compact;

    // الشعار يتنفّس برفق (تكبير طفيف) بدل أن يدور — فالدوران يُلحّ على
    // العين والتنفّس يُطمئن، والشعار يقول **أين** أنت أثناء الانتظار.
    final logo = ScaleTransition(
      scale: Tween<double>(begin: 0.94, end: 1.04).animate(
        CurvedAnimation(parent: _c, curve: Curves.easeInOut),
      ),
      child: AppLogo(size: compact ? 28 : 84),
    );

    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.message ?? AppStrings.loading,
          style: (compact ? theme.textTheme.bodySmall : theme.textTheme.bodyMedium)
              ?.copyWith(color: theme.hintColor),
        ),
        const SizedBox(width: 6),
        // ثلاث نقاط تتعاقب — تُظهر أن العمل جارٍ بلا ضجيج بصري.
        _Dots(controller: _c, color: primary),
      ],
    );

    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      child: Center(
        child: compact
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [logo, const SizedBox(width: AppSpacing.sm), label],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [logo, const SizedBox(height: AppSpacing.md), label],
              ),
      ),
    );
  }
}

/// شعار صيدليتي (صورة التطبيق) بحجمٍ مربّع، مع بديلٍ أيقونيّ لو تعذّر
/// تحميل الصورة.
class AppLogo extends StatelessWidget {
  const AppLogo({this.size = 84, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Image.asset(
        'assets/icon/app_icon.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => Icon(
          Icons.local_pharmacy_rounded,
          size: size * 0.6,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

/// ثلاث نقاط تُضيء بالتعاقب على إيقاع المتحكّم نفسه.
class _Dots extends StatelessWidget {
  const _Dots({required this.controller, required this.color});

  final AnimationController controller;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = controller.value * 3; // ثلاث مراحل في الدورة
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(
                    // النقطة التي حان دورها أوضح، والبقية باهتة.
                    alpha: (t.floor() % 3) == i ? 0.95 : 0.25,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Empty-data placeholder: icon + message + optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.hintColor),
            const SizedBox(height: AppSpacing.md),
            Text(
              message ?? AppStrings.emptyDefault,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton.outline(
                label: actionLabel!,
                onPressed: onAction,
                fullWidth: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Error placeholder. Prefer [ErrorState.fromError] so a [Failure] renders its
/// message (and connectivity errors get the "no internet" treatment).
class ErrorState extends StatelessWidget {
  const ErrorState({
    required this.message,
    this.icon = Icons.error_outline,
    this.onRetry,
    super.key,
  });

  final String message;
  final IconData icon;
  final VoidCallback? onRetry;

  /// Renders a [Failure] as the right state. Connectivity failures (no internet
  /// / timeout) get the animated [OfflineState]; everything else the plain error.
  static Widget fromError(Object error, {VoidCallback? onRetry}) {
    if (error is NetworkFailure || error is TimeoutFailure) {
      return OfflineState(onRetry: onRetry);
    }
    // حدٌّ في الباقة لا عطل: «إعادة المحاولة» لا تفيد، والمخرجُ في الباقات.
    if (planRefusalOf(error) case final refusal?) {
      return PlanNoticeView(
          featureKey: refusedFeatureOf(error), message: refusal);
    }
    final message =
        error is Failure ? error.displayMessage : AppStrings.errorDefault;
    return ErrorState(message: message, onRetry: onRetry);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.error),
            const SizedBox(height: AppSpacing.md),
            Text(message, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton.outline(
                label: AppStrings.retry,
                onPressed: onRetry,
                icon: Icons.refresh,
                fullWidth: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Animated "no internet" state for online-only screens. A wifi-off glyph with
/// pulsing signal rings — evokes "searching for a connection" — plus a hint and a
/// retry action. Shown by [ErrorState.fromError] for connectivity failures.
class OfflineState extends StatefulWidget {
  const OfflineState({this.message, this.onRetry, super.key});

  final String? message;
  final VoidCallback? onRetry;

  @override
  State<OfflineState> createState() => _OfflineStateState();
}

class _OfflineStateState extends State<OfflineState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.error;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 140,
              height: 140,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, child) => CustomPaint(
                  painter: _SignalPulsePainter(
                    progress: _controller.value,
                    color: color,
                  ),
                  child: child,
                ),
                child: Center(
                  child: Icon(Icons.wifi_off_rounded, size: 48, color: color),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              AppStrings.noInternet,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              widget.message ?? AppStrings.noInternetHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
            ),
            if (widget.onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton.outline(
                label: AppStrings.retry,
                onPressed: widget.onRetry,
                icon: Icons.refresh,
                fullWidth: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Paints staggered rings expanding + fading outward, driven by a 0→1 progress.
class _SignalPulsePainter extends CustomPainter {
  const _SignalPulsePainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const rings = 3;
    const minRadius = 28.0;
    final maxRadius = size.width / 2;
    for (var i = 0; i < rings; i++) {
      final t = (progress + i / rings) % 1.0;
      final radius = minRadius + (maxRadius - minRadius) * t;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: (1 - t) * 0.35);
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignalPulsePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Success placeholder (e.g. after completing a flow on its own screen).
class SuccessState extends StatelessWidget {
  const SuccessState({this.message, this.actionLabel, this.onAction, super.key});

  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: AppSpacing.md),
            Text(message ?? AppStrings.successDefault,
                textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton.primary(
                  label: actionLabel!, onPressed: onAction, fullWidth: false),
            ],
          ],
        ),
      ),
    );
  }
}
