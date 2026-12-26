import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/nutrient_explorer_screen.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_empty_state.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// Bottom sheet displaying aggregated daily micronutrient intake vs RDA
/// from sparse ICMR-NIN / USDA `food_nutrients` mappings.
class MicronutrientBreakdownSheet extends ConsumerWidget {
  const MicronutrientBreakdownSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const MicronutrientBreakdownSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final micros = ref.watch(dailyMicronutrientsProvider);
    final selectedDateStr = ref.watch(selectedDateProvider);
    final now = ref.watch(clockProvider)();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final parsedDate = DateTime.tryParse(selectedDateStr);
    final isToday = selectedDateStr == todayStr;
    final datePhrase = isToday
        ? 'today'
        : (parsedDate != null
              ? 'on ${DateFormat('MMM d').format(parsedDate)}'
              : 'on $selectedDateStr');

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.80,
      ),
      decoration: BoxDecoration(
        color: context.sc.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: context.sc.cardBorder, width: 0.8),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 10)),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Micronutrients & Electrolytes',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: context.sc.textPrimary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final nav = Navigator.of(context);
                      nav.pop();
                      nav.push(NutrientExplorerScreen.route());
                    },
                    icon: const Icon(Icons.explore_outlined, size: 16),
                    label: const Text('36 Biomarkers'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Estimated from verified ICMR-NIN & USDA food entries logged $datePhrase.',
                style: TextStyle(fontSize: 12, color: context.sc.textSecondary),
              ),
              const SizedBox(height: 14),
              if (micros.isEmpty)
                SiqueEmptyState(
                  icon: Icons.science_outlined,
                  title: 'No micronutrient data yet',
                  message:
                      'Log meals $datePhrase to see your estimated vitamin, mineral, and electrolyte intake.',
                )
              else
                Flexible(
                  child: ListView.separated(
                    itemCount: micros.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) =>
                        _NutrientProgressRow(item: micros[idx]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NutrientProgressRow extends StatelessWidget {
  const _NutrientProgressRow({required this.item});

  final DailyMicronutrientIntake item;

  @override
  Widget build(BuildContext context) {
    final def = item.definition;
    final pct = item.percentOfRda;
    final progress = (pct / 100.0).clamp(0.0, 1.0);
    final Color barColor;
    if (item.exceedsUpperLimit) {
      barColor = context.sc.warning;
    } else if (pct >= 90) {
      barColor = context.sc.accent;
    } else if (pct >= 40) {
      barColor = context.sc.accentStrong;
    } else {
      barColor = context.sc.textSecondary;
    }

    final targetText = item.targetAmount != null
        ? '/ ${item.targetAmount!.toStringAsFixed(item.targetAmount! >= 100 ? 0 : 1)} ${def.unit}'
        : def.unit;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.sc.cardElevated,
        borderRadius: AppRadii.mdBorderRadius,
        border: Border.all(color: context.sc.cardBorder, width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  def.displayName,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.sc.textPrimary,
                  ),
                ),
              ),
              Text(
                '${item.consumedAmount.toStringAsFixed(item.consumedAmount >= 100 ? 0 : 1)} $targetText (${pct.round()}%)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: barColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SiqueAnimatedBar(
            fraction: progress,
            color: barColor,
            trackColor: context.sc.background,
            thickness: 6,
            borderRadius: BorderRadius.circular(4),
            semanticLabel: '${def.displayName} daily target',
          ),
        ],
      ),
    );
  }
}
