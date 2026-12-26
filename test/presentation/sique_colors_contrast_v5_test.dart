import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_page_route.dart';

double _relativeLuminance(Color color) {
  double linearize(double c) =>
      c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linearize(color.r) +
      0.7152 * linearize(color.g) +
      0.0722 * linearize(color.b);
}

double _contrastRatio(Color fg, Color bg) {
  final l1 = _relativeLuminance(fg);
  final l2 = _relativeLuminance(bg);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

void main() {
  group('SiqueColors v5 hierarchy, contrast & dock translucency', () {
    test(
      'textMuted is visually differentiated from textSecondary in both themes',
      () {
        expect(
          SiqueColors.light.textMuted,
          isNot(equals(SiqueColors.light.textSecondary)),
        );
        expect(
          SiqueColors.dark.textMuted,
          isNot(equals(SiqueColors.dark.textSecondary)),
        );
      },
    );

    test(
      'all text tokens meet WCAG AA >= 4.5:1 on background and cardSurface',
      () {
        for (final entry in {
          'Light': SiqueColors.light,
          'Dark': SiqueColors.dark,
        }.entries) {
          final sc = entry.value;
          final textTokens = {
            'textPrimary': sc.textPrimary,
            'textSecondary': sc.textSecondary,
            'textMuted': sc.textMuted,
          };
          final surfaces = {
            'background': sc.background,
            'cardSurface': sc.cardSurface,
            'cardElevated': sc.cardElevated,
          };
          for (final t in textTokens.entries) {
            for (final s in surfaces.entries) {
              final ratio = _contrastRatio(t.value, s.value);
              expect(
                ratio,
                greaterThanOrEqualTo(4.5),
                reason:
                    '${entry.key} ${t.key} on ${s.key}: ${ratio.toStringAsFixed(2)}:1',
              );
            }
          }
        }
      },
    );

    test('light-mode macro tokens meet WCAG AA >= 4.5:1 on surfaces', () {
      const sc = SiqueColors.light;
      final macros = {'protein': sc.protein, 'carbs': sc.carbs, 'fat': sc.fat};
      final surfaces = {
        'cardSurface': sc.cardSurface,
        'cardElevated': sc.cardElevated,
        'chipBackground': sc.chipBackground,
      };
      for (final m in macros.entries) {
        for (final s in surfaces.entries) {
          final ratio = _contrastRatio(m.value, s.value);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: 'Light ${m.key} on ${s.key}: ${ratio.toStringAsFixed(2)}:1',
          );
        }
      }
    });

    test(
      'dockBackground uses Crisp Ceramic alpha translucency in both themes',
      () {
        expect(SiqueColors.light.dockBackground.a, closeTo(0.90, 0.02));
        expect(SiqueColors.dark.dockBackground.a, closeTo(0.80, 0.02));
      },
    );

    test(
      'AppTheme uses errorText for errorBorder and accent for bottom nav',
      () {
        for (final pair in [
          (AppTheme.lightTheme, SiqueColors.light),
          (AppTheme.darkTheme, SiqueColors.dark),
        ]) {
          final theme = pair.$1;
          final sc = pair.$2;
          final errBorder =
              theme.inputDecorationTheme.errorBorder as OutlineInputBorder;
          final focusedErrBorder =
              theme.inputDecorationTheme.focusedErrorBorder
                  as OutlineInputBorder;
          expect(errBorder.borderSide.color, sc.errorText);
          expect(focusedErrBorder.borderSide.color, sc.errorText);
          expect(theme.bottomNavigationBarTheme.selectedItemColor, sc.accent);
          expect(
            theme.pageTransitionsTheme.builders[TargetPlatform.iOS],
            isA<SiquePageTransitionsBuilder>(),
          );
          expect(
            theme.pageTransitionsTheme.builders[TargetPlatform.macOS],
            isA<SiquePageTransitionsBuilder>(),
          );
        }
      },
    );
  });
}
