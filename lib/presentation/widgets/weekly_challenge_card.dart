import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/local/app_database.dart';
import '../../domain/algorithms/whole_food_hint_service.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/models/weekly_challenge_model.dart';
import '../providers/app_providers.dart';
import '../providers/ui_query_providers.dart';
import '../theme/extensions/sique_colors.dart';
import '../theme/tokens/app_haptics.dart';
import '../theme/tokens/app_radii.dart';
import '../theme/tokens/app_spacing.dart';
import '../theme/tokens/app_typography.dart';
import 'sique_bouncy.dart';
import 'sique_illustrations.dart';
import 'sique_tonal_card.dart';
import 'strategy/strategy_preferences_sheet.dart';

/// Interactive container displaying active weekly behavioral challenges
/// mined from SQLite nutritional and cadence deficits.
class WeeklyChallengesSection extends ConsumerWidget {
  const WeeklyChallengesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final challenges = ref.watch(weeklyChallengesProvider);

    if (challenges.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
          child: Row(
            children: [
              Icon(
                Icons.emoji_events_rounded,
                size: 16,
                color: sc.carbs,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'WEEKLY BEHAVIORAL CHALLENGES',
                    style: AppTypography.labelMedium.copyWith(
                      fontWeight: FontWeight.w800,
                      color: sc.textSecondary,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${challenges.where((c) => c.isFulfilled).length}/${challenges.length} Done',
                style: AppTypography.labelMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  color: sc.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (int i = 0; i < challenges.length; i++) ...[
          WeeklyChallengeCard(
            challenge: challenges[i],
            key: Key('weekly_challenge_${challenges[i].id}'),
          ),
          if (i < challenges.length - 1) const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

/// Card representing a single active behavioral, food-gap, or wildcard challenge.
class WeeklyChallengeCard extends ConsumerWidget {
  const WeeklyChallengeCard({
    super.key,
    required this.challenge,
  });

  final WeeklyChallengeModel challenge;

  IconData _iconForType(ChallengeType type) {
    if (challenge.isWildcard) return Icons.bolt_rounded;
    switch (type) {
      case ChallengeType.proteinAnchor:
      case ChallengeType.proteinVolume:
        return Icons.fitness_center_rounded;
      case ChallengeType.fiberBuilder:
        return Icons.grass_rounded;
      case ChallengeType.produceBooster:
        return Icons.eco_rounded;
      case ChallengeType.micronutrientFix:
        return Icons.science_rounded;
      case ChallengeType.scaleCadence:
        return Icons.monitor_weight_outlined;
      case ChallengeType.trainingConsistency:
        return Icons.directions_run_rounded;
      case ChallengeType.nightCapTamer:
        return Icons.nightlight_round;
      case ChallengeType.recompMeasure:
        return Icons.straighten_rounded;
    }
  }

  Color _colorForType(SiqueColors sc, ChallengeType type) {
    if (challenge.isWildcard) return sc.warning;
    switch (type) {
      case ChallengeType.proteinAnchor:
      case ChallengeType.proteinVolume:
        return sc.protein;
      case ChallengeType.fiberBuilder:
        return sc.expenditure;
      case ChallengeType.produceBooster:
        return sc.carbs;
      case ChallengeType.micronutrientFix:
        return sc.neutralInfo;
      case ChallengeType.scaleCadence:
        return sc.calories;
      case ChallengeType.trainingConsistency:
        return sc.caloriesSecondary;
      case ChallengeType.nightCapTamer:
        return sc.trendWeight;
      case ChallengeType.recompMeasure:
        return sc.success;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final themeColor = _colorForType(sc, challenge.type);
    final iconData = _iconForType(challenge.type);
    final isDone = challenge.isFulfilled;
    final progress = challenge.progressFraction;
    final db = ref.watch(databaseProvider);
    final profile = ref.watch(userProfileProvider);

    final inlineHints = ref.watch(challengeWholeFoodHintsProvider(challenge));

    return SiqueTonalCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderRadius: AppRadii.cardLarge,
      borderColor: isDone ? sc.success.withValues(alpha: 0.5) : sc.cardBorder,
      boxShadow: isDone
          ? [
              BoxShadow(
                color: sc.success.withValues(alpha: 0.12),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ]
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isDone)
                const SiqueTrophyRingIllustration(size: 36)
              else
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.14),
                    borderRadius: AppRadii.mdBorderRadius,
                  ),
                  child: Icon(iconData, size: 20, color: themeColor),
                ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          challenge.title,
                          style: AppTypography.titleSmall.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (challenge.isWildcard)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: sc.warning.withValues(alpha: 0.18),
                              borderRadius: AppRadii.smBorderRadius,
                              border: Border.all(
                                color: sc.warning.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              'WILDCARD',
                              style: AppTypography.labelSmall.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: sc.warning,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        if (isDone)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: themeColor.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 13,
                                  color: themeColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'COMPLETED',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: themeColor,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      challenge.description,
                      style: AppTypography.bodySmall.copyWith(
                        color: sc.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (inlineHints.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final hint in inlineHints)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: sc.cardElevated,
                      borderRadius: AppRadii.smBorderRadius,
                      border: Border.all(color: sc.cardBorder),
                    ),
                    child: Text(
                      '${WholeFoodHintService.shortFoodName(hint.name)} · ${hint.badge}',
                      style: AppTypography.labelSmall.copyWith(
                        fontSize: 10,
                        color: sc.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),

          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 7,
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: sc.cardElevated,
                valueColor: AlwaysStoppedAnimation<Color>(themeColor),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Progress Metric, 7-Day Dot Strip & Auto-Synced Actions
          _buildFooterStrip(context, ref, db, profile, themeColor, isDone),
        ],
      ),
    );
  }

  Widget _buildFooterStrip(
    BuildContext context,
    WidgetRef ref,
    AppDatabase db,
    UserProfile profile,
    Color themeColor,
    bool isDone,
  ) {
    final sc = context.sc;
    final dots = ref.watch(challengeCompletionDotsProvider(challenge));
    const dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final supportsFoods = !challenge.isWildcard &&
        ((challenge.hintFoodIds != null && challenge.hintFoodIds!.isNotEmpty) ||
            challenge.ruleKind == 'food_gap' ||
            challenge.type == ChallengeType.proteinAnchor ||
            challenge.type == ChallengeType.proteinVolume ||
            challenge.type == ChallengeType.fiberBuilder ||
            challenge.type == ChallengeType.produceBooster ||
            challenge.type == ChallengeType.micronutrientFix);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${challenge.currentValue.toStringAsFixed(challenge.currentValue % 1 == 0 ? 0 : 1)} / ${challenge.targetValue.toStringAsFixed(challenge.targetValue % 1 == 0 ? 0 : 1)} ${challenge.unit} · Auto-synced',
                  style: AppTypography.numericCaption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: sc.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(7, (i) {
                final hit = i < dots.length && dots[i];
                final wd = (challenge.weekStartDate.weekday - 1 + i) % 7;
                return Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Column(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hit ? themeColor : sc.cardElevated,
                          border: Border.all(
                            color: hit ? themeColor : sc.cardBorder,
                            width: 1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dayLabels[wd],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: sc.textMuted,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (supportsFoods)
              SiqueBouncy(
                key: Key('challenge_foods_${challenge.id}'),
                scaleDown: 0.96,
                semanticLabel: 'Foods that fix this',
                onTap: () =>
                    _showFixingFoodsSheet(context, db, profile, themeColor),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.12),
                    borderRadius: AppRadii.mdBorderRadius,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.restaurant_rounded,
                          size: 14, color: themeColor),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Foods that fix this',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            fontWeight: FontWeight.w700,
                            color: themeColor,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (!isDone) ...[
              SiqueBouncy(
                key: Key('challenge_swap_${challenge.id}'),
                scaleDown: 0.96,
                semanticLabel: 'Swap challenge',
                onTap: () async {
                  final hadZeroProgress = challenge.currentValue == 0;
                  if (!hadZeroProgress) {
                    final confirmed = await _confirmSlotReplace(
                      context,
                      title: 'Swap active challenge?',
                      body:
                          'You already have progress on this challenge. Swapping will replace it within the same slot.',
                      actionLabel: 'Swap',
                    );
                    if (!confirmed || !context.mounted) return;
                  }
                  final notifier = ref.read(weeklyChallengesProvider.notifier);
                  final result = notifier.swapChallenge(challenge.id);
                  if (hadZeroProgress && result != null && context.mounted) {
                    final messenger = ScaffoldMessenger.of(context);
                    messenger.hideCurrentSnackBar();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text('Swapped "${challenge.title}"'),
                        action: SnackBarAction(
                          label: 'Undo',
                          textColor: sc.activeBlue,
                          onPressed: () {
                            notifier.restoreReplacedChallenge(
                              previous: result.previous,
                              replacementId: result.replacementId,
                            );
                          },
                        ),
                        duration: const Duration(seconds: 5),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: sc.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.swap_horiz_rounded,
                          size: 14, color: sc.textSecondary),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Swap',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            fontWeight: FontWeight.w700,
                            color: sc.textSecondary,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SiqueBouncy(
                key: Key('challenge_not_for_me_${challenge.id}'),
                scaleDown: 0.96,
                semanticLabel: 'Not for me, retire challenge',
                onTap: () async {
                  final hadZeroProgress = challenge.currentValue == 0;
                  if (!hadZeroProgress) {
                    final confirmed = await _confirmSlotReplace(
                      context,
                      title: 'Hide this challenge?',
                      body:
                          'We will retire this challenge until you reset hidden challenges in Settings and refill this slot.',
                      actionLabel: 'Not for me',
                    );
                    if (!confirmed || !context.mounted) return;
                  }
                  AppHaptics.selectionClick();
                  final notifier = ref.read(weeklyChallengesProvider.notifier);
                  final result = notifier.notForMeChallenge(challenge.id);
                  if (hadZeroProgress && result != null && context.mounted) {
                    final messenger = ScaffoldMessenger.of(context);
                    messenger.hideCurrentSnackBar();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text('Hidden "${challenge.title}"'),
                        action: SnackBarAction(
                          label: 'Undo',
                          textColor: sc.activeBlue,
                          onPressed: () {
                            notifier.restoreReplacedChallenge(
                              previous: result.previous,
                              replacementId: result.replacementId,
                              unretireTemplate: true,
                            );
                          },
                        ),
                        duration: const Duration(seconds: 5),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: sc.cardElevated,
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(color: sc.cardBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.visibility_off_outlined,
                          size: 14, color: sc.textMuted),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Not for me',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSmall.copyWith(
                            fontWeight: FontWeight.w700,
                            color: sc.textMuted,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Future<bool> _confirmSlotReplace(
    BuildContext context, {
    required String title,
    required String body,
    required String actionLabel,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.sc.cardSurface,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  void _showFixingFoodsSheet(
    BuildContext context,
    AppDatabase db,
    UserProfile profile,
    Color themeColor,
  ) {
    final foods = WholeFoodHintService.suggestFixingFoods(
      db,
      challenge,
      dietType: profile.dietType,
      userAllergies: profile.allergies,
    ).take(3).toList();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.sc.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.topXlBorderRadius,
      ),
      builder: (ctx) {
        final sheetSc = ctx.sc;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Top Foods for ${challenge.title}',
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (foods.isEmpty)
                  Text(
                    'Log whole foods matching this target to auto-sync your 7-day dots.',
                    style: AppTypography.bodyMedium.copyWith(
                      color: sheetSc.textSecondary,
                    ),
                  )
                else
                  for (final f in foods)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: themeColor.withValues(alpha: 0.16),
                        child: Icon(Icons.bolt_rounded,
                            color: themeColor, size: 18),
                      ),
                      title: Text(
                        f.name,
                        style: AppTypography.titleSmall,
                      ),
                      trailing: Text(
                        f.badge,
                        style: AppTypography.labelMedium.copyWith(
                          color: themeColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.info_outline_rounded,
                        size: 14,
                        color: sheetSc.textMuted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        kDietAllergenDisclaimerText,
                        style: AppTypography.bodySmall.copyWith(
                          color: sheetSc.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
