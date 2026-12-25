import 'package:flutter_test/flutter_test.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final recorded = <String>[];

  setUp(() {
    recorded.clear();
    AppHaptics.resetDetentThrottleForTest();
    AppHaptics.testHook = recorded.add;
  });

  tearDown(() {
    AppHaptics.testHook = null;
  });

  test('AppHaptics.trigger routes every SiqueHaptic intent to expected pattern',
      () async {
    await AppHaptics.trigger(SiqueHaptic.none);
    await AppHaptics.trigger(SiqueHaptic.selection);
    await AppHaptics.trigger(SiqueHaptic.detent);
    await AppHaptics.trigger(SiqueHaptic.light);
    await AppHaptics.trigger(SiqueHaptic.medium);
    await AppHaptics.trigger(SiqueHaptic.heavy);
    await AppHaptics.trigger(SiqueHaptic.thresholdSnap);
    await AppHaptics.trigger(SiqueHaptic.success);
    await AppHaptics.trigger(SiqueHaptic.milestoneBloom);
    await AppHaptics.trigger(SiqueHaptic.warning);

    expect(recorded, [
      'selection',
      'detent',
      'light',
      'medium',
      'heavy',
      'thresholdSnap',
      'success',
      'milestoneBloom',
      'warning',
    ]);
  });

  test('AppHaptics.detent throttles rapid bursts within minInterval', () async {
    await AppHaptics.detent(minInterval: const Duration(milliseconds: 40));
    await AppHaptics.detent(minInterval: const Duration(milliseconds: 40));
    await AppHaptics.detent(minInterval: const Duration(milliseconds: 40));
    expect(recorded, ['detent']);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    await AppHaptics.detent(minInterval: const Duration(milliseconds: 40));
    expect(recorded, ['detent', 'detent']);
  });

  test('AppHaptics absorbs unexpected errors gracefully without throwing',
      () async {
    AppHaptics.testHook = null;
    await expectLater(AppHaptics.thresholdSnap(), completes);
    await expectLater(AppHaptics.milestoneBloom(), completes);
    await expectLater(AppHaptics.warningFeedback(), completes);
  });
}
