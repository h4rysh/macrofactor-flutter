import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sique/presentation/widgets/sique_page_route.dart';
import 'package:sique/presentation/theme/extensions/macro_colors.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';

export 'extensions/macro_colors.dart';
export 'extensions/sique_colors.dart';
export 'tokens/app_colors.dart';
export 'tokens/app_feedback.dart';
export 'tokens/app_haptics.dart';
export 'tokens/app_motion.dart';
export 'tokens/app_radii.dart';
export 'tokens/app_sounds.dart';
export 'tokens/app_spacing.dart';
export 'tokens/app_typography.dart';

/// Zero-paint [InteractiveInkFeatureFactory] that triggers a crisp
/// [AppHaptics.lightImpact] on confirmed Material button taps while preserving
/// Sique's splash-free Matte Obsidian aesthetic.
class SiqueHapticSplashFactory extends InteractiveInkFeatureFactory {
  const SiqueHapticSplashFactory._();

  static const InteractiveInkFeatureFactory instance =
      SiqueHapticSplashFactory._();

  @override
  InteractiveInkFeature create({
    required MaterialInkController controller,
    required RenderBox referenceBox,
    required Offset position,
    required Color color,
    required TextDirection textDirection,
    bool containedInkWell = false,
    RectCallback? rectCallback,
    BorderRadius? borderRadius,
    ShapeBorder? customBorder,
    double? radius,
    VoidCallback? onRemoved,
  }) {
    return _SiqueHapticNoSplash(
      controller: controller,
      referenceBox: referenceBox,
      color: color,
      onRemoved: onRemoved,
    );
  }
}

class _SiqueHapticNoSplash extends InteractiveInkFeature {
  _SiqueHapticNoSplash({
    required super.controller,
    required super.referenceBox,
    required super.color,
    super.onRemoved,
  });

  @override
  void paintFeature(Canvas canvas, Matrix4 transform) {}

  @override
  void confirm() {
    AppHaptics.lightImpact();
    super.confirm();
    dispose();
  }

  @override
  void cancel() {
    super.cancel();
    dispose();
  }
}

/// Sique Clean-Room Design System: Deep Obsidian Dark Mode with Adherence-Neutral Accents.
///
/// Centralizes all visual styling tokens, component themes, and macro color extensions.
class AppTheme {
  AppTheme._();

  // ===========================================================================
  // Surface Tokens (Forwarded from AppColors)
  // ===========================================================================
  static const Color background = AppColors.background;
  static const Color surface = AppColors.surface;
  static const Color cardSurface = AppColors.cardSurface;
  static const Color cardElevated = AppColors.cardElevated;
  static const Color cardBorder = AppColors.cardBorder;

  // ===========================================================================
  // Signature Sique Nutritional Accents (Forwarded from AppColors)
  // ===========================================================================
  static const Color calories = AppColors.calories;
  static const Color protein = AppColors.protein;
  static const Color fat = AppColors.fat;
  static const Color fats = AppColors.fats;
  static const Color carbs = AppColors.carbs;
  static const Color expenditure = AppColors.expenditure;
  static const Color trendWeight = AppColors.trendWeight;
  static const Color activeBlue = AppColors.activeBlue;
  static const Color activeBlueText = AppColors.activeBlueText;
  static const Color errorText = AppColors.errorText;
  static const Color buttonForeground = AppColors.buttonForeground;
  static const Color buttonBackground = AppColors.buttonBackground;
  static const Color buttonText = AppColors.buttonText;
  static const Color caloriesSecondary = AppColors.caloriesSecondary;
  static const Color calmOverBudget = AppColors.calmOverBudget;
  static const Color chipBackground = AppColors.chipBackground;
  static const Color chipBorder = AppColors.chipBorder;

  // ===========================================================================
  // Neutral Text Tokens (Forwarded from AppColors)
  // ===========================================================================
  static const Color textPrimary = AppColors.textPrimary;
  static const Color textSecondary = AppColors.textSecondary;
  static const Color textMuted = AppColors.textMuted;
  static const Color textTertiary = AppColors.textTertiary;

  // ===========================================================================
  // Status & Informative Tokens (Forwarded from AppColors)
  // ===========================================================================
  static const Color neutralInfo = AppColors.neutralInfo;
  static const Color success = AppColors.success;
  static const Color warning = AppColors.warning;

  // ===========================================================================
  // Centralized Light & Dark ThemeData
  // ===========================================================================

  /// Pure Paper light theme.
  static ThemeData get lightTheme => _buildTheme(
        brightness: Brightness.light,
        colors: SiqueColors.light,
        macroColors: MacroColorsExtension.light,
      );

  /// Obsidian dark theme.
  static ThemeData get darkTheme => _buildTheme(
        brightness: Brightness.dark,
        colors: SiqueColors.dark,
        macroColors: MacroColorsExtension.dark,
      );

  static TextTheme _buildTextTheme(SiqueColors colors) {
    return TextTheme(
      displayLarge:
          AppTypography.displayLarge.copyWith(color: colors.textPrimary),
      displayMedium:
          AppTypography.displayMedium.copyWith(color: colors.textPrimary),
      displaySmall:
          AppTypography.displaySmall.copyWith(color: colors.textPrimary),
      headlineLarge:
          AppTypography.headlineLarge.copyWith(color: colors.textPrimary),
      headlineMedium:
          AppTypography.headlineMedium.copyWith(color: colors.textPrimary),
      headlineSmall:
          AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
      titleLarge: AppTypography.titleLarge.copyWith(color: colors.textPrimary),
      titleMedium:
          AppTypography.titleMedium.copyWith(color: colors.textPrimary),
      titleSmall: AppTypography.titleSmall.copyWith(color: colors.textPrimary),
      bodyLarge: AppTypography.bodyLarge.copyWith(color: colors.textPrimary),
      bodyMedium: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
      bodySmall: AppTypography.bodySmall.copyWith(color: colors.textMuted),
      labelLarge: AppTypography.labelLarge.copyWith(color: colors.textPrimary),
      labelMedium:
          AppTypography.labelMedium.copyWith(color: colors.textPrimary),
      labelSmall:
          AppTypography.labelSmall.copyWith(color: colors.textSecondary),
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required SiqueColors colors,
    required MacroColorsExtension macroColors,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = isDark
        ? ColorScheme.dark(
            surface: colors.surface,
            primary: colors.accent,
            secondary: colors.expenditure,
            tertiary: colors.protein,
            onSurface: colors.textPrimary,
            outline: colors.cardBorder,
          )
        : ColorScheme.light(
            surface: colors.surface,
            primary: colors.accent,
            secondary: colors.expenditure,
            tertiary: colors.protein,
            onSurface: colors.textPrimary,
            outline: colors.cardBorder,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      scaffoldBackgroundColor: colors.background,
      primaryColor: colors.accent,
      fontFamily: AppTypography.fontFamily,
      colorScheme: colorScheme,

      // App Bar Theme
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.headlineSmall.copyWith(
          color: colors.textPrimary,
        ),
        iconTheme: IconThemeData(color: colors.textPrimary),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
        ),
      ),

      // Card Theme
      cardTheme: CardThemeData(
        color: colors.cardSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: BorderSide(color: colors.cardBorder, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),

      // Divider Theme
      dividerTheme: DividerThemeData(
        color: colors.cardBorder,
        thickness: 1,
        space: 1,
      ),

      // Typography Scale (15 M3 Roles via AppTypography)
      textTheme: _buildTextTheme(colors),

      // SnackBar Component Theme
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.cardElevated,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: BorderSide(color: colors.cardBorder, width: 1),
        ),
        contentTextStyle: AppTypography.bodyMedium.copyWith(
          color: colors.textPrimary,
        ),
        actionTextColor: colors.activeBlueText,
      ),

      // Dialog Component Theme
      dialogTheme: DialogThemeData(
        backgroundColor: colors.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: BorderSide(color: colors.cardBorder, width: 1),
        ),
        titleTextStyle: AppTypography.titleLarge.copyWith(
          color: colors.textPrimary,
        ),
        contentTextStyle: AppTypography.bodyMedium.copyWith(
          color: colors.textSecondary,
        ),
      ),

      // Text Selection Theme (WCAG AA cursor/handle contrast on elevated inputs)
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.activeBlueText,
        selectionHandleColor: colors.activeBlueText,
        selectionColor: colors.activeBlueText.withValues(alpha: 0.28),
      ),

      // Input Decoration Component Theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.cardElevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: colors.cardBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: colors.cardBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: colors.activeBlueText, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: colors.errorText, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: colors.errorText, width: 2),
        ),
        labelStyle: AppTypography.bodyMedium.copyWith(
          color: colors.textSecondary,
        ),
        floatingLabelStyle: AppTypography.bodySmall.copyWith(
          color: colors.activeBlueText,
        ),
        hintStyle: AppTypography.bodyMedium.copyWith(
          color: colors.textMuted,
        ),
        errorStyle: AppTypography.bodySmall.copyWith(
          color: colors.errorText,
        ),
      ),

      // Elevated Button Component Theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          enableFeedback: false,
          splashFactory: SiqueHapticSplashFactory.instance,
          backgroundColor: colors.buttonBackground,
          foregroundColor: colors.buttonText,
          disabledBackgroundColor: colors.cardElevated,
          disabledForegroundColor: colors.textMuted,
          elevation: 0,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.lg),
          ),
          textStyle: AppTypography.labelLarge.copyWith(
            fontWeight: FontWeight.w700,
            color: colors.buttonText,
          ),
        ),
      ),

      // Segmented Button Component Theme
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colors.buttonBackground;
            }
            return colors.cardElevated;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colors.buttonText;
            }
            return colors.textSecondary;
          }),
          side: WidgetStatePropertyAll(
            BorderSide(color: colors.cardBorder, width: 1),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
          ),
          textStyle: WidgetStatePropertyAll(
            AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ),

      // Chip Component Theme
      chipTheme: ChipThemeData(
        backgroundColor: colors.chipBackground,
        selectedColor: colors.buttonBackground,
        disabledColor: colors.cardSurface,
        deleteIconColor: colors.textSecondary,
        checkmarkColor: colors.buttonText,
        labelStyle: WidgetStateTextStyle.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return AppTypography.labelMedium.copyWith(
              color: colors.textMuted,
              fontWeight: FontWeight.w500,
            );
          }
          final isSelected = states.contains(WidgetState.selected);
          return AppTypography.labelMedium.copyWith(
            color: isSelected ? colors.buttonText : colors.textPrimary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
        secondaryLabelStyle: AppTypography.labelMedium.copyWith(
          color: colors.buttonText,
          fontWeight: FontWeight.w700,
        ),
        side: BorderSide(color: colors.cardBorder, width: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
      ),

      // Switch Component Theme
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return colors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.accent;
          }
          return colors.cardElevated;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.accent;
          }
          return colors.textMuted;
        }),
      ),

      // Outlined Button Component Theme
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          enableFeedback: false,
          splashFactory: SiqueHapticSplashFactory.instance,
          foregroundColor: colors.textPrimary,
          disabledForegroundColor: colors.textMuted,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          side: BorderSide(color: colors.cardBorder, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.lg),
          ),
          textStyle: AppTypography.labelLarge.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
      ),

      // Text & Icon Button Component Themes (suppress OS click double-fire)
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          enableFeedback: false,
          splashFactory: SiqueHapticSplashFactory.instance,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          enableFeedback: false,
          splashFactory: SiqueHapticSplashFactory.instance,
        ),
      ),

      // Bottom Sheet Component Theme
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.lg),
          ),
          side: BorderSide(color: colors.cardBorder, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
      ),

      // Page Transitions Theme
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: SiquePageTransitionsBuilder(),
          TargetPlatform.macOS: SiquePageTransitionsBuilder(),
          TargetPlatform.linux: SiquePageTransitionsBuilder(),
          TargetPlatform.windows: SiquePageTransitionsBuilder(),
        },
      ),

      // Bottom Navigation Bar Component Theme
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: colors.surface,
        selectedItemColor: colors.accent,
        unselectedItemColor: colors.textMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),

      // Theme Extensions
      extensions: [
        colors,
        macroColors,
      ],
    );
  }
}
