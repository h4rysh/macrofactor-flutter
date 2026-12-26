import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_logo_mark.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';

void main() {
  Widget wrap(
    Widget child, {
    bool dark = true,
    bool disableAnimations = false,
  }) {
    return MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('SiqueLogoMark & SiqueWordmark', () {
    testWidgets(
      'renders static logo mark with semantics in light & dark mode',
      (tester) async {
        await tester.pumpWidget(
          wrap(const SiqueLogoMark(size: 64), dark: false),
        );
        expect(find.bySemanticsLabel('Sique logo'), findsOneWidget);

        await tester.pumpWidget(
          wrap(const SiqueLogoMark(size: 64), dark: true),
        );
        expect(find.bySemanticsLabel('Sique logo'), findsOneWidget);
      },
    );

    testWidgets('animated logo settles cleanly in tests and reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const SiqueLogoMark(size: 72, animated: true)),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Sique logo'), findsOneWidget);

      await tester.pumpWidget(
        wrap(
          const SiqueLogoMark(size: 72, animated: true),
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Sique logo'), findsOneWidget);
    });

    testWidgets('SiqueWordmark renders lowercase sique with excluded mark', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const SiqueWordmark()));
      expect(find.text('sique'), findsOneWidget);
      expect(find.bySemanticsLabel('Sique logo'), findsNothing);
    });
  });

  group('Stitch v2 Motion Primitives', () {
    testWidgets('SiquePulseDot settles cleanly and respects reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const SiquePulseDot(color: Colors.green)));
      await tester.pumpAndSettle();
      expect(find.byType(SiquePulseDot), findsOneWidget);

      await tester.pumpWidget(
        wrap(const SiquePulseDot(color: Colors.green), disableAnimations: true),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SiquePulseDot), findsOneWidget);
    });

    testWidgets('SiqueNumberTick bounces cleanly when valueKey changes', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const SiqueNumberTick(valueKey: 74.2, child: Text('74.2'))),
      );
      await tester.pump();
      expect(find.text('74.2'), findsOneWidget);

      await tester.pumpWidget(
        wrap(const SiqueNumberTick(valueKey: 74.3, child: Text('74.3'))),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('74.3'), findsOneWidget);
    });

    testWidgets(
      'SiqueAnimatedBar exposes semantics for horizontal & vertical',
      (tester) async {
        await tester.pumpWidget(
          wrap(
            const SizedBox(
              width: 200,
              child: SiqueAnimatedBar(
                fraction: 0.64,
                color: Colors.green,
                trackColor: Colors.grey,
                semanticLabel: 'Goal progress',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final hSemantics = tester.getSemantics(find.byType(SiqueAnimatedBar));
        expect(hSemantics.label, 'Goal progress');
        expect(hSemantics.value, '64%');

        await tester.pumpWidget(
          wrap(
            const SizedBox(
              height: 120,
              child: SiqueAnimatedBar(
                fraction: 0.5,
                axis: Axis.vertical,
                color: Colors.green,
                trackColor: Colors.grey,
                semanticLabel: 'Daily split',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final vSemantics = tester.getSemantics(find.byType(SiqueAnimatedBar));
        expect(vSemantics.label, 'Daily split');
        expect(vSemantics.value, '50%');
      },
    );

    testWidgets('SiquePopBadge settles cleanly in normal and reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const SiquePopBadge(child: Text('1x'))));
      await tester.pumpAndSettle();
      expect(find.text('1x'), findsOneWidget);

      await tester.pumpWidget(
        wrap(const SiquePopBadge(child: Text('2x')), disableAnimations: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('2x'), findsOneWidget);
    });
  });
}
