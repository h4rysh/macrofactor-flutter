import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/local/dao/nutrient_explorer_dao.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/ui_query_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_secondary_controls.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// 36-Biomarker Nutrient Explorer with 7d/14d/30d rolling averages,
/// coverage transparency, top food contributors, and custom micro_goals.
class NutrientExplorerScreen extends ConsumerStatefulWidget {
  const NutrientExplorerScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const NutrientExplorerScreen());

  @override
  ConsumerState<NutrientExplorerScreen> createState() =>
      _NutrientExplorerScreenState();
}

class _NutrientExplorerScreenState
    extends ConsumerState<NutrientExplorerScreen> {
  int _windowDays = 7;
  String _category = 'all';

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final now = ref.watch(clockProvider)();
    final data = ref.watch(nutrientWindowProvider(_windowDays));

    final filtered = _category == 'all'
        ? data.items
        : data.items.where((i) => i.category == _category).toList();

    return Scaffold(
      backgroundColor: context.sc.background,
      appBar: AppBar(
        backgroundColor: context.sc.background,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded, size: 19),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Nutrient Explorer'),
      ),
      body: SafeArea(
        top: false,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.isEmpty ? 2 : filtered.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Window selector + Coverage Transparency
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final d in [7, 14, 30])
                        SiquePillChip(
                          label: '${d}d',
                          selected: _windowDays == d,
                          onSelected: (_) => setState(() => _windowDays = d),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: context.sc.cardSurface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: context.sc.cardBorder),
                        ),
                        child: Text(
                          'Data coverage: ${data.coveragePct.round()}%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: context.sc.textSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry in const [
                          ('all', 'All'),
                          ('vitamin', 'Vitamins'),
                          ('mineral', 'Minerals'),
                          ('lipid', 'Lipids'),
                          ('amino', 'Amino Acids'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: SiquePillChip(
                              label: entry.$2,
                              selected: _category == entry.$1,
                              onSelected: (_) =>
                                  setState(() => _category = entry.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              );
            }
            if (filtered.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Center(
                  child: Text(
                    'No biomarkers match this category.',
                    style: TextStyle(
                      color: context.sc.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            }
            return _buildNutrientTile(context, db, filtered[index - 1], now);
          },
        ),
      ),
    );
  }

  Widget _buildNutrientTile(
    BuildContext context,
    AppDatabase db,
    BiomarkerSummary item,
    DateTime now,
  ) {
    final ratio = item.ratio.clamp(0.0, 1.0);
    final pct = (item.ratio * 100).round();
    final isOverUl =
        item.upperLimit != null && item.avgDailyIntake > item.upperLimit!;
    final barColor = isOverUl
        ? context.sc.warning
        : (ratio >= 0.80 ? context.sc.success : context.sc.accent);

    return Card(
      color: context.sc.cardSurface,
      margin: const EdgeInsets.only(bottom: 10),
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.lgBorderRadius,
      ),
      child: SiqueSettingsRow(
        onTap: () => _showDetailSheet(context, db, item, now),
        title: Row(
          children: [
            Expanded(
              child: Text(
                item.displayName,
                style: TextStyle(
                  color: context.sc.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
            if (isOverUl)
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: context.sc.cardElevated,
                  borderRadius: AppRadii.smBorderRadius,
                  border: Border.all(
                    color: context.sc.warning.withValues(alpha: 0.6),
                  ),
                ),
                child: Text(
                  'Over UL',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: context.sc.warning,
                  ),
                ),
              ),
            if (item.isCustomGoal)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Icon(
                  Icons.star_rounded,
                  size: 14,
                  color: context.sc.activeBlueText,
                ),
              ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '${item.avgDailyIntake.toStringAsFixed(1)} / ${item.targetAmount < 10 ? item.targetAmount.toStringAsFixed(1) : item.targetAmount.toStringAsFixed(0)} ${item.unit} ($pct%)',
                  style: TextStyle(
                    color: context.sc.textSecondary,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: SiqueAnimatedBar(
            fraction: ratio,
            color: barColor,
            trackColor: context.sc.cardElevated,
            thickness: 6,
            borderRadius: BorderRadius.circular(4),
            semanticLabel: '${item.displayName} progress',
          ),
        ),
      ),
    );
  }

  void _showDetailSheet(
    BuildContext context,
    AppDatabase db,
    BiomarkerSummary item,
    DateTime now,
  ) {
    final contributors = db.loadNutrientTopContributors(
      nutrientId: item.nutrientId,
      windowDays: _windowDays,
      referenceDate: now,
    );
    final targetCtrl = TextEditingController(
      text: item.targetAmount < 10
          ? item.targetAmount.toStringAsFixed(1)
          : item.targetAmount.toStringAsFixed(0),
    );
    String? targetError;

    showSiqueSheet<void>(
      context: context,
      backgroundColor: context.sc.cardSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.displayName} (${_windowDays}d Avg)',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: context.sc.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Top food contributors',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: sheetCtx.sc.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                if (contributors.isEmpty)
                  Text(
                    'No logged foods with tracked data for this nutrient in this window.',
                    style: TextStyle(
                      color: sheetCtx.sc.textMuted,
                      fontSize: 12,
                    ),
                  )
                else
                  for (final c in contributors)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              c.foodName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.sc.textPrimary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Text(
                            '${c.totalAmount.toStringAsFixed(1)} ${item.unit}',
                            style: TextStyle(
                              color: context.sc.activeBlueText,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 14),
                TextField(
                  controller: targetCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [LengthLimitingTextInputFormatter(8)],
                  decoration: InputDecoration(
                    labelText: 'Custom Daily Target (${item.unit})',
                    errorText: targetError,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (item.isCustomGoal) ...[
                      TextButton(
                        onPressed: () {
                          db.diaryToolsDao.deleteCustomMicroGoal(
                            item.nutrientId,
                          );
                          ref
                              .read(cloudSyncStateProvider.notifier)
                              .deleteMicroGoal(item.nutrientId);
                          ref.read(foodLogsRevisionProvider.notifier).bump();
                          Navigator.pop(ctx);
                        },
                        child: const Text('Reset'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    ElevatedButton(
                      onPressed: () {
                        final v = double.tryParse(
                          targetCtrl.text.replaceAll(',', '.'),
                        );
                        if (v != null && v.isFinite && v > 0 && v <= 100000) {
                          db.diaryToolsDao.setCustomMicroGoal(
                            item.nutrientId,
                            v,
                          );
                          ref
                              .read(cloudSyncStateProvider.notifier)
                              .syncMicroGoal(item.nutrientId, v);
                          ref.read(foodLogsRevisionProvider.notifier).bump();
                          Navigator.pop(ctx);
                        } else {
                          setSheetState(() {
                            targetError = 'Enter a valid value (1–100,000)';
                          });
                        }
                      },
                      child: const Text('Save Goal'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(targetCtrl.dispose);
  }
}
