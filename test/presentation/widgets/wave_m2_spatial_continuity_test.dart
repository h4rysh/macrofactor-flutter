import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/food/best_match_food_card.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';

Widget _wrap(Widget child, {bool disableAnimations = false}) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  testWidgets('showSiqueDialog opens and dismisses cleanly', (tester) async {
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => ElevatedButton(
            onPressed: () {
              showSiqueDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Confirm'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm'), findsNothing);
  });

  testWidgets('showSiqueDialog bypasses transition under disableAnimations', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => ElevatedButton(
            onPressed: () {
              showSiqueDialog<void>(
                context: context,
                builder: (ctx) => const AlertDialog(title: Text('Instant')),
              );
            },
            child: const Text('Open'),
          ),
        ),
        disableAnimations: true,
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    expect(find.text('Instant'), findsOneWidget);
  });

  testWidgets(
    'showSiqueSnackBar clears all queued toasts and sets dock margin',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                showSiqueSnackBar(context, 'One', aboveDock: true);
                showSiqueSnackBar(context, 'Two', aboveDock: true);
                showSiqueSnackBar(context, 'Three', aboveDock: true);
              },
              child: const Text('Spam'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Spam'));
      await tester.pump();
      expect(find.text('One'), findsOneWidget);
      expect(find.text('Two'), findsOneWidget);
      expect(find.text('Three'), findsOneWidget);
      final toast = tester.widget<SiqueToastCard>(
        find.byType(SiqueToastCard).last,
      );
      expect(toast.bottomMargin, kSiqueDockSnackBarBottomMargin);
      dismissSiqueSnackBars();
      await tester.pump();
    },
  );

  testWidgets('BestMatchFoodCard wraps + badge in SiquePopBadge', (
    tester,
  ) async {
    const food = FoodItem(
      id: 1,
      uuid: 'egg_whole',
      name: 'Whole Egg',
      aliases: 'anda, boiled egg',
      category: 'Egg',
      region: 'India',
      source: 'IFCT',
      caloriesPer100g: 155,
      proteinPer100g: 13,
      carbsPer100g: 1.1,
      fatPer100g: 11,
      fiberPer100g: 0,
      iconSvg: '',
    );

    await tester.pumpWidget(
      _wrap(
        BestMatchFoodCard(
          food: food,
          isStaged: false,
          stagedCount: 0,
          onTap: () {},
          onQuickStage: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SiquePopBadge), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        BestMatchFoodCard(
          food: food,
          isStaged: true,
          stagedCount: 2,
          onTap: () {},
          onQuickStage: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2×'), findsOneWidget);
  });
}
