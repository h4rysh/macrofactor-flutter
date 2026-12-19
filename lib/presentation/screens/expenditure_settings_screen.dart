import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/utils/unit_formatter.dart';

/// Screen for viewing and configuring the Bayesian Expenditure engine and Weight Trend smoother.
class ExpenditureSettingsScreen extends ConsumerStatefulWidget {
  const ExpenditureSettingsScreen({super.key});

  @override
  ConsumerState<ExpenditureSettingsScreen> createState() =>
      _ExpenditureSettingsScreenState();
}

class _ExpenditureSettingsScreenState
    extends ConsumerState<ExpenditureSettingsScreen> {
  late String _sensitivityMode;
  late bool _stepPriorEnabled;
  double? _draftBaselineKcal;

  @override
  void initState() {
    super.initState();
    final db = ref.read(databaseProvider);
    _sensitivityMode = db.getSetting('expenditure_sensitivity', 'Standard');
    _stepPriorEnabled =
        db.getSetting('exp_step_prior_enabled', 'true').toLowerCase() == 'true';
  }

  void _updateSensitivity(String mode) {
    AppHaptics.selectionClick();
    ref.read(databaseProvider).setSetting('expenditure_sensitivity', mode);
    ref.read(expenditureSettingsRevisionProvider.notifier).state++;
    ref.read(cloudSyncStateProvider.notifier).syncRootState();
    setState(() => _sensitivityMode = mode);
  }

  void _toggleStepPrior(bool enabled) {
    AppHaptics.selectionClick();
    ref
        .read(databaseProvider)
        .setSetting('exp_step_prior_enabled', enabled ? 'true' : 'false');
    ref.read(expenditureSettingsRevisionProvider.notifier).state++;
    ref.read(cloudSyncStateProvider.notifier).syncRootState();
    setState(() => _stepPriorEnabled = enabled);
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final profile = ref.watch(userProfileProvider);
    final expenditureState = ref.watch(expenditureStateProvider);
    final trendPoint = ref.watch(latestTrendWeightProvider);

    return Scaffold(
      backgroundColor: sc.background,
      appBar: AppBar(
        title: const Text('Expenditure & Weight'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              _buildLiveMetricsCard(
                  expenditureState.expenditureKcal, trendPoint?.trendWeightKg),
              const SizedBox(height: 16),
              _buildBaselineSettingCard(profile),
              const SizedBox(height: 16),
              _buildSensitivityCard(),
              const SizedBox(height: 16),
              _buildStepPriorCard(),
              const SizedBox(height: 16),
              _buildAdherenceNeutralityCard(),
              const SizedBox(height: 16),
              _buildNoiseEnvelopeEducationCard(),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLiveMetricsCard(double expenditureKcal, double? trendWeightKg) {
    final sc = context.sc;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Live Adaptive State',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: sc.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: sc.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(color: sc.expenditure.withAlpha(50)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Expenditure',
                        style: TextStyle(
                          fontSize: 12,
                          color: sc.expenditure,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${expenditureKcal.toStringAsFixed(0)} kcal',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: sc.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Adaptive Expenditure Estimate',
                        style: TextStyle(
                          fontSize: 10,
                          color: sc.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: sc.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(color: sc.trendWeight.withAlpha(50)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trend Weight',
                        style: TextStyle(
                          fontSize: 12,
                          color: sc.trendWeight,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        trendWeightKg != null
                            ? UnitFormatter.formatWeight(
                                trendWeightKg,
                                useLbs: ref.watch(useImperialUnitsProvider),
                              )
                            : 'No logs yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: sc.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Bidirectional Smoothed',
                        style: TextStyle(
                          fontSize: 10,
                          color: sc.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBaselineSettingCard(UserProfile profile) {
    final sc = context.sc;
    final baseline = profile.baselineExpenditureKcal;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Baseline Expenditure Prior',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: sc.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(_draftBaselineKcal ?? baseline).toStringAsFixed(0)} kcal',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: sc.expenditure,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Initial mathematical prior used before sufficient longitudinal weight and intake observations are collected.',
            style: TextStyle(
              fontSize: 12,
              color: sc.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: sc.expenditure,
              inactiveTrackColor: sc.cardBorder,
              thumbColor: sc.expenditure,
              trackHeight: 4,
            ),
            child: Slider(
              value: (_draftBaselineKcal ?? baseline).clamp(1400.0, 3500.0),
              min: 1400.0,
              max: 3500.0,
              divisions: 84,
              onChanged: (val) {
                setState(() => _draftBaselineKcal = val.roundToDouble());
              },
              onChangeEnd: (val) {
                final committed = val.roundToDouble();
                AppHaptics.selectionClick();
                setState(() => _draftBaselineKcal = null);
                ref.read(userProfileProvider.notifier).updateProfile(
                      profile.copyWith(baselineExpenditureKcal: committed),
                    );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('1,400 kcal',
                  style: TextStyle(fontSize: 11, color: sc.textMuted)),
              Text('3,500 kcal',
                  style: TextStyle(fontSize: 11, color: sc.textMuted)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSensitivityCard() {
    final sc = context.sc;
    final modes = [
      {'name': 'Conservative', 'desc': 'Dampened updates, lower variance.'},
      {'name': 'Standard', 'desc': 'Balanced day-to-day adaptation.'},
      {
        'name': 'Dynamic',
        'desc': 'Fast tracking for rapid training cycle shifts.'
      },
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Adaptation Speed',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: sc.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Controls how quickly your estimated daily burn responds to changes in intake and scale trends.',
            style: TextStyle(
              fontSize: 12,
              color: sc.textSecondary,
            ),
          ),
          const SizedBox(height: 14),

          // Interactive Sensitivity Curve Preview
          Semantics(
            label:
                'Adaptive responsiveness curve for $_sensitivityMode sensitivity mode',
            child: Container(
              height: 90,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: sc.cardElevated,
                borderRadius: AppRadii.mdBorderRadius,
                border: Border.all(color: sc.cardBorder),
              ),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  end: _sensitivityMode == 'Conservative'
                      ? 0.0
                      : (_sensitivityMode == 'Dynamic' ? 1.0 : 0.5),
                ),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                builder: (context, progress, child) {
                  return CustomPaint(
                    painter: _SensitivityCurvePainter(
                      progress: progress,
                      curveColor: sc.expenditure,
                      gridColor: sc.cardBorder.withValues(alpha: 0.7),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),

          ...modes.map((item) {
            final name = item['name']!;
            final desc = item['desc']!;
            final isSelected = _sensitivityMode == name;
            return Semantics(
              inMutuallyExclusiveGroup: true,
              selected: isSelected,
              button: true,
              label: '$name: $desc',
              child: InkWell(
                onTap: () => _updateSensitivity(name),
                borderRadius: AppRadii.mdBorderRadius,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? sc.expenditure.withAlpha(25)
                        : sc.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(
                      color: isSelected ? sc.expenditure : sc.cardBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSelected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        size: 18,
                        color: isSelected ? sc.expenditure : sc.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: isSelected
                                    ? sc.textPrimary
                                    : sc.textSecondary,
                              ),
                            ),
                            Text(
                              desc,
                              style: TextStyle(
                                fontSize: 11,
                                color: sc.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildStepPriorCard() {
    final sc = context.sc;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Step-Informed NEAT Prior',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Uses 7d vs 21d step shifts as a soft Bayesian prior when Health Connect steps are synced (resets on source change).',
                  style: TextStyle(
                    fontSize: 12,
                    color: sc.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            key: const Key('exp_step_prior_switch'),
            value: _stepPriorEnabled,
            onChanged: _toggleStepPrior,
          ),
        ],
      ),
    );
  }

  Widget _buildAdherenceNeutralityCard() {
    final sc = context.sc;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: sc.cardSurface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, size: 20, color: sc.activeBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Adherence Neutrality Guarantee',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: sc.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Unlike legacy trackers that punish you with red alerts or arbitrary calorie drops when you overshoot targets, Sique treats your body as a thermodynamic system:\n\n'
            '• Overeating does not decrease your expenditure.\n'
            '• Sparse days (<500 kcal logged) are excluded from trend updates to prevent false dips.\n'
            '• A smooth ±150 kcal daily bound prevents erratic swings from temporary water weight or sodium shifts.',
            style: TextStyle(
              fontSize: 12,
              color: sc.textSecondary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoiseEnvelopeEducationCard() {
    final sc = context.sc;
    final useLbs = ref.watch(useImperialUnitsProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: sc.cardElevated,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(color: sc.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_graph_rounded, size: 22, color: sc.trendWeight),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Scale weight fluctuates up to ±${UnitFormatter.formatWeight(2.5, useLbs: useLbs)} daily due to glycogen hydration, fiber transit, and sodium. Sique’s weight trend filters out this day-to-day noise so you see your real trajectory.',
              style: TextStyle(
                fontSize: 12,
                color: sc.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom painter rendering a smooth Bézier response curve reflecting
/// the selected Kalman filter sensitivity (Conservative, Standard, Dynamic).
class _SensitivityCurvePainter extends CustomPainter {
  const _SensitivityCurvePainter({
    required this.progress,
    required this.curveColor,
    required this.gridColor,
  });

  final double progress;
  final Color curveColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Draw horizontal dashed reference line (midline)
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (double x = 0; x < w; x += 10) {
      canvas.drawLine(Offset(x, h * 0.5), Offset(x + 5, h * 0.5), gridPaint);
    }

    // Determine curve control points based on smoothly tweened progress
    final path = Path();
    final fillPath = Path();

    // Amplitude and frequency modulation interpolated between Conservative (0.0) and Dynamic (1.0)
    final p1y = h * (0.55 + 0.20 * progress);
    final p2y = h * (0.48 - 0.28 * progress);
    final p3y = h * (0.52 + 0.28 * progress);
    final p4y = h * (0.46 - 0.21 * progress);

    path.moveTo(0, h * 0.5);
    path.cubicTo(w * 0.25, p1y, w * 0.35, p2y, w * 0.5, h * 0.5);
    path.cubicTo(w * 0.65, p3y, w * 0.75, p4y, w, h * 0.5);

    fillPath.addPath(path, Offset.zero);
    fillPath.lineTo(w, h);
    fillPath.lineTo(0, h);
    fillPath.close();

    // Draw gradient area underneath
    final gradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        curveColor.withValues(alpha: 0.25),
        curveColor.withValues(alpha: 0.0),
      ],
    );

    final fillPaint = Paint()
      ..shader = gradient.createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(fillPath, fillPaint);

    // Draw curve stroke
    final strokePaint = Paint()
      ..color = curveColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, strokePaint);

    // Draw tracking dot indicator at mid-point
    final dotPaint = Paint()
      ..color = curveColor
      ..style = PaintingStyle.fill;
    final dotGlow = Paint()
      ..color = curveColor.withValues(alpha: 0.3)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(w * 0.5, h * 0.5), 6, dotGlow);
    canvas.drawCircle(Offset(w * 0.5, h * 0.5), 3, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _SensitivityCurvePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.curveColor != curveColor ||
        oldDelegate.gridColor != gridColor;
  }
}
