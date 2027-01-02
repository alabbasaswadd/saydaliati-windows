import 'package:flutter/material.dart';
import 'package:saydaliati/core/constants/app_constants.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/shared/utils/whatsapp.dart';

/// تملأ الشاشة حين لا يشمل اشتراكُ الصيدلية برنامجَ ويندوز — انتهى أسبوعُ
/// التجربة بعد التسجيل منه، أو انتهى الاشتراك.
///
/// **لا تسجيلَ خروج ولا إغلاق:** الحسابُ باقٍ والبياناتُ محفوظة، وما سُجّل بلا
/// اتصال يُرفع من الخلف. والمخرجُ واحدٌ معلن: التواصلُ عبر واتساب للتفعيل —
/// لا دفعَ داخل البرنامج، والتفعيلُ من لوحة الإدارة. وتزول من تلقائها لحظةَ
/// يُفعَّل الاشتراك.
class WindowsContactGate extends StatelessWidget {
  const WindowsContactGate({
    this.pharmacyName = '',
    this.onPlans,
    this.onLogout,
    super.key,
  });

  /// يدخل رسالةَ واتساب الجاهزة، فيُعرف المرسِل بلا سؤال.
  final String pharmacyName;

  /// «عرض الباقات» — يغيب حيث لا جلسةَ تُحمَّل بها (شاشة الدخول).
  final VoidCallback? onPlans;

  /// لحسابٍ آخر على الحاسوب نفسه — بيد المستخدم، لا يجري تلقائياً.
  final VoidCallback? onLogout;

  static const String title = 'برنامج ويندوز غير مفعّل لصيدليتك';
  static const String body =
      'انتهت فترة استعمال برنامج ويندوز المتاحة لك. للمتابعة من الحاسوب '
      'تواصل معنا عبر واتساب لتفعيل اشتراكك.\n'
      'بياناتك محفوظة كما هي، ويمكنك متابعة عملك من تطبيق الهاتف.';

  static const _whatsappGreen = Color(0xFF25D366);

  String get _message => 'مرحباً، أرغب بتفعيل برنامج ويندوز في «صيدليتي»'
      '${pharmacyName.trim().isEmpty ? '' : ' لصيدلية ${pharmacyName.trim()}'}.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ColoredBox(
      color: theme.colorScheme.surface,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: _whatsappGreen.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.chat_rounded,
                        color: _whatsappGreen, size: 40),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(color: theme.hintColor, height: 1.8),
                ),
                const SizedBox(height: AppSpacing.xl),
                for (final number in AppConstants.supportWhatsAppNumbers) ...[
                  FilledButton.icon(
                    onPressed: () =>
                        openWhatsApp(context, number, text: _message),
                    style: FilledButton.styleFrom(
                      backgroundColor: _whatsappGreen,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: const Icon(Icons.chat_rounded),
                    label: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text('واتساب  ${formatWhatsAppNumber(number)}'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (onPlans != null)
                  OutlinedButton.icon(
                    onPressed: onPlans,
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48)),
                    icon: const Icon(Icons.workspace_premium_outlined),
                    label: const Text('عرض الباقات'),
                  ),
                if (onLogout != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Center(
                    child: TextButton(
                      onPressed: onLogout,
                      child: const Text(AppStrings.logout),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
