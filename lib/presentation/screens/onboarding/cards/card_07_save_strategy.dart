import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_container_route.dart';
import 'package:sique/presentation/widgets/sique_controls.dart';
import 'package:sique/presentation/widgets/sique_frosted_chrome.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Card 7: 'Save Your Strategy' & Dashboard Launch.
///
/// Features:
/// - Endowment headline celebrating personalized calibrated targets.
/// - Daily baseline target with macro donut chart and nutrient breakdown.
/// - Separated 100% on-device Health Connect sync card.
/// - Separated optional Google Account backup card.
/// - Pinned frosted sticky CTA bar for zero-scroll dashboard launch.
class Card07SaveStrategy extends ConsumerStatefulWidget {
  const Card07SaveStrategy({
    super.key,
    required this.program,
    required this.onFinish,
    this.onFinishWithOrigin,
  });

  final WeeklyMacroProgram program;
  final VoidCallback onFinish;
  final ValueChanged<Offset?>? onFinishWithOrigin;

  @override
  ConsumerState<Card07SaveStrategy> createState() => _Card07SaveStrategyState();
}

class _Card07SaveStrategyState extends ConsumerState<Card07SaveStrategy> {
  bool _healthConnectEnabled = false;

  @override
  void initState() {
    super.initState();
    _healthConnectEnabled = ref.read(healthConnectSyncProvider).hasPermissions;
  }

  void _finishAndLaunch([Offset? origin]) {
    final db = ref.read(databaseProvider);
    db.setSetting('onboarding_completed', 'true');
    db.setSetting('onboarding_step', '0');
    final onFinishWithOrigin = widget.onFinishWithOrigin;
    if (onFinishWithOrigin != null) {
      onFinishWithOrigin(origin);
    } else {
      widget.onFinish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.program.days;
    final avgProtein = days.isEmpty
        ? 0.0
        : days.fold<double>(0.0, (s, d) => s + d.proteinGrams) / days.length;
    final avgCarbs = days.isEmpty
        ? 0.0
        : days.fold<double>(0.0, (s, d) => s + d.carbsGrams) / days.length;
    final avgFat = days.isEmpty
        ? 0.0
        : days.fold<double>(0.0, (s, d) => s + d.fatGrams) / days.length;
    final authState = ref.watch(authNotifierProvider);
    final isAuthConfigured = ref.watch(authRepositoryProvider).isConfigured;
    final user = authState.user;
    final isAuthenticated = authState.isAuthenticated;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            children: [
              Text(
                'Program Ready',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.sc.activeBlueText,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your Blueprint is Live.',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your starting targets are calibrated to your goal.',
                style: TextStyle(
                  fontSize: 14,
                  color: context.sc.textSecondary,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 20),

              // Hero Target Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      context.sc.activeBlue.withValues(
                        alpha: Theme.of(context).brightness == Brightness.light
                            ? 0.06
                            : 0.12,
                      ),
                      context.sc.cardSurface,
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: AppRadii.xlBorderRadius,
                  border: Border.all(
                    color: context.sc.activeBlue.withValues(alpha: 0.25),
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'DAILY BASELINE TARGET',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: context.sc.activeBlueText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${widget.program.dailyAverageCalories.round()}',
                      style: TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                        color: context.sc.textPrimary,
                        height: 1.0,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Calories / day',
                      style: TextStyle(
                        fontSize: 13,
                        color: context.sc.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: _MacroDonutChart(
                        proteinGrams: avgProtein,
                        carbsGrams: avgCarbs,
                        fatGrams: avgFat,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _MacroPill(
                          label: 'Protein',
                          grams: avgProtein,
                          color: context.sc.protein,
                        ),
                        _MacroPill(
                          label: 'Carbs',
                          grams: avgCarbs,
                          color: context.sc.carbs,
                        ),
                        _MacroPill(
                          label: 'Fat',
                          grams: avgFat,
                          color: context.sc.fat,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Adherence Neutral Card
              SiqueTonalCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: context.sc.activeBlue,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'No food guilt. Log honestly and targets adapt to your real burn.',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.sc.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 1. Health Connect Integration Card (Local First)
              SiqueTonalCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          color: context.sc.calories,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Google Health Connect',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: context.sc.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'On-device sync for scale weights.',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.sc.textSecondary,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Enable Automatic Ingestion',
                            softWrap: true,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: context.sc.textPrimary,
                            ),
                          ),
                        ),
                        Switch(
                          key: const Key('onboarding_health_connect_toggle'),
                          value: _healthConnectEnabled,
                          activeTrackColor: context.sc.activeBlue,
                          onChanged: (val) async {
                            AppHaptics.selectionClick();
                            setState(() => _healthConnectEnabled = val);
                            ref
                                .read(authNotifierProvider.notifier)
                                .setHealthConnectEnabled(val);
                            if (val) {
                              final granted = await ref
                                  .read(healthConnectSyncProvider.notifier)
                                  .requestPermissions();
                              if (!granted && mounted) {
                                setState(() => _healthConnectEnabled = false);
                                ref
                                    .read(authNotifierProvider.notifier)
                                    .setHealthConnectEnabled(false);
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Optional Sique Account Card
              SiqueTonalCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.account_circle_outlined,
                          color: context.sc.activeBlue,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Sique Account (Required)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: context.sc.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sign in with Google to activate your account and save your strategy.',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.sc.textSecondary,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (isAuthenticated) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: context.sc.activeBlue.withValues(alpha: 0.12),
                          borderRadius: AppRadii.mdBorderRadius,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.account_circle_rounded,
                              color: context.sc.activeBlue,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Signed in as ${user.displayName.isNotEmpty ? user.displayName : (user.email.isNotEmpty ? user.email : "Athlete")}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: context.sc.textPrimary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      if (!isAuthConfigured) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: context.sc.cardElevated,
                            borderRadius: AppRadii.mdBorderRadius,
                            border: Border.all(color: context.sc.cardBorder),
                          ),
                          child: Text(
                            'Google Sign-In is unavailable in this build.',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.sc.textSecondary,
                            ),
                          ),
                        ),
                      ],
                      if (authState is AuthError) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: context.sc.calories.withValues(alpha: 0.12),
                            borderRadius: AppRadii.mdBorderRadius,
                            border: Border.all(
                              color: context.sc.calories.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Text(
                            authState.message,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.sc.caloriesSecondary,
                            ),
                          ),
                        ),
                      ],
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const Key('onboarding_google_sign_in_btn'),
                          onPressed:
                              (authState is AuthLoading || !isAuthConfigured)
                              ? null
                              : () {
                                  AppHaptics.lightImpact();
                                  ref
                                      .read(authNotifierProvider.notifier)
                                      .signInWithGoogle();
                                },
                          icon: authState is AuthLoading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.g_mobiledata_rounded,
                                  size: 22,
                                ),
                          label: Text(
                            authState is AuthLoading
                                ? 'Signing in...'
                                : (authState is AuthError
                                      ? 'Retry Google Sign-In'
                                      : 'Sign in with Google'),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.sc.textPrimary,
                            side: BorderSide(color: context.sc.cardBorder),
                            minimumSize: const Size(0, 46),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: const RoundedRectangleBorder(
                              borderRadius: AppRadii.mdBorderRadius,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        // Pinned Frosted Sticky Bottom CTA Bar
        SiqueFrostedChrome(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: SizedBox(
            width: double.infinity,
            child: Builder(
              builder: (btnCtx) => SiqueButton(
                key: const Key('step_24_continue_btn'),
                label: isAuthenticated
                    ? 'Enter Sique Dashboard'
                    : 'Sign in to Continue',
                icon: isAuthenticated
                    ? Icons.arrow_forward_rounded
                    : Icons.lock_outline_rounded,
                onPressed: isAuthenticated
                    ? () => _finishAndLaunch(
                        SiqueContainerRoute.rectOf(btnCtx)?.center,
                      )
                    : null,
                haptic: SiqueHaptic.medium,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroDonutChart extends StatelessWidget {
  const _MacroDonutChart({
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
  });

  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;

  @override
  Widget build(BuildContext context) {
    final proteinCal = (proteinGrams * 4.0).round();
    final carbsCal = (carbsGrams * 4.0).round();
    final fatCal = (fatGrams * 9.0).round();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return SizedBox(
      width: 100,
      height: 100,
      child: Semantics(
        label:
            'Calorie distribution: $proteinCal kcal protein, $carbsCal kcal carbs, $fatCal kcal fat',
        container: true,
        child: RepaintBoundary(
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: 1.0),
            duration: disableAnimations ? Duration.zero : AppMotion.arcDraw,
            curve: Curves.easeOutCubic,
            builder: (context, progress, child) {
              return CustomPaint(
                painter: _DonutChartPainter(
                  sc: context.sc,
                  protein: proteinGrams * 4.0,
                  carbs: carbsGrams * 4.0,
                  fat: fatGrams * 9.0,
                  progress: progress,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  _DonutChartPainter({
    required this.sc,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.progress,
  });

  final SiqueColors sc;
  final double protein;
  final double carbs;
  final double fat;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final total = protein + carbs + fat;
    final clampedProgress = progress.clamp(0.0, 1.0);
    const strokeWidth = 10.0;
    final radius = (size.shortestSide - strokeWidth) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bgPaint = Paint()
      ..color = sc.cardBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, bgPaint);

    if (total <= 0 || clampedProgress <= 0) return;

    final pRatio = (protein / total).clamp(0.0, 1.0);
    final cRatio = (carbs / total).clamp(0.0, 1.0);
    final fRatio = (fat / total).clamp(0.0, 1.0);

    var startAngle = -math.pi / 2;

    void drawSegment(double ratio, Color color) {
      if (ratio <= 0) return;
      final sweepAngle = 2 * math.pi * ratio * clampedProgress;
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = strokeWidth;
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }

    drawSegment(pRatio, sc.protein);
    drawSegment(cRatio, sc.carbs);
    drawSegment(fRatio, sc.fat);
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) =>
      oldDelegate.sc != sc ||
      oldDelegate.protein != protein ||
      oldDelegate.carbs != carbs ||
      oldDelegate.fat != fat ||
      oldDelegate.progress != progress;
}

class _MacroPill extends StatelessWidget {
  const _MacroPill({
    required this.label,
    required this.grams,
    required this.color,
  });

  final String label;
  final double grams;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '${grams.round()}g',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: context.sc.textSecondary),
        ),
      ],
    );
  }
}
