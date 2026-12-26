import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Card for selecting protein intake preference (Moderate, High, Extra High).
class ProteinPreferenceCard extends ConsumerWidget {
  const ProteinPreferenceCard({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          Text(
            'Protein Target Strategy',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.sc.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Protein intake protects lean body mass during energy deficits and supports muscle protein synthesis.',
            style: TextStyle(fontSize: 12, color: context.sc.textSecondary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: ProteinPreference.values.map((pref) {
              final isSelected = profile.proteinPreference == pref;
              return Semantics(
                selected: isSelected,
                button: true,
                label: 'Protein preference: ${pref.displayName}',
                child: ChoiceChip(
                  label: Text(
                    pref.displayName,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? context.sc.buttonText
                          : context.sc.textSecondary,
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: context.sc.protein,
                  backgroundColor: context.sc.cardElevated,
                  side: BorderSide(
                    color: isSelected
                        ? context.sc.protein
                        : context.sc.cardBorder,
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      AppHaptics.selectionClick();
                      ref
                          .read(userProfileProvider.notifier)
                          .updateProfile(
                            profile.copyWith(proteinPreference: pref),
                          );
                    }
                  },
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
