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
                  action: SnackBarAction(
                    label: 'Undo',
                    onPressed: () {},
                  ),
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
  });
}
