import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/validation/domain_validator.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_sliding_segment.dart';
import 'package:sique/utils/unit_formatter.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';

/// Physical Stats card displaying weight, height, and age metrics with quick edit dialogs.
class PhysicalStatsCard extends ConsumerWidget {
  const PhysicalStatsCard({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final useLbs = ref.watch(useImperialUnitsProvider);
    final unit = UnitFormatter.weightUnit(useLbs: useLbs);
    final currentDisp = useLbs
        ? UnitFormatter.kgToLbs(profile.currentWeightKg)
        : profile.currentWeightKg;
    final targetDisp = useLbs
        ? UnitFormatter.kgToLbs(profile.targetWeightKg)
        : profile.targetWeightKg;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.fitness_center_rounded,
                size: 20,
                color: context.sc.activeBlue,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Physical Stats',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: InkWell(
                  onTap: () => _showAgeSexDialog(context, ref),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: context.sc.cardElevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: context.sc.cardBorder,
                        width: 0.6,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${profile.age} yrs • ${profile.isMale ? "Male" : "Female"}',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.sc.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.edit_outlined,
                            size: 12,
                            color: context.sc.activeBlue,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  context: context,
                  label: 'Current Weight',
                  value: '${currentDisp.toStringAsFixed(1)} $unit',
                  onTap: () => _showWeightDialog(context, ref, useLbs: useLbs),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricTile(
                  context: context,
                  label: 'Target Weight',
                  value: '${targetDisp.toStringAsFixed(1)} $unit',
                  onTap: () =>
                      _showTargetWeightDialog(context, ref, useLbs: useLbs),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricTile(
                  context: context,
                  label: 'Height',
                  value: UnitFormatter.formatHeight(
                    profile.heightCm,
                    useImperial: useLbs,
                  ),
                  onTap: () =>
                      _showHeightDialog(context, ref, useImperial: useLbs),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required BuildContext context,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: context.sc.cardElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.sc.cardBorder),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(fontSize: 11, color: context.sc.textSecondary),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showWeightDialog(
    BuildContext context,
    WidgetRef ref, {
    required bool useLbs,
  }) {
    final unit = UnitFormatter.weightUnit(useLbs: useLbs);
    final displayInit = useLbs
        ? UnitFormatter.kgToLbs(profile.currentWeightKg)
        : profile.currentWeightKg;
    String? errorText;
    showSiqueDialog<void>(
      context: context,
      builder: (ctx) => _DialogControllerScope(
        initialTexts: [displayInit.toStringAsFixed(1)],
        builder: (ctx, ctrls) {
          final controller = ctrls[0];
          return StatefulBuilder(
            builder: (ctx, setDialogState) => AlertDialog(
              backgroundColor: context.sc.cardSurface,
              title: Text(
                'Update Current Weight',
                style: TextStyle(color: context.sc.textPrimary),
              ),
              content: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d*')),
                    LengthLimitingTextInputFormatter(7),
                  ],
                  autofocus: true,
                  style: TextStyle(color: context.sc.textPrimary),
                  onChanged: (_) {
                    if (errorText != null) {
                      setDialogState(() => errorText = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Current Weight ($unit)',
                    labelStyle: TextStyle(color: context.sc.textSecondary),
                    suffixText: unit,
                    errorText: errorText,
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    final raw = double.tryParse(
                      controller.text.trim().replaceAll(',', '.'),
                    );
                    final valKg = raw == null
                        ? null
                        : (useLbs ? UnitFormatter.lbsToKg(raw) : raw);
                    if (valKg == null || valKg < 20.0 || valKg > 350.0) {
                      setDialogState(() {
                        errorText = useLbs
                            ? 'Enter a weight between 44.1 and 771.6 lbs'
                            : 'Enter a weight between 20.0 and 350.0 kg';
                      });
                      return;
                    }
                    ref
                        .read(userProfileProvider.notifier)
                        .updateProfile(
                          profile.copyWith(currentWeightKg: valKg),
                        );
                    final todayStr = DateFormat(
                      'yyyy-MM-dd',
                    ).format(ref.read(clockProvider)());
                    ref
                        .read(weightLogsProvider.notifier)
                        .logWeight(todayStr, valKg, null);
                    Navigator.of(ctx).pop();
                  },
                  child: Text(
                    'Save changes',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.sc.activeBlueText,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showTargetWeightDialog(
    BuildContext context,
    WidgetRef ref, {
    required bool useLbs,
  }) {
    final unit = UnitFormatter.weightUnit(useLbs: useLbs);
    final displayInit = useLbs
        ? UnitFormatter.kgToLbs(profile.targetWeightKg)
        : profile.targetWeightKg;
    String? errorText;
    showSiqueDialog<void>(
      context: context,
      builder: (ctx) => _DialogControllerScope(
        initialTexts: [displayInit.toStringAsFixed(1)],
        builder: (ctx, ctrls) {
          final controller = ctrls[0];
          return StatefulBuilder(
            builder: (ctx, setDialogState) => AlertDialog(
              backgroundColor: context.sc.cardSurface,
              title: Text(
                'Update Target Weight',
                style: TextStyle(color: context.sc.textPrimary),
              ),
              content: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d*')),
                    LengthLimitingTextInputFormatter(7),
                  ],
                  autofocus: true,
                  style: TextStyle(color: context.sc.textPrimary),
                  onChanged: (_) {
                    if (errorText != null) {
                      setDialogState(() => errorText = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Target Weight ($unit)',
                    labelStyle: TextStyle(color: context.sc.textSecondary),
                    suffixText: unit,
                    errorText: errorText,
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    final raw = double.tryParse(
                      controller.text.trim().replaceAll(',', '.'),
                    );
                    final valKg = raw == null
                        ? null
                        : (useLbs ? UnitFormatter.lbsToKg(raw) : raw);
                    if (valKg == null) {
                      setDialogState(() {
                        errorText = 'Enter a valid target weight ($unit)';
                      });
                      return;
                    }
                    final v = DomainValidator.validateTargetWeight(
                      targetWeightKg: valKg,
                      heightCm: profile.heightCm,
                      goalType: profile.goalType,
                      useImperial: useLbs,
                    );
                    if (v.isValid) {
                      ref
                          .read(userProfileProvider.notifier)
                          .updateProfile(
                            profile.copyWith(targetWeightKg: valKg),
                          );
                      Navigator.of(ctx).pop();
                    } else {
                      setDialogState(() {
                        errorText = v.errorMessage ?? 'Invalid target weight';
                      });
                    }
                  },
                  child: Text(
                    'Save changes',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.sc.activeBlueText,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showHeightDialog(
    BuildContext context,
    WidgetRef ref, {
    bool useImperial = false,
  }) {
    final imperial = UnitFormatter.cmToFeetInches(profile.heightCm);
    String? errorText;
    showSiqueDialog<void>(
      context: context,
      builder: (ctx) => _DialogControllerScope(
        initialTexts: [
          profile.heightCm.toStringAsFixed(0),
          imperial.feet.toString(),
          imperial.inches.round().toString(),
        ],
        builder: (ctx, ctrls) {
          final cmController = ctrls[0];
          final ftController = ctrls[1];
          final inController = ctrls[2];
          return StatefulBuilder(
            builder: (ctx, setDialogState) => AlertDialog(
              backgroundColor: context.sc.cardSurface,
              title: Text(
                'Update Height',
                style: TextStyle(color: context.sc.textPrimary),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (useImperial)
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: ftController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(1),
                              ],
                              autofocus: true,
                              style: TextStyle(color: context.sc.textPrimary),
                              onChanged: (_) {
                                if (errorText != null) {
                                  setDialogState(() => errorText = null);
                                }
                              },
                              decoration: InputDecoration(
                                labelText: 'Feet',
                                labelStyle: TextStyle(
                                  color: context.sc.textSecondary,
                                ),
                                suffixText: 'ft',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: inController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(2),
                              ],
                              style: TextStyle(color: context.sc.textPrimary),
                              onChanged: (_) {
                                if (errorText != null) {
                                  setDialogState(() => errorText = null);
                                }
                              },
                              decoration: InputDecoration(
                                labelText: 'Inches',
                                labelStyle: TextStyle(
                                  color: context.sc.textSecondary,
                                ),
                                suffixText: 'in',
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      TextField(
                        controller: cmController,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(3),
                        ],
                        autofocus: true,
                        style: TextStyle(color: context.sc.textPrimary),
                        onChanged: (_) {
                          if (errorText != null) {
                            setDialogState(() => errorText = null);
                          }
                        },
                        decoration: InputDecoration(
                          labelText: UnitFormatter.heightLabel(),
                          labelStyle: TextStyle(
                            color: context.sc.textSecondary,
                          ),
                          suffixText: UnitFormatter.heightUnit(),
                        ),
                      ),
                    if (errorText != null) ...[
                      const SizedBox(height: 8),
                      Semantics(
                        container: true,
                        liveRegion: true,
                        child: Text(
                          errorText!,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.sc.errorText,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    double? val;
                    if (useImperial) {
                      final ft = int.tryParse(ftController.text.trim());
                      final inches =
                          int.tryParse(inController.text.trim()) ?? 0;
                      if (ft != null && inches >= 0 && inches <= 11) {
                        val = UnitFormatter.feetInchesToCm(
                          ft,
                          inches.toDouble(),
                        );
                      }
                    } else {
                      val = double.tryParse(cmController.text.trim());
                    }
                    if (val == null || val <= 80 || val >= 260) {
                      setDialogState(() {
                        errorText = useImperial
                            ? 'Enter a height between 2 ft 8 in and 8 ft 6 in'
                            : 'Enter a height between 81 and 259 cm';
                      });
                      return;
                    }
                    ref
                        .read(userProfileProvider.notifier)
                        .updateProfile(profile.copyWith(heightCm: val));
                    Navigator.of(ctx).pop();
                  },
                  child: Text(
                    'Save changes',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.sc.activeBlueText,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showAgeSexDialog(BuildContext context, WidgetRef ref) {
    final profile = ref.read(userProfileProvider);
    var isMale = profile.isMale;
    String? errorText;

    showSiqueDialog<void>(
      context: context,
      builder: (ctx) => _DialogControllerScope(
        initialTexts: [profile.age.toString()],
        builder: (ctx, ctrls) {
          final ageController = ctrls[0];
          return StatefulBuilder(
            builder: (ctx, setDialogState) => AlertDialog(
              backgroundColor: context.sc.cardSurface,
              title: Text(
                'Edit Age & Biological Sex',
                style: TextStyle(color: context.sc.textPrimary, fontSize: 18),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: ageController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      autofocus: true,
                      style: TextStyle(color: context.sc.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Age (years)',
                        labelStyle: TextStyle(color: context.sc.textSecondary),
                        errorText: errorText,
                      ),
                      onChanged: (_) {
                        if (errorText != null) {
                          setDialogState(() => errorText = null);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Biological Sex (for baseline metabolism)',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.sc.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SiqueSlidingSegment<bool>(
                      options: const [
                        SiqueSegmentOption<bool>(value: true, label: 'Male'),
                        SiqueSegmentOption<bool>(value: false, label: 'Female'),
                      ],
                      selected: isMale,
                      onChanged: (next) {
                        setDialogState(() => isMale = next);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    final age = int.tryParse(ageController.text.trim());
                    if (age == null || age < 18 || age > 110) {
                      setDialogState(() {
                        errorText = 'Enter an age between 18 and 110';
                      });
                      return;
                    }
                    ref
                        .read(userProfileProvider.notifier)
                        .updateProfile(
                          profile.copyWith(age: age, isMale: isMale),
                        );
                    Navigator.of(ctx).pop();
                  },
                  child: Text(
                    'Save changes',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.sc.activeBlueText,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DialogControllerScope extends StatefulWidget {
  const _DialogControllerScope({
    required this.initialTexts,
    required this.builder,
  });

  final List<String> initialTexts;
  final Widget Function(
    BuildContext context,
    List<TextEditingController> controllers,
  )
  builder;

  @override
  State<_DialogControllerScope> createState() => _DialogControllerScopeState();
}

class _DialogControllerScopeState extends State<_DialogControllerScope> {
  late final List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = widget.initialTexts
        .map((t) => TextEditingController(text: t))
        .toList(growable: false);
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controllers);
}
