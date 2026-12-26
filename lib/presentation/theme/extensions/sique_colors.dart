import 'package:flutter/material.dart';

/// Semantic theme colors for Sique's Pure Paper (Light) and Obsidian (Dark)
/// visual system.
@immutable
class SiqueColors extends ThemeExtension<SiqueColors> {
  const SiqueColors({
    required this.background,
    required this.surface,
    required this.cardSurface,
    required this.cardElevated,
    required this.cardBorder,
    required this.specularHighlightTop,
    required this.specularHighlightBottom,
    required this.cardShadow,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textTertiary,
    required this.buttonBackground,
    required this.buttonText,
    required this.buttonForeground,
    required this.activeBlue,
    required this.activeBlueText,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
    required this.calories,
    required this.caloriesSecondary,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fats,
    required this.expenditure,
    required this.trendWeight,
    required this.calmOverBudget,
    required this.chipBackground,
    required this.chipBorder,
    required this.neutralInfo,
    required this.success,
    required this.warning,
    required this.errorText,
    required this.dockBackground,
    required this.dockBorder,
  });

  final Color background;
  final Color surface;
  final Color cardSurface;
  final Color cardElevated;
  final Color cardBorder;
  final Color specularHighlightTop;
  final Color specularHighlightBottom;
  final Color cardShadow;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textTertiary;
  final Color buttonBackground;
  final Color buttonText;
  final Color buttonForeground;
  final Color activeBlue;
  final Color activeBlueText;
  final Color accent;
  final Color accentStrong;
  final Color accentSoft;
  final Color calories;
  final Color caloriesSecondary;
  final Color protein;
  final Color carbs;
  final Color fat;
  final Color fats;
  final Color expenditure;
  final Color trendWeight;
  final Color calmOverBudget;
  final Color chipBackground;
  final Color chipBorder;
  final Color neutralInfo;
  final Color success;
  final Color warning;
  final Color errorText;
  final Color dockBackground;
  final Color dockBorder;

  /// Crisp Ceramic / Porcelain light theme — Monochrome Ink + Vitality Coral-Red.
  static const SiqueColors light = SiqueColors(
    background: Color(0xFFECEEF2),
    surface: Color(0xFFFFFFFF),
    cardSurface: Color(0xFFFFFFFF),
    cardElevated: Color(0xFFF1F3F7),
    cardBorder: Color(0xFFD2D6DF),
    specularHighlightTop: Color(0xFFFFFFFF),
    specularHighlightBottom: Color(0x12000000),
    cardShadow: Color(0x10000000),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xFF55555A),
    textMuted: Color(0xFF636368),
    textTertiary: Color(0xFF636368),
    buttonBackground: Color(0xFF000000),
    buttonText: Color(0xFFFFFFFF),
    buttonForeground: Color(0xFFFFFFFF),
    activeBlue: Color(0xFFC4163C),
    activeBlueText: Color(0xFFC4163C),
    accent: Color(0xFFC4163C),
    accentStrong: Color(0xFFC4163C),
    accentSoft: Color(0x18C4163C),
    calories: Color(0xFFC4163C),
    caloriesSecondary: Color(0xFFC4163C),
    protein: Color(0xFF047857),
    carbs: Color(0xFF0369A1),
    fat: Color(0xFF92400E),
    fats: Color(0xFF92400E),
    expenditure: Color(0xFFC4163C),
    trendWeight: Color(0xFF1C1C1E),
    calmOverBudget: Color(0xFF4F46E5),
    chipBackground: Color(0xFFE9ECF2),
    chipBorder: Color(0xFFCFD4DF),
    neutralInfo: Color(0xFF3A3A3C),
    success: Color(0xFF166534),
    warning: Color(0xFF92400E),
    errorText: Color(0xFFB91C1C),
    dockBackground: Color(0xE6F8F9FB),
    dockBorder: Color(0xFFD2D6DF),
  );

  /// Apple Health OLED dark theme — Monochrome Ink + Vitality Coral-Red.
  static const SiqueColors dark = SiqueColors(
    background: Color(0xFF09090B),
    surface: Color(0xFF1C1C1E),
    cardSurface: Color(0xFF1A1A1E),
    cardElevated: Color(0xFF28282D),
    cardBorder: Color(0x24FFFFFF),
    specularHighlightTop: Color(0x2EFFFFFF),
    specularHighlightBottom: Color(0x06FFFFFF),
    cardShadow: Color(0x8A000000),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFA1A1AA),
    textMuted: Color(0xFF98989D),
    textTertiary: Color(0xFF98989D),
    buttonBackground: Color(0xFFFFFFFF),
    buttonText: Color(0xFF000000),
    buttonForeground: Color(0xFF000000),
    activeBlue: Color(0xFFFF375F),
    activeBlueText: Color(0xFFFF6482),
    accent: Color(0xFFFF375F),
    accentStrong: Color(0xFFFF2D55),
    accentSoft: Color(0x24FF375F),
    calories: Color(0xFFFF375F),
    caloriesSecondary: Color(0xFFFF6482),
    protein: Color(0xFF34D399),
    carbs: Color(0xFF38BDF8),
    fat: Color(0xFFFBBF24),
    fats: Color(0xFFFBBF24),
    expenditure: Color(0xFFFF375F),
    trendWeight: Color(0xFFF5F5F7),
    calmOverBudget: Color(0xFF818CF8),
    chipBackground: Color(0xFF2C2C2E),
    chipBorder: Color(0xFF3A3A3C),
    neutralInfo: Color(0xFFD1D1D6),
    success: Color(0xFF30D158),
    warning: Color(0xFFFFD60A),
    errorText: Color(0xFFFF6482),
    dockBackground: Color(0xCC1C1C1E),
    dockBorder: Color(0x1FFFFFFF),
  );

  @override
  SiqueColors copyWith({
    Color? background,
    Color? surface,
    Color? cardSurface,
    Color? cardElevated,
    Color? cardBorder,
    Color? specularHighlightTop,
    Color? specularHighlightBottom,
    Color? cardShadow,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textTertiary,
    Color? buttonBackground,
    Color? buttonText,
    Color? buttonForeground,
    Color? activeBlue,
    Color? activeBlueText,
    Color? accent,
    Color? accentStrong,
    Color? accentSoft,
    Color? calories,
    Color? caloriesSecondary,
    Color? protein,
    Color? carbs,
    Color? fat,
    Color? fats,
    Color? expenditure,
    Color? trendWeight,
    Color? calmOverBudget,
    Color? chipBackground,
    Color? chipBorder,
    Color? neutralInfo,
    Color? success,
    Color? warning,
    Color? errorText,
    Color? dockBackground,
    Color? dockBorder,
  }) {
    return SiqueColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      cardSurface: cardSurface ?? this.cardSurface,
      cardElevated: cardElevated ?? this.cardElevated,
      cardBorder: cardBorder ?? this.cardBorder,
      specularHighlightTop: specularHighlightTop ?? this.specularHighlightTop,
      specularHighlightBottom:
          specularHighlightBottom ?? this.specularHighlightBottom,
      cardShadow: cardShadow ?? this.cardShadow,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      textTertiary: textTertiary ?? this.textTertiary,
      buttonBackground: buttonBackground ?? this.buttonBackground,
      buttonText: buttonText ?? this.buttonText,
      buttonForeground: buttonForeground ?? this.buttonForeground,
      activeBlue: activeBlue ?? this.activeBlue,
      activeBlueText: activeBlueText ?? this.activeBlueText,
      accent: accent ?? this.accent,
      accentStrong: accentStrong ?? this.accentStrong,
      accentSoft: accentSoft ?? this.accentSoft,
      calories: calories ?? this.calories,
      caloriesSecondary: caloriesSecondary ?? this.caloriesSecondary,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      fats: fats ?? this.fats,
      expenditure: expenditure ?? this.expenditure,
      trendWeight: trendWeight ?? this.trendWeight,
      calmOverBudget: calmOverBudget ?? this.calmOverBudget,
      chipBackground: chipBackground ?? this.chipBackground,
      chipBorder: chipBorder ?? this.chipBorder,
      neutralInfo: neutralInfo ?? this.neutralInfo,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      errorText: errorText ?? this.errorText,
      dockBackground: dockBackground ?? this.dockBackground,
      dockBorder: dockBorder ?? this.dockBorder,
    );
  }

  @override
  SiqueColors lerp(ThemeExtension<SiqueColors>? other, double t) {
    if (other is! SiqueColors) {
      return this;
    }
    return SiqueColors(
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t) ?? cardSurface,
      cardElevated:
          Color.lerp(cardElevated, other.cardElevated, t) ?? cardElevated,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t) ?? cardBorder,
      specularHighlightTop:
          Color.lerp(specularHighlightTop, other.specularHighlightTop, t) ??
          specularHighlightTop,
      specularHighlightBottom:
          Color.lerp(
            specularHighlightBottom,
            other.specularHighlightBottom,
            t,
          ) ??
          specularHighlightBottom,
      cardShadow: Color.lerp(cardShadow, other.cardShadow, t) ?? cardShadow,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      textTertiary:
          Color.lerp(textTertiary, other.textTertiary, t) ?? textTertiary,
      buttonBackground:
          Color.lerp(buttonBackground, other.buttonBackground, t) ??
          buttonBackground,
      buttonText: Color.lerp(buttonText, other.buttonText, t) ?? buttonText,
      buttonForeground:
          Color.lerp(buttonForeground, other.buttonForeground, t) ??
          buttonForeground,
      activeBlue: Color.lerp(activeBlue, other.activeBlue, t) ?? activeBlue,
      activeBlueText:
          Color.lerp(activeBlueText, other.activeBlueText, t) ?? activeBlueText,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentStrong:
          Color.lerp(accentStrong, other.accentStrong, t) ?? accentStrong,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t) ?? accentSoft,
      calories: Color.lerp(calories, other.calories, t) ?? calories,
      caloriesSecondary:
          Color.lerp(caloriesSecondary, other.caloriesSecondary, t) ??
          caloriesSecondary,
      protein: Color.lerp(protein, other.protein, t) ?? protein,
      carbs: Color.lerp(carbs, other.carbs, t) ?? carbs,
      fat: Color.lerp(fat, other.fat, t) ?? fat,
      fats: Color.lerp(fats, other.fats, t) ?? fats,
      expenditure: Color.lerp(expenditure, other.expenditure, t) ?? expenditure,
      trendWeight: Color.lerp(trendWeight, other.trendWeight, t) ?? trendWeight,
      calmOverBudget:
          Color.lerp(calmOverBudget, other.calmOverBudget, t) ?? calmOverBudget,
      chipBackground:
          Color.lerp(chipBackground, other.chipBackground, t) ?? chipBackground,
      chipBorder: Color.lerp(chipBorder, other.chipBorder, t) ?? chipBorder,
      neutralInfo: Color.lerp(neutralInfo, other.neutralInfo, t) ?? neutralInfo,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      errorText: Color.lerp(errorText, other.errorText, t) ?? errorText,
      dockBackground:
          Color.lerp(dockBackground, other.dockBackground, t) ?? dockBackground,
      dockBorder: Color.lerp(dockBorder, other.dockBorder, t) ?? dockBorder,
    );
  }
}

/// Convenience extension on [BuildContext] to access [SiqueColors].
extension SiqueColorsX on BuildContext {
  /// Returns the nearest [SiqueColors], defaulting to [SiqueColors.dark].
  SiqueColors get sc =>
      Theme.of(this).extension<SiqueColors>() ?? SiqueColors.dark;
}
