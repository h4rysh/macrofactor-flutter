import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/algorithms/coaching_engine.dart';
import '../../../domain/models/check_in_v2_models.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_theme.dart';
import '../sique_bouncy.dart';
import '../sique_celebration.dart';
import '../sique_lottie.dart';
import 'checkin_review_sections.dart';
import 'what_if_eta_simulator.dart';
import 'package:sique/presentation/widgets/sique_container_route.dart';
import 'package:sique/presentation/widgets/sique_frosted_chrome.dart';
import 'package:sique/presentation/widgets/sique_sheet_depth_host.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:sique/presentation/widgets/sique_status_reveal.dart';
import 'package:sique/presentation/widgets/sique_theme_wipe.dart';

/// Modal sheet for reviewing weekly Bayesian coaching check-in recommendations.
///
/// Freezes the initial [CheckInRecommendationV2] snapshot in [initState] so
/// concurrent background food/weight/workout logs never mutate the displayed or
/// committed targets and proposed challenges while the sheet is open.
class CheckinReviewSheet extends ConsumerStatefulWidget {
  const CheckinReviewSheet({
    super.key,
    this.recommendation,
    this.recommendationV2,
  });

  final CheckInRecommendation? recommendation;
  final CheckInRecommendationV2? recommendationV2;

  @override
  ConsumerState<CheckinReviewSheet> createState() => _CheckinReviewSheetState();
}

class _CheckinReviewSheetState extends ConsumerState<CheckinReviewSheet> {
  late CheckInRecommendationV2 _frozenRec;
  bool _isAccepting = false;

  @override
  void initState() {
    super.initState();
    _frozenRec =
        widget.recommendationV2 ?? ref.read(checkInRecommendationV2Provider);
  }

  bool get _isReadOnlyPreview =>
      widget.recommendation == null && !_frozenRec.isDue;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    final rec = _frozenRec;
    final delta = rec.calorieDelta;
    final isIncrease = delta > 0;
    final isZero = delta.abs() < 0.5;
    final useImperial = ref.watch(useImperialUnitsProvider);
    final daysLeft = rec.daysUntilNextCheckIn;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        maxWidth: 640,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: sc.cardSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: sc.cardBorder,
            width: 0.8,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 8)),
                    // Title Header
                    Row(
                      children: [
                        if (!_isReadOnlyPreview) ...[
                          SiqueLottie(
                            assetPath: SiqueLottie.checkinCalibrated,
                            size: 36,
                            fallback: Icon(
                              Icons.check_circle_rounded,
                              color: sc.success,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Weekly Check-In',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: sc.textPrimary,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 2),
                              SiqueStatusReveal(
                                text: rec.isManualMode
                                    ? 'Manual mode review'
                                    : 'Based on recent trends',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: sc.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          padding: EdgeInsets.zero,
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: sc.cardElevated,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: sc.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (_isReadOnlyPreview) ...[
                      const SizedBox(height: 12),
                      CheckInNoticeBanner(
                        icon: Icons.visibility_rounded,
                        color: sc.accent,
                        title:
                            'Preview · Next check-in in $daysLeft ${daysLeft == 1 ? 'day' : 'days'}',
                        subtitle: 'Unlocks when your check-in is due.',
                      ),
                    ],

                    if (rec.hasIntakeWeightDisagreement) ...[
                      const SizedBox(height: 12),
                      CheckInNoticeBanner(
                        icon: Icons.warning_amber_rounded,
                        color: sc.warning,
                        title: 'Intake and weight trend disagree',
                        subtitle: rec.intakeWeightDisagreementNotice!,
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Oversized Before -> After Calorie Hero
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: sc.background,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Current',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: sc.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '${rec.previousAverageCalories.round()}',
                                    style: TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w700,
                                      color: sc.textPrimary,
                                      letterSpacing: -0.8,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ),
                                Text(
                                  'kcal / day',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: sc.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              color: isZero ? sc.textSecondary : sc.accent,
                              size: 24,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  rec.isManualMode ? 'Locked' : 'New Target',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: sc.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    '${rec.recommendedAverageCalories.round()}',
                                    style: TextStyle(
                                      fontSize: 34,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          isZero ? sc.textPrimary : sc.accent,
                                      letterSpacing: -0.9,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    rec.isManualMode
                                        ? 'Manual lock'
                                        : isZero
                                            ? 'No change'
                                            : '${isIncrease ? '+' : ''}${delta.round()} kcal/day',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          isZero ? sc.textSecondary : sc.accent,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (rec.wasClamped || rec.silentRecompDetected) ...[
                      const SizedBox(height: 12),
                      CheckInNoticeBanner(
                        icon: rec.silentRecompDetected
                            ? Icons.fitness_center_rounded
                            : Icons.security_rounded,
                        color:
                            rec.silentRecompDetected ? sc.carbs : sc.calories,
                        title: rec.silentRecompDetected
                            ? 'Silent Recomp: Calories held to preserve muscle gain.'
                            : 'Protected Adjustment: Weekly changes stay within safe bounds.',
                      ),
                    ],

                    if (!rec.isManualMode &&
                        rec.availableModifications.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      CheckInAdaptationsSection(
                        modifications: rec.availableModifications,
                        isReadOnly: _isReadOnlyPreview,
                        onToggle: (kind) {
                          setState(() {
                            _frozenRec = _frozenRec.toggleModification(kind);
                          });
                        },
                      ),
                    ],

                    const SizedBox(height: 16),

                    CheckInMathBreakdownCard(
                      recommendation: rec,
                      useImperial: useImperial,
                    ),
                    const SizedBox(height: 16),

                    // Metabolic Context & Rationale
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: sc.expenditure.withValues(alpha: 0.08),
                        borderRadius: AppRadii.lgBorderRadius,
                        border: Border.all(
                          color: sc.expenditure.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.psychology_rounded,
                                size: 18,
                                color: sc.expenditure,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Estimated Expenditure: ${rec.currentExpenditureKcal.round()} kcal',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: sc.expenditure,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            rec.metabolicInsight,
                            style: TextStyle(
                              fontSize: 13,
                              color: sc.textPrimary,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (rec.proposedChallenges.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      CheckInProposedChallengesCard(
                        challenges: rec.proposedChallenges,
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Interactive What-If Goal ETA Pace Simulator
                    WhatIfEtaSimulator(
                      expenditureKcal: rec.currentExpenditureKcal,
                      hideWhenMaintenanceOrAtGoal: true,
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            SiqueFrostedChrome(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // CTAs: Read-only when !_isReadOnlyPreview is false, Manual CTAs, or Coached CTAs
                  if (_isReadOnlyPreview)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: sc.cardElevated,
                        borderRadius: AppRadii.lgBorderRadius,
                        border: Border.all(color: sc.cardBorder),
                      ),
                      child: Text(
                        'Next check-in unlocks in $daysLeft ${daysLeft == 1 ? 'day' : 'days'}.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall.copyWith(
                          color: sc.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else if (rec.isManualMode) ...[
                    SiqueBouncy(
                      scaleDown: 0.97,
                      haptic: SiqueHaptic.milestoneBloom,
                      onTap: () {
                        AppSounds.milestone();
                        final navigator = Navigator.of(context);
                        ref
                            .read(weeklyMacroProgramProvider.notifier)
                            .rolloverManualChallengesCheckIn(rec);
                        navigator.pop();
                        if (navigator.context.mounted) {
                          showSiqueSnackBar(
                            navigator.context,
                            'Weekly challenges rolled over!',
                            aboveDock: true,
                            overlay: navigator.overlay,
                          );
                        }
                      },
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: sc.buttonBackground,
                          borderRadius: AppRadii.lgBorderRadius,
                        ),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Roll Over Weekly Challenges',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: sc.buttonText,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SiqueBouncy(
                      scaleDown: 0.97,
                      haptic: SiqueHaptic.light,
                      onTap: () {
                        AppSounds.milestone();
                        final navigator = Navigator.of(context);
                        ref
                            .read(weeklyMacroProgramProvider.notifier)
                            .skipManualChallengesCheckIn(rec);
                        navigator.pop();
                        if (navigator.context.mounted) {
                          showSiqueSnackBar(
                            navigator.context,
                            'Weekly check-in skipped.',
                            aboveDock: true,
                            overlay: navigator.overlay,
                          );
                        }
                      },
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: sc.cardElevated,
                          borderRadius: AppRadii.lgBorderRadius,
                          border: Border.all(color: sc.cardBorder),
                        ),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Skip This Week',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: sc.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    Builder(
                      builder: (btnCtx) => SiqueBouncy(
                        scaleDown: 0.97,
                        haptic: SiqueHaptic.milestoneBloom,
                        onTap: () {
                          if (_isAccepting) return;
                          _isAccepting = true;
                          AppSounds.milestone();
                          final origin =
                              SiqueContainerRoute.rectOf(btnCtx)?.center;
                          final rootContext =
                              Navigator.of(context, rootNavigator: true)
                                  .context;
                          final rootOverlay =
                              Overlay.maybeOf(context, rootOverlay: true);
                          final modalRoute = ModalRoute.of(context);
                          final navigator = Navigator.of(context);
                          final depthController =
                              SiqueSheetDepthScope.readOf(context);
                          final disableAnimations =
                              MediaQuery.disableAnimationsOf(context);
                          final successColor = sc.success;
                          final accentColor = sc.accent;
                          final wipeHost = SiqueThemeWipeHost.maybeOf(context);

                          var didCommit = false;
                          void commit() {
                            if (!mounted) return;
                            ref
                                .read(weeklyMacroProgramProvider.notifier)
                                .applyCheckInV2(rec);
                            didCommit = true;
                            depthController?.resetAll();
                            if (modalRoute != null &&
                                modalRoute.isActive &&
                                !modalRoute.isFirst) {
                              navigator.removeRoute(modalRoute);
                            } else if (navigator.canPop()) {
                              navigator.pop();
                            }
                          }

                          void showConfirmation() {
                            if (!didCommit || !rootContext.mounted) return;
                            showSiqueSnackBar(
                              rootContext,
                              'Strategy updated for the week',
                              aboveDock: true,
                              overlay: rootOverlay,
                              content: Row(
                                children: [
                                  SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        if (!disableAnimations)
                                          const SiqueSparkleBurst(size: 28),
                                        Icon(
                                          Icons.check_circle_rounded,
                                          color: successColor,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Text('Strategy updated for the week'),
                                ],
                              ),
                            );
                          }

                          if (wipeHost != null) {
                            wipeHost.triggerReveal(
                              origin: origin,
                              edgeTintColor: accentColor,
                              onCommit: commit,
                              onComplete: showConfirmation,
                            );
                          } else {
                            commit();
                            showConfirmation();
                          }
                        },
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            color: sc.accent,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Accept & Update Program',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: sc.buttonText,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SiqueBouncy(
                      scaleDown: 0.97,
                      haptic: SiqueHaptic.light,
                      onTap: () {
                        AppSounds.milestone();
                        final navigator = Navigator.of(context);
                        ref
                            .read(weeklyMacroProgramProvider.notifier)
                            .declineCheckInV2(rec);
                        navigator.pop();
                        if (navigator.context.mounted) {
                          showSiqueSnackBar(
                            navigator.context,
                            'Current program targets retained.',
                            aboveDock: true,
                            overlay: navigator.overlay,
                          );
                        }
                      },
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: sc.cardElevated,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Keep Current Program',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: sc.textSecondary,
                              ),
                            ),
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
    );
  }
}
