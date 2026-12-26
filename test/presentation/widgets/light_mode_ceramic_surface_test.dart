import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/more_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

void main() {
  test('SiqueColors.light uses Crisp Ceramic / Porcelain tokens', () {
    expect(SiqueColors.light.background, const Color(0xFFECEEF2));
    expect(SiqueColors.light.cardSurface, const Color(0xFFFFFFFF));
    expect(SiqueColors.light.cardElevated, const Color(0xFFF1F3F7));
    expect(SiqueColors.light.cardBorder, const Color(0xFFD2D6DF));
    expect(SiqueColors.light.dockBorder, const Color(0xFFD2D6DF));
    expect(SiqueColors.light.cardShadow, const Color(0x10000000));
  });

  testWidgets(
    'SiqueTonalCard renders 3-stop porcelain gradient, 1.0px outline, and tight shadow in light mode',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SiqueTonalCard(child: Text('Ceramic Card')),
          ),
        ),
      );

      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(SiqueTonalCard),
              matching: find.byType(Container),
            )
            .first,
      );
      final decoration = container.decoration! as BoxDecoration;
      final gradient = decoration.gradient! as LinearGradient;
      final border = decoration.border! as Border;

      expect(gradient.colors.length, 3);
      expect(gradient.colors.first, SiqueColors.light.cardSurface);
      expect(gradient.colors.last, SiqueColors.light.cardElevated);
      expect(border.top.color, SiqueColors.light.cardBorder);
      expect(border.top.width, 1.0);
      expect(decoration.boxShadow!.first.blurRadius, 3);
      expect(decoration.boxShadow!.last.blurRadius, 8);
    },
  );

  testWidgets('MoreScreen grouped sections use SiqueTonalCard in light mode', (
    tester,
  ) async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MoreScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SiqueTonalCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
