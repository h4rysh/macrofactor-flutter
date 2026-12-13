import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_badge.dart';
import 'package:sique/presentation/widgets/sique_tonal_card.dart';

/// Section 3: Weekly Consistency Tracker showing 7-day visual indicator.
class WorkoutConsistencyTracker extends ConsumerWidget {
  const WorkoutConsistencyTracker({super.key});

  static const List<String> _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sc = context.sc;
    final stats = ref.watch(workoutStatsProvider);
    final todayWeekday =
        ref.watch(clockProvider)().weekday; // 1 = Monday, 7 = Sunday

    return SiqueTonalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 18,
                color: sc.activeBlue,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Weekly Consistency',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: sc.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SiqueBadge(
                label: '${stats.formattedWeeklyFrequency} / wk',
                color: sc.activeBlue,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(7, (index) {
              final weekday = index + 1; // 1 to 7
              final isActive = stats.activeDaysThisWeek.contains(weekday);
              final isToday = weekday == todayWeekday;
              return _buildDayPill(
                sc: sc,
                label: _dayLabels[index],
                isActive: isActive,
                isToday: isToday,
              );
            }),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '${stats.workoutsThisWeek} sessions this week',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    color: sc.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '4-wk avg: ${stats.formattedWeeklyFrequency} / wk',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12,
                    color: sc.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDayPill({
    required SiqueColors sc,
    required String label,
    required bool isActive,
    required bool isToday,
  }) {
    return Column(
      children: [
        Container(
          width: 38,
          height: 44,
          decoration: BoxDecoration(
            color: isActive
                ? sc.activeBlue.withValues(alpha: 0.25)
                : sc.cardElevated,
            borderRadius: AppRadii.mdBorderRadius,
            border: Border.all(
              color: isActive
                  ? sc.activeBlue
                  : (isToday
                      ? sc.textSecondary.withValues(alpha: 0.6)
                      : sc.cardBorder),
              width: isToday ? 1.5 : 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      isActive || isToday ? FontWeight.w800 : FontWeight.w500,
                  color: isActive
                      ? sc.activeBlueText
                      : (isToday ? sc.textPrimary : sc.textMuted),
                ),
              ),
              const SizedBox(height: 2),
              if (isActive)
                Icon(
                  Icons.check_rounded,
                  size: 12,
                  color: sc.activeBlue,
                )
              else
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isToday ? sc.textMuted : Colors.transparent,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
