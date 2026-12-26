import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_animated_row.dart';
import 'package:sique/presentation/widgets/sique_celebration.dart';
import 'package:sique/presentation/widgets/sique_morph_icon.dart';
import 'package:sique/presentation/widgets/sique_sliding_segment.dart';

void main() {
  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: Center(
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    );
  }

  group('Wave M1 Living Motion Primitives', () {
    testWidgets('SiqueSlidingSegment switches on tap and drag', (tester) async {
      var selected = 'a';
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) {
              return SiqueSlidingSegment<String>(
                options: const [
                  SiqueSegmentOption(value: 'a', label: 'Day'),
                  SiqueSegmentOption(value: 'b', label: 'Week'),
                  SiqueSegmentOption(value: 'c', label: 'Month'),
                ],
                selected: selected,
                onChanged: (next) => setState(() => selected = next),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();
      expect(selected, 'c');

      await tester.drag(
        find.byType(SiqueSlidingSegment<String>),
        const Offset(-180, 0),
      );
      await tester.pumpAndSettle();
      expect(selected, isNot('c'));
    });

    testWidgets('SiqueSlidingSegment snaps instantly under reduced motion', (
      tester,
    ) async {
      var selected = false;
      await tester.pumpWidget(
        wrap(
          disableAnimations: true,
          StatefulBuilder(
            builder: (context, setState) {
              return SiqueSlidingSegment<bool>(
                options: const [
                  SiqueSegmentOption(value: false, label: 'kg'),
                  SiqueSegmentOption(value: true, label: 'lbs'),
                ],
                selected: selected,
                onChanged: (next) => setState(() => selected = next),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('lbs'));
      await tester.pump();
      expect(selected, isTrue);
    });

    testWidgets(
      'SiqueMorphIcon swaps icon smoothly and supports reduced motion',
      (tester) async {
        await tester.pumpWidget(
          wrap(const SiqueMorphIcon(icon: Icons.add_rounded)),
        );
        expect(find.byIcon(Icons.add_rounded), findsOneWidget);

        await tester.pumpWidget(
          wrap(const SiqueMorphIcon(icon: Icons.check_rounded)),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);

        await tester.pumpWidget(
          wrap(
            disableAnimations: true,
            const SiqueMorphIcon(icon: Icons.close_rounded),
          ),
        );
        await tester.pump();
        expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      },
    );

    testWidgets('SiqueAnimatedRow expands and collapses cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const SiqueAnimatedRow(visible: true, child: Text('Visible Row'))),
      );
      await tester.pumpAndSettle();
      expect(find.text('Visible Row'), findsOneWidget);

      await tester.pumpWidget(
        wrap(
          const SiqueAnimatedRow(visible: false, child: Text('Visible Row')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Visible Row'), findsNothing);
    });

    testWidgets(
      'SiqueCelebrationConfetti settles cleanly and hides under reduced motion',
      (tester) async {
        await tester.pumpWidget(wrap(const SiqueCelebrationConfetti()));
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.descendant(
            of: find.byType(SiqueCelebrationConfetti),
            matching: find.byType(CustomPaint),
          ),
          findsOneWidget,
        );
        await tester.pumpAndSettle();

        await tester.pumpWidget(
          wrap(disableAnimations: true, const SiqueCelebrationConfetti()),
        );
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(SiqueCelebrationConfetti),
            matching: find.byType(CustomPaint),
          ),
          findsNothing,
        );
      },
    );
  });
}
