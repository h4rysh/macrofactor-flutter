import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';

/// Floating multi-select action bar for Batch Copy, Batch Move, and Batch Delete.
class BatchDiaryToolbar extends ConsumerWidget {
  const BatchDiaryToolbar({
    super.key,
    required this.selectedIds,
    required this.dayLogs,
    required this.onClear,
  });

  final Set<int> selectedIds;
  final List<DailyFoodLogEntry> dayLogs;
  final VoidCallback onClear;

  List<DailyFoodLogEntry> get _selectedEntries =>
      dayLogs.where((e) => selectedIds.contains(e.id)).toList();

  DateTime _resolveInitialPickerDate(
    WidgetRef ref,
    DateTime now,
    DateTime maxDate,
  ) {
    final selectedStr = ref.read(selectedDateProvider);
    final parsed = DateTime.tryParse(selectedStr) ?? now;
    if (parsed.isAfter(maxDate)) return maxDate;
    if (parsed.isBefore(DateTime(2020))) return DateTime(2020);
    return parsed;
  }

  Future<void> _batchCopyToDate(BuildContext context, WidgetRef ref) async {
    final now = ref.read(clockProvider)();
    final maxDate = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 7));
    final picked = await showDatePicker(
      context: context,
      initialDate: _resolveInitialPickerDate(ref, now, maxDate),
      firstDate: DateTime(2020),
      lastDate: maxDate,
    );
    if (picked == null || !context.mounted) return;
    final notifier = ref.read(dailyFoodLogsProvider.notifier);
    final dateStr = DateFormat('yyyy-MM-dd').format(picked);
    final selected = _selectedEntries;
    final entries = selected.map((entry) {
      final n = entry.food.calculateNutrition(
        quantity: entry.quantity,
        unit: entry.portionUnit,
        oilModifier: entry.oilModifier,
      );
      return FoodLogEntry(
        id: 0,
        date: dateStr,
        mealType: entry.mealType,
        foodId: entry.food.id,
        foodName: entry.food.name,
        servingQuantity: entry.quantity,
        unitName: entry.portionUnit.unitName,
        gramWeight: n.totalGrams,
        calories: n.calories,
        protein: n.protein,
        carbs: n.carbs,
        fat: n.fat,
        fiber: n.fiber,
        oilModifier: entry.oilModifier,
        loggedAt: DateTime(
          picked.year,
          picked.month,
          picked.day,
          entry.loggedAt.hour,
          entry.loggedAt.minute,
        ),
        iconSvg: entry.iconSvg,
      );
    }).toList();
    notifier.addEntries(entries);
    final count = entries.length;
    onClear();
    showSiqueSnackBar(
      context,
      'Copied $count ${count == 1 ? 'item' : 'items'} to ${DateFormat('MMM d').format(picked)}',
      aboveDock: true,
    );
  }

  Future<void> _batchMoveToDate(BuildContext context, WidgetRef ref) async {
    final now = ref.read(clockProvider)();
    final maxDate = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 7));
    final currentSelectedStr = ref.read(selectedDateProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _resolveInitialPickerDate(ref, now, maxDate),
      firstDate: DateTime(2020),
      lastDate: maxDate,
    );
    if (picked == null || !context.mounted) return;
    final dateStr = DateFormat('yyyy-MM-dd').format(picked);
    if (dateStr == currentSelectedStr) {
      showSiqueSnackBar(
        context,
        'Selected items are already on ${DateFormat('MMM d').format(picked)}',
        aboveDock: true,
      );
      return;
    }
    final notifier = ref.read(dailyFoodLogsProvider.notifier);
    final selected = _selectedEntries;
    final entries = selected.map((entry) {
      final n = entry.food.calculateNutrition(
        quantity: entry.quantity,
        unit: entry.portionUnit,
        oilModifier: entry.oilModifier,
      );
      return FoodLogEntry(
        id: 0,
        date: dateStr,
        mealType: entry.mealType,
        foodId: entry.food.id,
        foodName: entry.food.name,
        servingQuantity: entry.quantity,
        unitName: entry.portionUnit.unitName,
        gramWeight: n.totalGrams,
        calories: n.calories,
        protein: n.protein,
        carbs: n.carbs,
        fat: n.fat,
        fiber: n.fiber,
        oilModifier: entry.oilModifier,
        loggedAt: DateTime(
          picked.year,
          picked.month,
          picked.day,
          entry.loggedAt.hour,
          entry.loggedAt.minute,
        ),
        iconSvg: entry.iconSvg,
      );
    }).toList();
    notifier.addEntries(entries);
    notifier.removeEntries(selected.map((e) => e.id).whereType<int>().toList());
    final count = entries.length;
    onClear();
    showSiqueSnackBar(
      context,
      'Moved $count ${count == 1 ? 'item' : 'items'} to ${DateFormat('MMM d').format(picked)}',
      aboveDock: true,
    );
  }

  Future<void> _batchDelete(BuildContext context, WidgetRef ref) async {
    final selected = _selectedEntries;
    final count = selected.length;
    if (count == 0) return;
    final confirmed = await showSiqueDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.sc.cardSurface,
        title: Text('Delete $count selected item${count == 1 ? '' : 's'}?'),
        content: const Text(
          'This removes the selected food log entries from this day.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: context.sc.errorText),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final notifier = ref.read(dailyFoodLogsProvider.notifier);
    notifier.removeEntries(selected.map((e) => e.id).whereType<int>().toList());
    onClear();
    AppFeedback.playPair(
      haptic: SiqueHaptic.warning,
      sound: SiqueSound.deleteUndo,
    );
    showSiqueSnackBar(
      context,
      'Deleted $count ${count == 1 ? 'item' : 'items'}',
      aboveDock: true,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.sc.cardElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.sc.activeBlue.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Flexible(
            child: Text(
              '${selectedIds.length} selected',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: context.sc.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Copy to date',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(
              Icons.copy_rounded,
              size: 18,
              color: selectedIds.isEmpty
                  ? context.sc.textMuted
                  : context.sc.activeBlueText,
            ),
            onPressed: selectedIds.isEmpty
                ? null
                : () => _batchCopyToDate(context, ref),
          ),
          IconButton(
            tooltip: 'Move to date',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(
              Icons.drive_file_move_outline,
              size: 18,
              color: selectedIds.isEmpty
                  ? context.sc.textMuted
                  : context.sc.activeBlueText,
            ),
            onPressed: selectedIds.isEmpty
                ? null
                : () => _batchMoveToDate(context, ref),
          ),
          IconButton(
            tooltip: 'Delete selected',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: selectedIds.isEmpty
                  ? context.sc.textMuted
                  : context.sc.errorText,
            ),
            onPressed: selectedIds.isEmpty
                ? null
                : () => _batchDelete(context, ref),
          ),
          IconButton(
            tooltip: 'Clear selection',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: context.sc.textSecondary,
            ),
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}
