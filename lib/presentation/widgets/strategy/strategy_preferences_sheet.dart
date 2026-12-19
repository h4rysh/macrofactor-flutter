import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/challenge_slot_replacer.dart';
import 'package:sique/presentation/theme/extensions/sique_colors.dart';
import 'package:sique/presentation/theme/tokens/app_haptics.dart';
import 'package:sique/presentation/theme/tokens/app_radii.dart';
import 'package:sique/presentation/theme/tokens/app_spacing.dart';
import 'package:sique/presentation/theme/tokens/app_typography.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';

/// Best-effort diet & allergen tag notice shared across onboarding, settings,
/// and whole-food challenge hints.
const String kDietAllergenDisclaimerText =
    'Tags are best-effort; verify ingredients before eating.';

/// Reusable multi-select allergen filter chips + best-effort tag notice.
class AllergyFilterChips extends StatelessWidget {
  const AllergyFilterChips({
    super.key,
    required this.selectedAllergies,
    required this.onChanged,
  });

  final Set<String> selectedAllergies;
  final ValueChanged<Set<String>> onChanged;

  static String labelForAllergen(String allergen) {
    return switch (allergen.toLowerCase()) {
      'nuts' => 'Nuts',
      'shellfish' => 'Shellfish',
      'gluten' => 'Gluten',
      'soy' => 'Soy',
      'dairy' => 'Dairy',
      _ => allergen,
    };
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final allergen in UserProfile.canonicalAllergens)
              _AllergyChip(
                key: Key('allergy_chip_$allergen'),
                label: labelForAllergen(allergen),
                isSelected: selectedAllergies.contains(allergen),
                onTap: () {
                  final next = Set<String>.from(selectedAllergies);
                  if (next.contains(allergen)) {
                    next.remove(allergen);
                  } else {
                    next.add(allergen);
                  }
                  onChanged(Set.unmodifiable(next));
                },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: sc.textMuted,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                kDietAllergenDisclaimerText,
                style: AppTypography.bodySmall.copyWith(
                  color: sc.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AllergyChip extends StatelessWidget {
  const _AllergyChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return SiqueBouncy(
      semanticLabel: '$label allergy exclusion',
      onTap: () {
        AppHaptics.selectionClick();
        onTap();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: isSelected ? sc.accentSoft : sc.cardElevated,
          borderRadius: AppRadii.mdBorderRadius,
          border: Border.all(
            color: isSelected ? sc.accent : sc.cardBorder,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 16,
              color: isSelected ? sc.accent : sc.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.labelMedium.copyWith(
                color: isSelected ? sc.textPrimary : sc.textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable Diet, Allergies, Extreme Wildcards & Retired Challenge Reset card
/// usable both inside [StrategyPreferencesSheet] and Strategy Settings.
class StrategyPreferencesSection extends ConsumerWidget {
  const StrategyPreferencesSection({super.key});

  static const List<({String slug, String label})> _dietOptions = [
    (slug: 'pure_veg', label: 'Pure Veg'),
    (slug: 'eggetarian', label: 'Eggetarian'),
    (slug: 'non_veg', label: 'Non-Veg'),
    (slug: 'vegan', label: 'Vegan'),
  ];

  static String dietDisplayName(String dietType) {
    final normalized = dietType.trim().toLowerCase();
    return switch (normalized) {
      'pure_veg' || 'vegetarian' => 'Pure Veg',
      'eggetarian' => 'Eggetarian',
      'non_veg' || 'standard' => 'Non-Veg',
      'vegan' => 'Vegan',
      _ => 'Balanced',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final profile = ref.watch(userProfileProvider);
    final db = ref.watch(databaseProvider);
    ref.watch(challengeSettingsRevisionProvider);

    final uid = db.currentUserId;
    final extremeEnabled = db.settingsDao
            .getSetting(
              'challenges_extreme_wildcards_enabled',
              'false',
              userId: uid,
            )
            .toLowerCase() ==
        'true';
    final retiredCount =
        ChallengeSlotReplacer.loadRetiredTemplateIds(db, uid).length;

    return SiqueTonalCard(
      borderRadius: AppRadii.cardLarge,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DIET, ALLERGIES & CHALLENGES',
            style: AppTypography.labelMedium.copyWith(
              fontWeight: FontWeight.w800,
              color: sc.textSecondary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Dietary Pattern
          const Text(
            'Dietary Pattern',
            style: AppTypography.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final opt in _dietOptions)
                SiqueBouncy(
                  key: Key('strategy_diet_chip_${opt.slug}'),
                  semanticLabel: '${opt.label} diet pattern',
                  onTap: () {
                    AppHaptics.selectionClick();
                    db.setSetting('dietary_preference', opt.slug);
                    ref.read(userProfileProvider.notifier).updateProfile(
                          profile.copyWith(dietType: opt.slug),
                          regenerateProgram: false,
                        );
                    ref
                        .read(challengeSettingsRevisionProvider.notifier)
                        .state++;
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: profile.dietType == opt.slug
                          ? sc.activeBlue.withValues(alpha: 0.16)
                          : sc.cardElevated,
                      borderRadius: AppRadii.mdBorderRadius,
                      border: Border.all(
                        color: profile.dietType == opt.slug
                            ? sc.activeBlue
                            : sc.cardBorder,
                        width: profile.dietType == opt.slug ? 1.5 : 1.0,
                      ),
                    ),
                    child: Text(
                      opt.label,
                      style: AppTypography.labelMedium.copyWith(
                        color: profile.dietType == opt.slug
                            ? sc.activeBlueText
                            : sc.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Allergies Multi-Select
          const Text(
            'Allergies & Exclusions',
            style: AppTypography.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          AllergyFilterChips(
            selectedAllergies: profile.allergies,
            onChanged: (nextAllergies) {
              ref.read(userProfileProvider.notifier).updateProfile(
                    profile.copyWith(allergies: nextAllergies),
                    regenerateProgram: false,
                  );
              ref.read(challengeSettingsRevisionProvider.notifier).state++;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Divider(color: sc.cardBorder, height: 1),
          const SizedBox(height: AppSpacing.md),

          // Extreme Wildcard Challenges Switch
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Extreme Wildcard Challenges',
                      style: AppTypography.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Allow 800 kcal Spike Day & 20h Clean Fast wildcards.',
                      style: AppTypography.bodySmall
                          .copyWith(color: sc.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Switch(
                key: const Key('strategy_extreme_wildcards_switch'),
                value: extremeEnabled,
                onChanged: (enabled) {
                  AppHaptics.selectionClick();
                  db.settingsDao.setSetting(
                    'challenges_extreme_wildcards_enabled',
                    enabled ? 'true' : 'false',
                    userId: uid,
                  );
                  ref.read(challengeSettingsRevisionProvider.notifier).state++;
                  ref.read(cloudSyncStateProvider.notifier).syncRootState();
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Reset Retired Challenges Button
          SizedBox(
            width: double.infinity,
            child: Semantics(
              hint: retiredCount == 0 ? 'No retired challenges to reset' : null,
              child: OutlinedButton.icon(
                key: const Key('reset_retired_challenges_btn'),
                onPressed: retiredCount == 0
                    ? null
                    : () {
                        AppHaptics.lightImpact();
                        ref
                            .read(weeklyChallengesProvider.notifier)
                            .resetRetiredTemplates();
                        showSiqueSnackBar(
                          context,
                          'Retired challenges reset',
                          backgroundColor: sc.cardElevated,
                        );
                      },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  retiredCount > 0
                      ? 'Reset Retired Challenges ($retiredCount)'
                      : 'Reset Retired Challenges',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: sc.textPrimary,
                  disabledForegroundColor: sc.textMuted,
                  side: BorderSide(color: sc.cardBorder),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadii.mdBorderRadius,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal bottom sheet hosting [StrategyPreferencesSection].
class StrategyPreferencesSheet extends StatelessWidget {
  const StrategyPreferencesSheet({super.key});

  static Future<void> show(BuildContext context) {
    final sc = context.sc;
    return showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: sc.background,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.topXlBorderRadius,
      ),
      builder: (_) => const StrategyPreferencesSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sc = context.sc;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 12)),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Diet, Allergies & Preferences',
                      style: AppTypography.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: sc.textSecondary),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const StrategyPreferencesSection(),
            ],
          ),
        ),
      ),
    );
  }
}
