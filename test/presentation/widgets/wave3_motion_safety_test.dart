import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_shimmer.dart';

void main() {
  testWidgets('SiqueShimmer settles cleanly in widget tests without timeout',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          body: SiqueShimmer(width: 120, height: 20),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SiqueShimmer), findsOneWidget);
  });
}
