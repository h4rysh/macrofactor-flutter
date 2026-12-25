import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/algorithms/bmr_tdee_calculator.dart';
import '../../../domain/algorithms/coaching_engine.dart';
import '../../../domain/models/macro_program.dart';
import '../../../domain/models/user_profile.dart';
import '../../../utils/unit_formatter.dart';
import '../../providers/app_providers.dart';
import '../../providers/ui_query_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/onboarding/wizard_input_tiles.dart';
import '../../widgets/onboarding/wizard_preview_step.dart';
import '../scaffold_with_nav_bar.dart';
import 'package:sique/presentation/widgets/sique_carousel_depth.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Interactive Strategy Setup Questionnaire Wizard configuring the user's 7-day program.
class StrategySetupWizard extends ConsumerStatefulWidget {
  const StrategySetupWizard({super.key});

  @override
  ConsumerState<StrategySetupWizard> createState() =>
      _StrategySetupWizardState();
}

class _StrategySetupWizardState extends ConsumerState<StrategySetupWizard> {
  final PageController _pageController = PageController();
  int _currentStep = 0;
  static const int _totalSteps = 6;

  // Step 0: Body Metrics
  double _currentWeightKg = 75.0;
  double _heightCm = 175.0;
  int _age = 28;
  bool _isMale = true;

  // Step 1: Goal & Rate
  GoalType _goalType = GoalType.fatLoss;
  double _targetRatePct = -0.5;

  // Step 2: Coaching Mode
  ProgramMode _programMode = ProgramMode.coached;

  // Step 3: Macro Program Style & Dietary Preferences
  MacroProgramStyle _programStyle = MacroProgramStyle.balanced;
  ProteinPreference _proteinPref = ProteinPreference.high;
  String _dietaryPref = 'pure_veg';

  // Step 4: Day Allocation & Workout Days
  DayAllocationType _allocationType = DayAllocationType.shiftedWorkout;
  final Set<int> _workoutDays = {1, 3, 5}; // Mon, Wed, Fri

  @override
  void initState() {
    super.initState();
    final profile = ref.read(userProfileProvider);
    final program = ref.read(weeklyMacroProgramProvider);
    final db = ref.read(databaseProvider);
    _currentWeightKg = profile.currentWeightKg;
    _heightCm = profile.heightCm;
    _age = profile.age >= 18 ? profile.age : 28;
    _isMale = profile.isMale;
    _goalType = profile.goalType;
    _targetRatePct = profile.weeklyRateOfChangePct;
    _programMode = profile.programMode;
    _proteinPref = profile.proteinPreference;
    _programStyle = program.style;
    _allocationType = program.allocationType;
    final loadedWorkoutDays = program.days
        .where((d) => d.isWorkoutDay)
        .map((d) => d.dayOfWeek)
        .toSet();
    if (loadedWorkoutDays.isNotEmpty) {
      _workoutDays
        ..clear()
        ..addAll(loadedWorkoutDays);
    }
    _dietaryPref = db.getSetting('dietary_preference', profile.dietType);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    AppHaptics.lightImpact();
    if (_currentStep < _totalSteps - 1) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _pageController.jumpToPage(_currentStep + 1);
      } else {
        _pageController.nextPage(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    } else {
      _finalizeStrategy();
    }
  }

  void _previousPage() {
    AppHaptics.lightImpact();
    if (_currentStep > 0) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _pageController.jumpToPage(_currentStep - 1);
      } else {
        _pageController.previousPage(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    } else {
      Navigator.of(context).pop();
    }
  }

  double _calculateBaselineTDEE() {
    final existingProfile = ref.read(userProfileProvider);
    return BaselineTdeeEstimator.estimate(
      weightKg: _currentWeightKg,
      heightCm: _heightCm,
      age: _age,
      isMale: _isMale,
      dailyActivity: existingProfile.dailyActivity,
      weeklyWorkoutDays: _workoutDays.length,
    );
  }

  WeeklyMacroProgram _computePreviewProgram() {
    final tdee = _calculateBaselineTDEE();
    final targetWeight = _goalType == GoalType.fatLoss
        ? (_currentWeightKg * 0.92).roundToDouble()
        : _goalType == GoalType.muscleGain
            ? (_currentWeightKg * 1.08).roundToDouble()
            : _currentWeightKg;

    final existingProfile = ref.read(userProfileProvider);
    final tempProfile = existingProfile.copyWith(
      currentWeightKg: _currentWeightKg,
      targetWeightKg: targetWeight,
      heightCm: _heightCm,
      age: _age,
      isMale: _isMale,
      goalType: _goalType,
      programMode: _programMode,
      weeklyRateOfChangePct: _targetRatePct,
      proteinPreference: _proteinPref,
      dietType: _dietaryPref,
      clearCustom: _programMode != ProgramMode.manual,
      calorieFloor: existingProfile.calorieFloor > 0
          ? existingProfile.calorieFloor
          : (_isMale ? 1500.0 : 1200.0),
      baselineExpenditureKcal: tdee,
    );

    return CoachingEngine.buildWeeklyProgram(
      profile: tempProfile,
      expenditureKcal: tdee,
      style: _programStyle,
      allocationType: _allocationType,
      workoutDays: _workoutDays,
    );
  }

  void _finalizeStrategy() {
    final tdee = _calculateBaselineTDEE();
    final targetWeight = _goalType == GoalType.fatLoss
        ? (_currentWeightKg * 0.92).roundToDouble()
        : _goalType == GoalType.muscleGain
            ? (_currentWeightKg * 1.08).roundToDouble()
            : _currentWeightKg;

    final existingProfile = ref.read(userProfileProvider);
    final finalProfile = existingProfile.copyWith(
      currentWeightKg: _currentWeightKg,
      targetWeightKg: targetWeight,
      heightCm: _heightCm,
      age: _age,
      isMale: _isMale,
      goalType: _goalType,
      programMode: _programMode,
      weeklyRateOfChangePct: _targetRatePct,
      proteinPreference: _proteinPref,
      dietType: _dietaryPref,
      clearCustom: _programMode != ProgramMode.manual,
      calorieFloor: existingProfile.calorieFloor > 0
          ? existingProfile.calorieFloor
          : (_isMale ? 1500.0 : 1200.0),
      baselineExpenditureKcal: tdee,
    );

    final finalProgram = CoachingEngine.buildWeeklyProgram(
      profile: finalProfile,
      expenditureKcal: tdee,
      style: _programStyle,
      allocationType: _allocationType,
      workoutDays: _workoutDays,
    );

    // Persist to Riverpod & SQLite
    AppHaptics.mediumImpact();
    ref
        .read(userProfileProvider.notifier)
        .updateProfile(finalProfile, regenerateProgram: false);
    ref.read(weeklyMacroProgramProvider.notifier).updateProgram(finalProgram);

    final db = ref.read(databaseProvider);
    db.setSetting('dietary_preference', _dietaryPref);
    db.setSetting('strategy_program_finalized', 'true');
    ref.read(strategySettingsRevisionProvider.notifier).state++;

    // Return to calling screen (e.g. StrategyScreen / Dashboard)
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ScaffoldWithNavBar()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentStep == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentStep > 0) {
          _previousPage();
        }
      },
      child: Scaffold(
        backgroundColor: context.sc.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            tooltip: 'Back',
            icon: Icon(Icons.arrow_back_rounded,
                color: context.sc.textPrimary, size: 20),
            onPressed: _previousPage,
          ),
          title: Text(
            'Step ${_currentStep + 1} of $_totalSteps',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: context.sc.textSecondary,
            ),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          child: Column(
            children: [
              // Progress Bar
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: (_currentStep + 1) / _totalSteps),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.inlineSize,
                curve: AppMotion.stitchEaseOut,
                builder: (context, value, _) {
                  return LinearProgressIndicator(
                    value: value,
                    backgroundColor: context.sc.cardBorder,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(context.sc.calories),
                    minHeight: 3,
                    semanticsLabel:
                        'Setup progress, step ${_currentStep + 1} of $_totalSteps',
                  );
                },
              ),
              const SizedBox(height: 8),

              // Questionnaire PageView
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (idx) => setState(() => _currentStep = idx),
                  children: [
                    SiqueCarouselPageItem(
                      controller: _pageController,
                      index: 0,
                      child: _buildStep0BodyMetrics(),
                    ),
                    SiqueCarouselPageItem(
                      controller: _pageController,
                      index: 1,
                      child: _buildStep1GoalAndRate(),
                    ),
                    SiqueCarouselPageItem(
                      controller: _pageController,
                      index: 2,
                      child: _buildStep2CoachingMode(),
                    ),
                    SiqueCarouselPageItem(
                      controller: _pageController,
                      index: 3,
                      child: _buildStep3MacroStyle(),
                    ),
                    SiqueCarouselPageItem(
                      controller: _pageController,
                      index: 4,
                      child: _buildStep4DayShifting(),
                    ),
                    SiqueCarouselPageItem(
                      controller: _pageController,
                      index: 5,
                      child: _buildStep5ProgramPreview(),
                    ),
                  ],
                ),
              ),

              // Navigation Bottom CTA Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: SiqueTonalCard(
                  key: const Key('wizard_continue_btn'),
                  onTap: _nextPage,
                  backgroundColor: context.sc.buttonBackground,
                  borderRadius: BorderRadius.circular(16),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          _currentStep == _totalSteps - 1
                              ? 'Confirm Strategy & Continue'
                              : 'Continue',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: context.sc.buttonText,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: context.sc.buttonText,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Step 0: Body Metrics ---
  Widget _buildStep0BodyMetrics() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Tell us about yourself',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: context.sc.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Used to compute your initial metabolic expenditure baseline.',
          style: TextStyle(
            fontSize: 14,
            color: context.sc.textSecondary,
          ),
        ),
        const SizedBox(height: 28),

        // Sex Selector
        Row(
          children: [
            Expanded(
              child: WizardChoiceChip(
                label: 'Male',
                icon: Icons.male_rounded,
                selected: _isMale,
                onTap: () => setState(() => _isMale = true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WizardChoiceChip(
                label: 'Female',
                icon: Icons.female_rounded,
                selected: !_isMale,
                onTap: () => setState(() => _isMale = false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Weight Slider
        Builder(builder: (context) {
          final useImperial = ref.watch(useImperialUnitsProvider);
          return Column(
            children: [
              WizardSliderTile(
                title: 'Current Weight',
                valueText: UnitFormatter.formatWeight(
                  _currentWeightKg,
                  useLbs: useImperial,
                ),
                value: _currentWeightKg,
                min: 40.0,
                max: 160.0,
                onChanged: (v) => setState(() => _currentWeightKg = v),
              ),
              const SizedBox(height: 20),

              // Height Slider
              WizardSliderTile(
                title: 'Height',
                valueText: UnitFormatter.formatHeight(
                  _heightCm,
                  useImperial: useImperial,
                ),
                value: _heightCm,
                min: 130.0,
                max: 220.0,
                onChanged: (v) => setState(() => _heightCm = v),
              ),
            ],
          );
        }),
        const SizedBox(height: 20),

        // Age Slider
        WizardSliderTile(
          title: 'Age',
          valueText: '$_age yrs',
          value: _age.toDouble().clamp(18.0, 80.0),
          min: 18.0,
          max: 80.0,
          onChanged: (v) => setState(() => _age = v.toInt()),
        ),
      ],
    );
  }

  // --- Step 1: Goal & Rate ---
  Widget _buildStep1GoalAndRate() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'What is your primary goal?',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: context.sc.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Sique recommends an adherence-neutral pacing strategy.',
          style: TextStyle(
            fontSize: 14,
            color: context.sc.textSecondary,
          ),
        ),
        const SizedBox(height: 24),
        WizardSelectionCard(
          title: 'Fat Loss',
          subtitle: 'Sustainable deficit protecting lean muscle tissue.',
          icon: Icons.local_fire_department_rounded,
          accentColor: context.sc.calories,
          selected: _goalType == GoalType.fatLoss,
          onTap: () => setState(() {
            _goalType = GoalType.fatLoss;
            _targetRatePct = -0.5;
          }),
        ),
        const SizedBox(height: 12),
        WizardSelectionCard(
          title: 'Maintenance',
          subtitle:
              'Eat at your true dynamic expenditure without weight change.',
          icon: Icons.balance_rounded,
          accentColor: context.sc.expenditure,
          selected: _goalType == GoalType.maintenance,
          onTap: () => setState(() {
            _goalType = GoalType.maintenance;
            _targetRatePct = 0.0;
          }),
        ),
        const SizedBox(height: 12),
        WizardSelectionCard(
          title: 'Muscle Gain',
          subtitle: 'Lean mass accrual with controlled energetic surplus.',
          icon: Icons.fitness_center_rounded,
          accentColor: context.sc.carbs,
          selected: _goalType == GoalType.muscleGain,
          onTap: () => setState(() {
            _goalType = GoalType.muscleGain;
            _targetRatePct = 0.25;
          }),
        ),
        const SizedBox(height: 28),
        if (_goalType != GoalType.maintenance) ...[
          WizardSliderTile(
            title: 'Target Weekly Rate',
            valueText: '${_targetRatePct.abs().toStringAsFixed(2)}% / week',
            value: _targetRatePct.abs(),
            min: 0.1,
            max: 1.0,
            hapticStep: 0.1,
            onChanged: (v) => setState(() {
              _targetRatePct = _goalType == GoalType.fatLoss ? -v : v;
            }),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                _targetRatePct.abs() <= 0.6
                    ? Icons.check_circle_rounded
                    : Icons.warning_amber_rounded,
                size: 16,
                color: _targetRatePct.abs() <= 0.6
                    ? context.sc.success
                    : context.sc.warning,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _targetRatePct.abs() <= 0.6
                      ? 'Optimal Recommended Zone (Muscle Sparing)'
                      : 'Aggressive Pacing (Higher metabolic adaptation)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _targetRatePct.abs() <= 0.6
                        ? context.sc.success
                        : context.sc.warning,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // --- Step 2: Coaching Philosophy ---
  Widget _buildStep2CoachingMode() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Choose your coaching mode',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: context.sc.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'How much adaptive guidance do you want in your weekly check-ins?',
          style: TextStyle(
            fontSize: 14,
            color: context.sc.textSecondary,
          ),
        ),
        const SizedBox(height: 24),
        WizardSelectionCard(
          title: 'Coached (Recommended)',
          subtitle:
              'Full automated coaching. Calories & macros adjust weekly based on your adaptive daily energy burn.',
          icon: Icons.auto_awesome_rounded,
          accentColor: context.sc.calories,
          selected: _programMode == ProgramMode.coached,
          onTap: () => setState(() => _programMode = ProgramMode.coached),
        ),
        const SizedBox(height: 12),
        WizardSelectionCard(
          title: 'Collaborative',
          subtitle:
              'Sique recommends weekly calorie adjustments, while you customise macro splits and day-to-day distributions.',
          icon: Icons.handshake_outlined,
          accentColor: context.sc.carbs,
          selected: _programMode == ProgramMode.collaborative,
          onTap: () => setState(() => _programMode = ProgramMode.collaborative),
        ),
        const SizedBox(height: 12),
        WizardSelectionCard(
          title: 'Manual',
          subtitle:
              'You set all calorie and macro targets yourself while Sique keeps estimating your true daily burn in the background.',
          icon: Icons.edit_note_rounded,
          accentColor: context.sc.textSecondary,
          selected: _programMode == ProgramMode.manual,
          onTap: () => setState(() => _programMode = ProgramMode.manual),
        ),
      ],
    );
  }

  // --- Step 3: Macro Distribution Style & Diet ---
  Widget _buildStep3MacroStyle() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Macro Program Style',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: context.sc.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Select how your non-protein calories are divided between carbs and fats.',
          style: TextStyle(
            fontSize: 14,
            color: context.sc.textSecondary,
          ),
        ),
        const SizedBox(height: 20),
        for (final style in MacroProgramStyle.values) ...[
          WizardSelectionCard(
            title: style.displayName,
            subtitle: style.description,
            icon: Icons.pie_chart_outline_rounded,
            accentColor: context.sc.calories,
            selected: _programStyle == style,
            onTap: () => setState(() => _programStyle = style),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 20),
        Text(
          'Dietary Habit (Indian Nutrition)',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: context.sc.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            WizardSmallChoiceChip(
              label: 'Pure Vegetarian',
              selected: _dietaryPref == 'pure_veg',
              onTap: () => setState(() => _dietaryPref = 'pure_veg'),
            ),
            WizardSmallChoiceChip(
              label: 'Vegan',
              selected: _dietaryPref == 'vegan',
              onTap: () => setState(() => _dietaryPref = 'vegan'),
            ),
            WizardSmallChoiceChip(
              label: 'Eggetarian',
              selected: _dietaryPref == 'eggetarian',
              onTap: () => setState(() => _dietaryPref = 'eggetarian'),
            ),
            WizardSmallChoiceChip(
              label: 'Non-Vegetarian',
              selected: _dietaryPref == 'non_veg',
              onTap: () => setState(() => _dietaryPref = 'non_veg'),
            ),
          ],
        ),
      ],
    );
  }

  // --- Step 4: Day Calorie Shifting & Workout Schedule ---
  Widget _buildStep4DayShifting() {
    const daysOfWeek = [
      {'id': 1, 'name': 'Mon'},
      {'id': 2, 'name': 'Tue'},
      {'id': 3, 'name': 'Wed'},
      {'id': 4, 'name': 'Thu'},
      {'id': 5, 'name': 'Fri'},
      {'id': 6, 'name': 'Sat'},
      {'id': 7, 'name': 'Sun'},
    ];

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Day Calorie Shifting',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: context.sc.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Allocate higher energy to workout or weekend days without changing your weekly calorie total.',
          style: TextStyle(
            fontSize: 14,
            color: context.sc.textSecondary,
          ),
        ),
        const SizedBox(height: 20),
        for (final alloc in DayAllocationType.values) ...[
          WizardSelectionCard(
            title: alloc.displayName,
            subtitle: alloc.description,
            icon: Icons.calendar_today_rounded,
            accentColor: context.sc.carbs,
            selected: _allocationType == alloc,
            onTap: () => setState(() => _allocationType = alloc),
          ),
          const SizedBox(height: 10),
        ],
        if (_allocationType == DayAllocationType.shiftedWorkout) ...[
          const SizedBox(height: 20),
          Text(
            'Select Training Days (Energy Surplus)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.sc.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: daysOfWeek.map((day) {
              final id = day['id'] as int;
              final isWorkout = _workoutDays.contains(id);
              return Semantics(
                button: true,
                selected: isWorkout,
                label:
                    "${day['name']}, ${isWorkout ? 'training day' : 'rest day'}",
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      if (isWorkout) {
                        if (_workoutDays.length > 1) _workoutDays.remove(id);
                      } else {
                        _workoutDays.add(id);
                      }
                    });
                  },
                  child: Container(
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 48),
                    decoration: BoxDecoration(
                      color: isWorkout
                          ? context.sc.calories
                          : context.sc.cardSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isWorkout
                            ? context.sc.calories
                            : context.sc.cardBorder,
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      day['name'] as String,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isWorkout
                            ? context.sc.buttonForeground
                            : context.sc.textSecondary,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  // --- Step 5: Program Preview & Confirmation ---
  Widget _buildStep5ProgramPreview() {
    return WizardPreviewStep(
      previewProgram: _computePreviewProgram(),
      tdee: _calculateBaselineTDEE(),
      programStyle: _programStyle,
      programMode: _programMode,
      dietaryPref: _dietaryPref,
    );
  }
}
