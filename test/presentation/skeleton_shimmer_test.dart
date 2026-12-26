import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/widgets/sique_shimmer.dart';

void main() {
  group('SiqueShimmer Obsidian Skeleton Loader Tests', () {
    testWidgets(
      'SiqueShimmer renders animated LinearGradient when motion enabled',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: SiqueShimmer(width: 184, height: 24)),
          ),
        );

        final container = tester.widget<Container>(find.byType(Container));
        final decoration = container.decoration as BoxDecoration;
        expect(decoration.gradient, isA<LinearGradient>());
        expect(container.constraints?.maxWidth, equals(184));
        expect(container.constraints?.maxHeight, equals(24));
      },
    );

    testWidgets(
      'SiqueShimmer respects MediaQuery.disableAnimationsOf for reduced motion',
      (tester) async {
        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Scaffold(body: SiqueShimmer(width: 120, height: 32)),
            ),
          ),
        );

        final container = tester.widget<Container>(find.byType(Container));
        final decoration = container.decoration as BoxDecoration;
        expect(decoration.gradient, isNull);
        expect(decoration.color, equals(SiqueColors.dark.cardElevated));
      },
    );

    testWidgets('SiqueShimmer accepts custom borderRadius and colors', (
      tester,
    ) async {
      final customRadius = BorderRadius.circular(18);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: SiqueShimmer(
                width: 100,
                height: 48,
                borderRadius: customRadius,
                baseColor: Colors.grey.shade900,
              ),
            ),
          ),
        ),
      );

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.borderRadius, equals(customRadius));
      expect(decoration.color, equals(Colors.grey.shade900));
    });
  });
}
