import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';

void main() {
  tearDown(resetSiqueToastStackForTesting);

  testWidgets(
    'showSiqueSnackBar with navigator.context renders overlay SiqueToastCard and auto-dismisses',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  final navigator = Navigator.of(context);
                  showSiqueSnackBar(
                    navigator.context,
                    'Deleted weight log for 2026-12-25',
                    aboveDock: true,
                    duration: const Duration(seconds: 5),
                    action: SnackBarAction(label: 'Undo', onPressed: () {}),
                  );
                },
                child: const Text('Delete'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Delete'));
      await tester.pump();

      expect(find.byType(SiqueToastCard), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Deleted weight log for 2026-12-25'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(find.byType(SiqueToastCard), findsNothing);
    },
  );

  testWidgets(
    'dismissing earlier toast does not throw RangeError when later toast dismisses',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  ElevatedButton(
                    onPressed: () => showSiqueSnackBar(
                      context,
                      'First toast',
                      duration: const Duration(seconds: 2),
                    ),
                    child: const Text('Show 1'),
                  ),
                  ElevatedButton(
                    onPressed: () => showSiqueSnackBar(
                      context,
                      'Second toast',
                      duration: const Duration(seconds: 4),
                    ),
                    child: const Text('Show 2'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show 1'));
      await tester.pump();
      await tester.tap(find.text('Show 2'));
      await tester.pump();

      expect(find.text('First toast'), findsOneWidget);
      expect(find.text('Second toast'), findsOneWidget);

      // First toast timer fires at 2s, shrinking entries from length 2 -> 1.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      expect(find.text('First toast'), findsNothing);
      expect(find.text('Second toast'), findsOneWidget);

      // Second toast timer fires at 4s — previously threw RangeError on index 1.
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(find.byType(SiqueToastCard), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
