import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/utils/unit_formatter.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_theme.dart';
import '../sique_empty_state.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';

/// Modal sheet showing historical weekly coaching check-ins.
/// Styled with matte obsidian surface card and countdown banner.
class CheckinHistorySheet extends ConsumerWidget {
  const CheckinHistorySheet({super.key});

  bool _hasRollbackSnapshot(CoachingCheckIn item) {
    return (item.previousProgramJson?.trim().isNotEmpty ?? false) &&
        (item.previousProfileJson?.trim().isNotEmpty ?? false) &&
        (item.previousChallengesJson?.trim().isNotEmpty ?? false);
  }

  Future<void> _confirmAndRevert(BuildContext context, WidgetRef ref) async {
    final confirmed = await showSiqueDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final sc = dialogCtx.sc;
        return AlertDialog(
          backgroundColor: sc.cardSurface,
          title: Text(
            'Revert Last Check-In?',
            style: TextStyle(color: sc.textPrimary),
          ),
          content: Text(
            'This restores your previous macro program, profile settings, and prior weekly challenges. Any new-week challenge progress will be discarded.',
            style: TextStyle(color: sc.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('confirm_revert_checkin_btn'),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: sc.errorText,
                foregroundColor: sc.buttonForeground,
              ),
              child: const Text('Revert Check-In'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    final sc = context.sc;
    final reverted = ref
        .read(weeklyMacroProgramProvider.notifier)
        .revertLastCheckIn();
    if (!context.mounted) return;
    if (reverted) {
      AppHaptics.warningFeedback();
      AppSounds.errorKnock();
      final navigator = Navigator.of(context);
      final bg = sc.cardElevated;
      if (navigator.canPop()) {
        navigator.pop();
      }
      final navContext = navigator.context;
      if (navContext.mounted) {
        showSiqueSnackBar(
          navContext,
          'Last check-in reverted.',
          aboveDock: true,
          backgroundColor: bg,
          overlay: navigator.overlay,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final history = ref.watch(coachingCheckInHistoryProvider);
    final status = ref.watch(checkInRecommendationV2Provider);
    final useImperial = ref.watch(useImperialUnitsProvider);
    final now = ref.watch(clockProvider)();

    final daysLeft = status.daysUntilNextCheckIn;
    final nextDate = DateTime(
      now.year,
      now.month,
      now.day + (daysLeft > 0 ? daysLeft : 0),
    );
    final formattedDate = DateFormat('MMM d, yyyy').format(nextDate);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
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
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 8)),
                // Title
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Check-In History',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: sc.textPrimary,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, color: sc.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (history.isEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: sc.cardElevated,
                      borderRadius: AppRadii.lgBorderRadius,
                      border: Border.all(color: sc.cardBorder, width: 1),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: sc.activeBlue.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.event_available_rounded,
                            color: sc.activeBlue,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Next Coaching Check-In',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: sc.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                daysLeft <= 0
                                    ? 'Due today ($formattedDate)'
                                    : '$formattedDate (in $daysLeft ${daysLeft == 1 ? 'day' : 'days'})',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: sc.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const SiqueEmptyState(
                    icon: Icons.history_toggle_off_rounded,
                    title: 'No Check-Ins Yet',
                    message:
                        'Weekly check-in logs will appear here after your first review.',
                  ),
                ] else
                  Flexible(
                    child: ListView.separated(
                      physics: const ClampingScrollPhysics(),
                      itemCount: history.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final item = history[index];
                        final dateStr = DateFormat(
                          'MMM d, yyyy',
                        ).format(item.checkInDate);
                        final delta =
                            item.recommendedCalories - item.previousCalories;
                        final isSurplus = delta > 0;

                        return Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: sc.background,
                            borderRadius: AppRadii.lgBorderRadius,
                            border: Border.all(color: sc.cardBorder, width: 1),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    dateStr,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: sc.textPrimary,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: item.isAccepted
                                          ? sc.success.withValues(alpha: 0.14)
                                          : sc.cardElevated,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      item.isAccepted
                                          ? 'Accepted'
                                          : 'Kept Current',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: item.isAccepted
                                            ? sc.success
                                            : sc.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${item.previousCalories.round()} → ${item.recommendedCalories.round()} kcal',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: sc.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    delta == 0
                                        ? '(0)'
                                        : '(${isSurplus ? '+' : ''}${delta.round()} kcal)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isSurplus
                                          ? sc.carbs
                                          : sc.activeBlueText,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Weight Trend: ${UnitFormatter.formatWeight(item.weightTrendKg, useLbs: useImperial)} • Burn: ${item.expenditureKcal.round()} kcal',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: sc.textSecondary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (item.statusNote.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  item.statusNote,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: sc.textSecondary,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                              if (index == 0 && _hasRollbackSnapshot(item)) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    key: const Key('revert_last_checkin_btn'),
                                    onPressed: () =>
                                        _confirmAndRevert(context, ref),
                                    icon: const Icon(
                                      Icons.undo_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Revert Last Check-In'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: sc.errorText,
                                      side: BorderSide(
                                        color: sc.errorText.withValues(
                                          alpha: 0.45,
                                        ),
                                      ),
                                      minimumSize: const Size(0, 44),
                                      shape: const RoundedRectangleBorder(
                                        borderRadius: AppRadii.mdBorderRadius,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
