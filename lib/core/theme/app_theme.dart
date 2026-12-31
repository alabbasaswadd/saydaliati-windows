import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_colors.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/theme/app_typography.dart';

/// Central Material 3 theme built from the app's tokens. Widgets should read
/// styling from `Theme.of(context)` / `context.semantic` rather than hard-coding
/// colors, so the whole app stays consistent and themeable.
abstract final class AppTheme {
  const AppTheme._();

  static ThemeData get light => _build(
        brightness: Brightness.light,
        scheme: const ColorScheme.light(
          primary: AppColors.primary,
          onPrimary: AppColors.onPrimary,
          primaryContainer: AppColors.primaryContainer,
          onPrimaryContainer: AppColors.onPrimaryContainer,
          secondary: AppColors.secondary,
          onSecondary: AppColors.onPrimary,
          secondaryContainer: AppColors.secondaryContainer,
          onSecondaryContainer: AppColors.onSecondaryContainer,
          surface: AppColors.surface,
          onSurface: AppColors.textPrimary,
          error: AppColors.error,
          onError: AppColors.onError,
          // **الخانات المحايدة تُملأ صراحةً.** ما لا يُذكر في [ColorScheme]
          // يأتي من لوحة ماتيريال الأساسية — رماديٌّ مائلٌ إلى البنفسج
          // (`onSurfaceVariant` = ‎#49454F‏، `surfaceContainerHighest` =
          // ‎#E6E0E9‏) يتسلّل إلى أيقونات الشريط الجانبي ونصوصه الثانوية
          // وأشرطة التابّات، فيبدو التطبيقُ لونين: نعناعٌ وبنفسجٌ باهت.
          onSurfaceVariant: AppColors.textSecondary,
          surfaceContainerHighest: AppColors.divider,
          outline: AppColors.border,
          outlineVariant: AppColors.divider,
        ),
        scaffold: AppColors.background,
        textTheme: AppTypography.light,
        semantic: const AppSemanticColors(
          success: AppColors.success,
          warning: AppColors.warning,
          info: AppColors.info,
          border: AppColors.border,
          card: AppColors.card,
          textSecondary: AppColors.textSecondary,
        ),
        borderColor: AppColors.border,
        mutedText: AppColors.textSecondary,
        disabledColor: AppColors.disabled,
      );

  static ThemeData get dark => _build(
        brightness: Brightness.dark,
        scheme: const ColorScheme.dark(
          primary: AppColors.primaryLight,
          onPrimary: Color(0xFF05231A),
          primaryContainer: AppColors.primaryContainerDark,
          onPrimaryContainer: AppColors.onPrimaryContainerDark,
          secondary: AppColors.secondary,
          onSecondary: AppColors.onPrimary,
          secondaryContainer: AppColors.secondaryContainerDark,
          onSecondaryContainer: AppColors.onSecondaryContainerDark,
          surface: AppColors.surfaceDark,
          onSurface: AppColors.textPrimaryDark,
          error: AppColors.error,
          onError: AppColors.onError,
          onSurfaceVariant: AppColors.textSecondaryDark,
          surfaceContainerHighest: AppColors.dividerDark,
          outline: AppColors.borderDark,
          outlineVariant: AppColors.dividerDark,
        ),
        scaffold: AppColors.backgroundDark,
        textTheme: AppTypography.dark,
        semantic: const AppSemanticColors(
          success: AppColors.success,
          warning: AppColors.warning,
          info: AppColors.info,
          border: AppColors.borderDark,
          card: AppColors.cardDark,
          textSecondary: AppColors.textSecondaryDark,
        ),
        borderColor: AppColors.borderDark,
        mutedText: AppColors.textSecondaryDark,
        disabledColor: AppColors.textSecondaryDark,
      );

  static ThemeData _build({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color scaffold,
    required TextTheme textTheme,
    required AppSemanticColors semantic,
    required Color borderColor,
    required Color mutedText,
    required Color disabledColor,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      fontFamily: AppTypography.fontFamily,
      textTheme: textTheme,
      // Desktop-first: tighter control spacing for mouse/keyboard use.
      visualDensity: VisualDensity.comfortable,
      dividerColor: brightness == Brightness.light
          ? AppColors.divider
          : AppColors.dividerDark,
    );

    OutlineInputBorder inputBorder(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: AppRadius.brMd,
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      extensions: [semantic],
      appBarTheme: AppBarTheme(
        backgroundColor: semantic.card,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: true,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: semantic.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.brLg,
          side: BorderSide(color: borderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: semantic.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: mutedText),
        labelStyle: textTheme.bodyMedium?.copyWith(color: mutedText),
        border: inputBorder(borderColor),
        enabledBorder: inputBorder(borderColor),
        focusedBorder: inputBorder(scheme.primary, width: 1.6),
        errorBorder: inputBorder(scheme.error),
        focusedErrorBorder: inputBorder(scheme.error, width: 1.6),
        errorStyle: textTheme.bodySmall?.copyWith(color: scheme.error),
      ),
      // Desktop: buttons size to their content (min 96×50). Full-width CTAs
      // opt in explicitly (AppButton.fullWidth / SizedBox) — the old
      // Size.fromHeight() forced width: infinity on EVERY button.
      // الزرُّ العائم إجراءُ الصفحة الأول: لونُه الأساسي لا لونُ الحاوية الباهت.
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(96, AppSizes.buttonHeight),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(96, AppSizes.buttonHeight),
          side: BorderSide(color: borderColor),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: textTheme.labelLarge),
      ),
      // المبدّلُ المجزّأ — **شبكةُ أمانٍ لا بابٌ ثانٍ**. الشاشاتُ تستعمل
      // `AppSegmentedPill`، وهذا يضمن أن أيّ [SegmentedButton] قياسيّ يُكتب
      // غداً يخرج بنبرة التطبيق لا بالأزرق الذي كان يرثه عن `secondary`.
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.primary.withValues(alpha: 0.12)
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurface,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurface,
          ),
          overlayColor:
              WidgetStatePropertyAll(scheme.primary.withValues(alpha: 0.06)),
          side: WidgetStatePropertyAll(BorderSide(color: borderColor)),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: AppRadius.brMd),
          ),
          textStyle: WidgetStatePropertyAll(
            textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          visualDensity: VisualDensity.compact,
        ),
      ),
      // المفتاحُ الثنائي — **قيمٌ صريحة لا افتراضاتُ ماتيريال**. المسارُ
      // المفتوح أخضرُ الهوية، والمطفأ سطحٌ محايدٌ بحدٍّ شعري: فيُقرأ الفرقُ
      // بين الحالتين من اللون لا من موضع الإبهام وحده.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return disabledColor;
          return states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : mutedText;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return disabledColor.withValues(alpha: 0.24);
          }
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : borderColor,
        ),
        overlayColor:
            WidgetStatePropertyAll(scheme.primary.withValues(alpha: 0.08)),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.brSm),
        side: BorderSide(color: borderColor),
        backgroundColor: semantic.card,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: semantic.card,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.brLg),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
        // لا يُستعمل SnackBar في البرنامج — كلُّ الإشعارات عبر `AppSnackbar`
        // (أعلى النافذة). هذا احتياطٌ فقط: لو تسلّل SnackBar من حزمةٍ خارجية
        // ظهر بأزرق الخبر لا بالرماديّ الداكن الافتراضي.
        backgroundColor: AppColors.info,
        actionTextColor: Colors.white,
        contentTextStyle: textTheme.bodyMedium
            ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      dividerTheme: DividerThemeData(
        color: base.dividerColor,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: semantic.card,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelSmall),
      ),
      progressIndicatorTheme:
          ProgressIndicatorThemeData(color: scheme.primary),
      // Desktop: an always-visible scrollbar on scrollable content.
      scrollbarTheme: ScrollbarThemeData(
        thumbVisibility: const WidgetStatePropertyAll(true),
        thickness: const WidgetStatePropertyAll(8),
        radius: const Radius.circular(AppRadius.sm),
        thumbColor: WidgetStatePropertyAll(
          scheme.onSurface.withValues(alpha: 0.25),
        ),
      ),
    );
  }
}
