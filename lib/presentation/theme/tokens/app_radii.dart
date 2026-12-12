import 'package:flutter/material.dart';

/// Centralized corner radius tokens for the Sique Clean-Room Design System.
///
/// Standardizes component rounding from micro tags and badges to pill buttons.
class AppRadii {
  AppRadii._();

  // ===========================================================================
  // Corner Radius Tokens
  // ===========================================================================

  /// 8.0 logical pixels. Small tags, status chips, and micro badges.
  static const double sm = 8.0;

  /// 12.0 logical pixels. Form inputs, secondary buttons, and mini cards.
  static const double md = 12.0;

  /// 16.0 logical pixels. Standard cards, dialogs, and primary containers.
  static const double lg = 16.0;

  /// 20.0 logical pixels. Tactile bouncy cards and prominent sheets.
  static const double xl = 20.0;

  /// 999.0 logical pixels. Pill buttons, search bars, and circular indicators.
  static const double pill = 999.0;

  // ===========================================================================
  // BorderRadius Tokens
  // ===========================================================================

  static const BorderRadius smBorderRadius =
      BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdBorderRadius =
      BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgBorderRadius =
      BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlBorderRadius =
      BorderRadius.all(Radius.circular(xl));
  static const BorderRadius pillBorderRadius =
      BorderRadius.all(Radius.circular(pill));

  /// Semantic BorderRadius Aliases
  static const BorderRadius card = lgBorderRadius;
  static const BorderRadius cardLarge = xlBorderRadius;
  static const BorderRadius button = mdBorderRadius;
  static const BorderRadius pillShape = pillBorderRadius;

  // ===========================================================================
  // Sheet Top Rounded BorderRadius Tokens
  // ===========================================================================

  static const BorderRadius topXlBorderRadius = BorderRadius.vertical(
    top: Radius.circular(xl),
  );
}
