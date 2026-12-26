import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';
import '../../../domain/algorithms/coaching_engine.dart';
import '../../../domain/models/macro_program.dart';
import '../../../domain/models/user_profile.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// Interactive MacroFactor-grade customization sheet supporting both:
/// - Collaborative Mode: Locks Bayesian calorie budget while customizing Carb/Fat ratio,
///   day allocation pattern, and training days.
/// - Manual Mode: Direct full-control customization of calories, protein, carbs, and fat.
class CollaborativeMacroEditorSheet extends ConsumerStatefulWidget {
  const CollaborativeMacroEditorSheet({super.key, required this.mode});

  final ProgramMode mode;

  static Future<void> show(BuildContext context, {required ProgramMode mode}) {
    return showSiqueSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CollaborativeMacroEditorSheet(mode: mode),
    );
  }

  @override
  ConsumerState<CollaborativeMacroEditorSheet> createState() =>
      _CollaborativeMacroEditorSheetState();
}

class _CollaborativeMacroEditorSheetState
    extends ConsumerState<CollaborativeMacroEditorSheet> {
  // Collaborative state
  late double _carbSharePct;
  late DayAllocationType _allocationType;
  late Set<int> _workoutDays;

  // Manual state
  late TextEditingController _calCtrl;
  late TextEditingController _proteinCtrl;
  late TextEditingController _carbsCtrl;
  late TextEditingController _fatCtrl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final program = ref.read(weeklyMacroProgramProvider);
    final profile = ref.read(userProfileProvider);
    final rep = program.days.first;

    final nonProt = (rep.carbsGrams * 4.0) + (rep.fatGrams * 9.0);
    _carbSharePct = nonProt > 0
        ? ((rep.carbsGrams * 4.0) / nonProt).clamp(0.20, 0.80)
        : 0.55;
    _allocationType = program.allocationType;
    _workoutDays = Set<int>.from(program.workoutDays);

    _calCtrl = TextEditingController(
      text: (profile.customCalories ?? program.dailyAverageCalories)
          .round()
          .toString(),
    );
    _proteinCtrl = TextEditingController(
      text: (profile.customProteinGrams ?? rep.proteinGrams).round().toString(),
    );
    _carbsCtrl = TextEditingController(
      text: (profile.customCarbsGrams ?? rep.carbsGrams).round().toString(),
    );
    _fatCtrl = TextEditingController(
      text: (profile.customFatGrams ?? rep.fatGrams).round().toString(),
    );
  }

  @override
  void dispose() {
    _calCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    super.dispose();
  }

  double? _parseNum(String text) {
    final v = double.tryParse(text.trim().replaceAll(',', '.'));
    return (v != null && v.isFinite) ? v : null;
  }

  void _reconcileManualCaloriesFromMacros() {
    final p = _parseNum(_proteinCtrl.text) ?? 0;
    final c = _parseNum(_carbsCtrl.text) ?? 0;
    final f = _parseNum(_fatCtrl.text) ?? 0;
    final kcals = (p * 4.0) + (c * 4.0) + (f * 9.0);
    if (kcals > 0) {
      setState(() => _calCtrl.text = kcals.round().toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final isManual = widget.mode == ProgramMode.manual;
    final profile = ref.watch(userProfileProvider);
    final expenditure = ref.watch(expenditureStateProvider);
    final program = ref.watch(weeklyMacroProgramProvider);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final avgCals = CoachingEngine.calculateDailyAverageCalories(
      profile: profile.copyWith(clearCustom: true),
      expenditureKcal: expenditure.expenditureKcal,
      previousAvgCalories: program.dailyAverageCalories,
    );

    final previewMacros = CoachingEngine.computeDayMacros(
      calories: avgCals,
      weightKg: profile.currentWeightKg,
      style: program.style,
      proteinPref: profile.proteinPreference,
      carbShareOverride: _carbSharePct,
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        maxWidth: 640,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: sc.cardSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: sc.cardBorder, width: 0.8),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 18),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const ClampingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 10)),
                  Row(
                    children: [
                      Icon(
                        isManual ? Icons.edit_rounded : Icons.handshake_rounded,
                        color: sc.activeBlue,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isManual
                              ? 'Manual Macro & Calorie Override'
                              : 'Collaborative Budget Designer',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: sc.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          Icons.close_rounded,
                          color: sc.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isManual
                        ? 'Set your exact daily macro targets. Sique continues tracking your daily burn in the background.'
                        : 'Your energy budget (${avgCals.round()} kcal/day) is optimized by the expenditure engine. Fine-tune your carb-to-fat balance and high-day schedule below.',
                    style: TextStyle(
                      fontSize: 12,
                      color: sc.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (isManual)
                    _buildManualFields(profile.calorieFloor)
                  else
                    _buildCollaborativeControls(previewMacros),
                  if (_errorText != null) ...[
                    const SizedBox(height: 10),
                    Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        _errorText!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: sc.errorText,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Semantics(
                    button: true,
                    child: SiqueBouncy(
                      scaleDown: 0.96,
                      haptic: SiqueHaptic.none,
                      onTap: () async {
                        if (isManual) {
                          final calRaw = _parseNum(_calCtrl.text);
                          final pRaw = _parseNum(_proteinCtrl.text);
                          final cRaw = _parseNum(_carbsCtrl.text);
                          final fRaw = _parseNum(_fatCtrl.text);
                          if (calRaw == null ||
                              pRaw == null ||
                              cRaw == null ||
                              fRaw == null ||
                              calRaw < 800 ||
                              calRaw > 6500 ||
                              pRaw < 30 ||
                              fRaw < 15 ||
                              cRaw < 0) {
                            AppHaptics.warningFeedback();
                            AppSounds.errorKnock();
                            setState(() {
                              _errorText =
                                  'Enter valid targets: 800–6500 kcal, >=30g P, >=15g F, >=0g C.';
                            });
                            return;
                          }
                          if (calRaw < profile.calorieFloor) {
                            final confirmed = await showSiqueDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                backgroundColor: sc.cardSurface,
                                title: const Text('Below Safety Floor'),
                                content: Text(
                                  '${calRaw.round()} kcal is below your configured safety floor (${profile.calorieFloor.round()} kcal). Save anyway?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    style: TextButton.styleFrom(
                                      foregroundColor: sc.warning,
                                    ),
                                    child: const Text('Save Anyway'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed != true || !context.mounted) return;
                          }
                          if (_errorText != null) {
                            setState(() => _errorText = null);
                          }
                          AppHaptics.successFeedback();
                          AppSounds.weightSettle();
                          ref
                              .read(weeklyMacroProgramProvider.notifier)
                              .applyManualTargets(
                                calories: calRaw.clamp(800.0, 6500.0),
                                proteinGrams: pRaw.clamp(30.0, 600.0),
                                carbsGrams: cRaw.clamp(0.0, 1200.0),
                                fatGrams: fRaw.clamp(15.0, 400.0),
                              );
                        } else {
                          AppHaptics.successFeedback();
                          AppSounds.weightSettle();
                          ref
                              .read(weeklyMacroProgramProvider.notifier)
                              .applyCollaborativeCustomization(
                                carbSharePct: _carbSharePct,
                                allocationType: _allocationType,
                                workoutDays: _workoutDays,
                              );
                        }
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: sc.accent,
                          borderRadius: AppRadii.lgBorderRadius,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          isManual
                              ? 'Lock Manual Targets'
                              : 'Apply Collaborative Split',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: sc.buttonForeground,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollaborativeControls(MacroTarget preview) {
    final sc = context.sc;
    final fatSharePct = ((1.0 - _carbSharePct) * 100).round();
    final carbPct = (_carbSharePct * 100).round();
    const dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: sc.background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: sc.cardBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _MacroMini(
                label: 'Protein',
                value: '${preview.proteinGrams.round()}g',
                color: sc.protein,
              ),
              _MacroMini(
                label: 'Carbs',
                value: '${preview.carbsGrams.round()}g',
                color: sc.carbs,
              ),
              _MacroMini(
                label: 'Fat',
                value: '${preview.fatGrams.round()}g',
                color: sc.fat,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Energy Fuel Split (Carb vs Fat)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: sc.textSecondary,
              ),
            ),
            Text(
              '$carbPct% Carbs / $fatSharePct% Fat',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: sc.carbs,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        Slider(
          value: _carbSharePct,
          min: 0.20,
          max: 0.80,
          divisions: 12,
          activeColor: sc.carbs,
          inactiveColor: sc.fat.withValues(alpha: 0.35),
          semanticFormatterCallback: (v) {
            final c = (v * 100).round();
            return '$c percent carbs, ${100 - c} percent fat';
          },
          onChanged: (v) {
            AppHaptics.selectionClick();
            setState(() => _carbSharePct = v);
          },
        ),
        const SizedBox(height: 10),
        Text(
          'WEEKLY DAY SHIFTING',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: sc.textSecondary,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final type in [
              DayAllocationType.even,
              DayAllocationType.shiftedWorkout,
              DayAllocationType.weekendShift,
            ])
              ChoiceChip(
                label: Text(type.displayName),
                selected: _allocationType == type,
                selectedColor: sc.accentSoft,
                checkmarkColor: sc.activeBlueText,
                labelStyle: TextStyle(
                  color: _allocationType == type
                      ? sc.activeBlueText
                      : sc.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
                side: BorderSide(
                  color: _allocationType == type ? sc.accent : sc.cardBorder,
                ),
                onSelected: (_) {
                  AppHaptics.selectionClick();
                  setState(() => _allocationType = type);
                },
              ),
          ],
        ),
        if (_allocationType == DayAllocationType.shiftedWorkout) ...[
          const SizedBox(height: 12),
          Text(
            'HIGH-ENERGY TRAINING DAYS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: sc.textSecondary,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(7, (idx) {
              final day = idx + 1;
              final active = _workoutDays.contains(day);
              const fullDayNames = [
                'Monday',
                'Tuesday',
                'Wednesday',
                'Thursday',
                'Friday',
                'Saturday',
                'Sunday',
              ];
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: active,
                  label: fullDayNames[idx],
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () {
                      AppHaptics.selectionClick();
                      setState(() {
                        if (active && _workoutDays.length > 1) {
                          _workoutDays.remove(day);
                        } else {
                          _workoutDays.add(day);
                        }
                      });
                    },
                    child: SizedBox(
                      height: 44,
                      child: Center(
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: active ? sc.accent : sc.cardElevated,
                          child: Text(
                            dayLabels[idx],
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: active ? sc.buttonText : sc.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }

  Widget _buildManualFields(double calorieFloor) {
    final sc = context.sc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ManualField(
          controller: _calCtrl,
          label: 'Daily Calories (kcal)',
          color: sc.calories,
        ),
        ListenableBuilder(
          listenable: Listenable.merge([
            _calCtrl,
            _proteinCtrl,
            _carbsCtrl,
            _fatCtrl,
          ]),
          builder: (context, _) {
            final cal = _parseNum(_calCtrl.text) ?? 0;
            final p = _parseNum(_proteinCtrl.text) ?? 0;
            final c = _parseNum(_carbsCtrl.text) ?? 0;
            final f = _parseNum(_fatCtrl.text) ?? 0;
            final macroKcal = (p * 4.0) + (c * 4.0) + (f * 9.0);
            final diff = (cal - macroKcal).abs();
            final hasMismatch =
                cal > 0 &&
                macroKcal > 0 &&
                diff > 25 &&
                (diff / macroKcal) > 0.20;
            final belowFloor = cal > 0 && cal < calorieFloor;
            if (!belowFloor && !hasMismatch) return const SizedBox.shrink();
            return Semantics(
              container: true,
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (belowFloor)
                      Text(
                        'Note: Below your configured safety floor (${calorieFloor.round()} kcal).',
                        style: TextStyle(fontSize: 11, color: sc.warning),
                      ),
                    if (hasMismatch)
                      Text(
                        'Macros add up to ~${macroKcal.round()} kcal (differs from ${cal.round()} kcal).',
                        style: TextStyle(fontSize: 11, color: sc.warning),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ManualField(
                controller: _proteinCtrl,
                label: 'Protein (g)',
                color: sc.protein,
                onChanged: (_) => _reconcileManualCaloriesFromMacros(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ManualField(
                controller: _carbsCtrl,
                label: 'Carbs (g)',
                color: sc.carbs,
                onChanged: (_) => _reconcileManualCaloriesFromMacros(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ManualField(
                controller: _fatCtrl,
                label: 'Fat (g)',
                color: sc.fat,
                onChanged: (_) => _reconcileManualCaloriesFromMacros(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MacroMini extends StatelessWidget {
  const _MacroMini({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: sc.textSecondary)),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ManualField extends StatelessWidget {
  const _ManualField({
    required this.controller,
    required this.label,
    required this.color,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final Color color;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: false),
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      onChanged: onChanged,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: sc.textPrimary,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontSize: 11, color: color),
        filled: true,
        fillColor: sc.background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color.withValues(alpha: 0.4)),
        ),
      ),
    );
  }
}
