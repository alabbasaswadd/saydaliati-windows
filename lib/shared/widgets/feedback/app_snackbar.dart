import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';

/// **الإشعار الوحيد في البرنامج** — لا `ScaffoldMessenger.showSnackBar` في
/// أيّ شاشة: كلُّ رسالةٍ عابرة تمرّ من هنا فتظهر في المكان نفسه وبالألوان
/// نفسها.
///
/// قاعدةُ اختيار النوع (هي ما يجعل الإشعارات موحّدة فعلاً):
/// - [success] أخضر: تمّت العملية — حفظ، حذف، تحديث، مزامنة، تصدير، «محدَّث
///   أصلاً». كلُّ ما انتهى كما أراد المستخدم.
/// - [error] أحمر: لم تتمّ — فشل الخادم، أو نقصٌ في الإدخال يمنع المتابعة.
/// - [warning] كهرماني: تمّت أو لم يكن ثمّة ما يُفعل، لكن انتبه — قائمة
///   فارغة لا شيء فيها يُصدَّر، باركود غير مسجّل، حفظٌ جزئي.
/// - [info] أزرق: خبرٌ محايد لا نتيجة — «جارٍ التحديث…»، «فُتح تبويب».
///
/// يظهر **أعلى وسط النافذة** (نمط إشعارات سطح المكتب) لا شريطاً أسفلها.
abstract final class AppSnackbar {
  const AppSnackbar._();

  /// الإشعار المعروض الآن — يُزال فور وصول غيره فلا تتراكم إشعارات فوق بعضها.
  static OverlayEntry? _active;

  /// نجاح.
  static void success(BuildContext context, String message) =>
      _show(context, message, _Kind.success);

  /// خطأ أو فشل تحقّق — يصل عبر `showFailureSnackbar` أيضاً.
  static void error(BuildContext context, String message) =>
      _show(context, message, _Kind.error);

  /// تنبيه: لا فشل، لكن ثمّة ما يستحق الانتباه.
  static void warning(BuildContext context, String message) =>
      _show(context, message, _Kind.warning);

  /// خبر محايد / عملية جارية.
  static void info(BuildContext context, String message) =>
      _show(context, message, _Kind.info);

  /// إشعار بزرّ إجراء (كـ«تراجع» بعد حذف سطر). يبقى أطول قليلاً ليُتاح
  /// الضغط، ويُغلق فور الضغط.
  static void withAction(
    BuildContext context,
    String message, {
    required String actionLabel,
    required VoidCallback onAction,
    bool success = false,
  }) =>
      _show(
        context,
        message,
        success ? _Kind.success : _Kind.info,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  /// يُخفي الإشعار المعروض (إن وُجد) فوراً.
  static void hide() {
    _active?.remove();
    _active = null;
  }

  static void _show(
    BuildContext context,
    String message,
    _Kind kind, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    hide();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late final OverlayEntry entry;
    void remove() {
      if (!entry.mounted) return;
      entry.remove();
      if (_active == entry) _active = null;
    }

    entry = OverlayEntry(
      builder: (_) => Positioned(
        // يُترك فراغٌ لشريط العنوان المخصَّص فلا يغطّيه الإشعار.
        top: AppSpacing.lg + 8,
        left: 0,
        right: 0,
        child: Align(
          alignment: Alignment.topCenter,
          child: _Toast(
            message: message,
            kind: kind,
            actionLabel: actionLabel,
            onAction: onAction == null
                ? null
                : () {
                    remove();
                    onAction();
                  },
            onDone: remove,
          ),
        ),
      ),
    );
    _active = entry;
    overlay.insert(entry);
  }
}

enum _Kind {
  success(AppColors.success, Colors.white, Icons.check_circle_outline),
  error(AppColors.error, Colors.white, Icons.error_outline),
  // الكهرماني فاتحٌ فنصٌّ أبيض عليه لا يُقرأ — نصٌّ داكن.
  warning(AppColors.warning, Color(0xFF2B2100), Icons.warning_amber_rounded),
  info(AppColors.info, Colors.white, Icons.info_outline);

  const _Kind(this.background, this.foreground, this.icon);

  final Color background;
  final Color foreground;
  final IconData icon;

  /// الخطأ يُقرأ ثم يُتصرَّف بناءً عليه — يبقى أطول من خبر النجاح.
  Duration get duration => switch (this) {
        _Kind.error || _Kind.warning => const Duration(milliseconds: 4000),
        _ => const Duration(milliseconds: 2800),
      };
}

/// بطاقة إشعار: تظهر، تثبت، ثم تخفت وتُزال تلقائياً عبر [onDone].
/// مرورُ الفأرة فوقها يُوقف العدّ (ليُقرأ النصّ الطويل)، والنقرُ يُغلقها.
class _Toast extends StatefulWidget {
  const _Toast({
    required this.message,
    required this.kind,
    required this.onDone,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final _Kind kind;
  final VoidCallback onDone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    final base = widget.kind.duration;
    _controller = AnimationController(
      vsync: this,
      duration: widget.onAction != null ? base + const Duration(seconds: 2) : base,
    );
    _opacity = TweenSequence<double>([
      TweenSequenceItem(
          tween: Tween(begin: 0.0, end: 1.0)
              .chain(CurveTween(curve: Curves.easeOut)),
          weight: 7),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 81),
      TweenSequenceItem(
          tween: Tween(begin: 1.0, end: 0.0)
              .chain(CurveTween(curve: Curves.easeIn)),
          weight: 12),
    ]).animate(_controller);
    // انزلاقٌ قصير من الأعلى عند الظهور فقط.
    _slide = Tween<Offset>(begin: const Offset(0, -0.4), end: Offset.zero)
        .animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.07, curve: Curves.easeOutCubic),
    ));
    _controller.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pause() {
    // لا يُوقَف أثناء الخفوت الأخير — وإلا بقي شبهَ شفاف.
    if (_controller.value < 0.88) _controller.stop();
  }

  void _resume() {
    if (!_controller.isAnimating && _controller.value < 1) {
      _controller.forward().whenComplete(() {
        if (mounted) widget.onDone();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final fg = kind.foreground;
    return Material(
      color: Colors.transparent,
      child: MouseRegion(
        onEnter: (_) => _pause(),
        onExit: (_) => _resume(),
        child: GestureDetector(
          onTap: widget.onDone,
          child: SlideTransition(
            position: _slide,
            child: FadeTransition(
              opacity: _opacity,
              child: Container(
                padding: EdgeInsetsDirectional.fromSTEB(
                    16, 12, widget.actionLabel == null ? 16 : 8, 12),
                // لونٌ **مصمَت**: أخضر للنجاح، أحمر للفشل، كهرماني للتنبيه،
                // أزرق للخبر — يُعرَف كلٌّ منها بلمحة واحدة دون قراءة النص.
                decoration: BoxDecoration(
                  color: kind.background,
                  borderRadius: AppRadius.brMd,
                  boxShadow: [
                    BoxShadow(
                      color: kind.background.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(kind.icon, color: fg, size: 20),
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Text(
                        widget.message,
                        style: TextStyle(color: fg, fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (widget.actionLabel != null) ...[
                      const SizedBox(width: 12),
                      TextButton(
                        onPressed: widget.onAction,
                        style: TextButton.styleFrom(
                          foregroundColor: fg,
                          backgroundColor: fg.withValues(alpha: 0.15),
                          textStyle: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        child: Text(widget.actionLabel!),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
