import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../data/services/home_widget_sync_service.dart';
import '../../domain/models/food_models.dart';
import '../../domain/models/oil_modifier_display.dart';
import '../../domain/models/user_profile.dart';
import '../providers/app_providers.dart';
import '../providers/ui_query_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/date_carousel_ribbon.dart';
import '../widgets/food/barcode_scanner_sheet.dart';
import '../widgets/food/batch_diary_toolbar.dart';
import '../widgets/food/day_note_banner.dart';
import '../widgets/food/quick_add_macros_sheet.dart';
import '../widgets/nutrition_summary_banner.dart';
import '../widgets/persistent_search_bar.dart';
import '../widgets/timeline_hour_slot.dart';
import 'food_search_screen.dart';
import 'plate_serving_sheet.dart';

/// Authentic Sique Food Log Screen (v5+ Experience).
/// Houses the Date Carousel, Nutrition Summary, and Hourly Timeline.
class FoodLogScreen extends ConsumerStatefulWidget {
  const FoodLogScreen({super.key});

  @override
  ConsumerState<FoodLogScreen> createState() => _FoodLogScreenState();
}

class _FoodLogScreenState extends ConsumerState<FoodLogScreen> {
  late bool _isCollapsed;
  bool _isMultiSelect = false;
  final Set<int> _selectedIds = <int>{};

  @override
  void initState() {
    super.initState();
    final autoExpand =
        ref.read(databaseProvider).getSetting('auto_expand_meals', 'true') ==
            'true';
    _isCollapsed = !autoExpand;
  }

  /// Tracks whether we have already fired the celebratory haptic this session
  /// for calories and protein independently to avoid repeat firing.
  bool _calHapticFired = false;
  bool _proteinHapticFired = false;
  Timer? _calHapticTimer;
  Timer? _proteinHapticTimer;

  @override
  void dispose() {
    _calHapticTimer?.cancel();
    _proteinHapticTimer?.cancel();
    super.dispose();
  }

  DateTime get _selectedDate {
    final str = ref.read(selectedDateProvider);
    return DateTime.tryParse(str) ?? ref.read(clockProvider)();
  }

  DateTime get _selectedDateWithCurrentTime {
    final current = _selectedDate;
    final now = ref.read(clockProvider)();
    return DateTime(
      current.year,
      current.month,
      current.day,
      now.hour,
      now.minute,
      now.second,
    );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  void _onAddForHour(int hour) {
    final current = _selectedDate;
    final entryTime = DateTime(
      current.year,
      current.month,
      current.day,
      hour,
      0,
    );
    Navigator.push(
      context,
      FoodSearchScreen.route(
        mealType: MealType.forHour(hour),
        initialLoggedAt: entryTime,
      ),
    );
  }

  void _onEntryTap(DailyFoodLogEntry entry) {
    if (_isMultiSelect) {
      final eid = entry.id;
      if (eid != null) {
        setState(() {
          if (!_selectedIds.remove(eid)) {
            _selectedIds.add(eid);
          }
        });
      }
      return;
    }
    final db = ref.read(databaseProvider);
    final profile = ref.read(userProfileProvider);
    final rawFood = entry.foodId > 0 ? db.getFoodById(entry.foodId) : null;
    final sheetFood = rawFood ?? entry.food;
    final portionUnits =
        rawFood != null ? db.getPortionUnits(rawFood.id) : [entry.portionUnit];
    final macroTargets = ref.read(macroTargetProvider);
    final currentDayLogs = ref.read(dailyFoodLogsProvider);
    final consumedToday =
        currentDayLogs.fold<double>(0.0, (s, e) => s + e.effectiveCalories);

    PlateServingSheet.show(
      context: context,
      food: sheetFood,
      portionUnits: portionUnits,
      macroTargets: macroTargets,
      initialLoggedAt: entry.loggedAt,
      initialMealType: entry.mealType,
      initialQuantity: entry.quantity,
      initialUnit: entry.portionUnit,
      initialOilModifier: entry.oilModifier,
      defaultPortionPreference:
          db.getSetting('default_portion_unit', 'Grams (g)'),
      isVegan: OilModifierDisplay.isVegan(profile.dietType),
      remainingCaloriesToday:
          macroTargets.targetCalories - consumedToday + entry.effectiveCalories,
      onDetailedConfirm: ({
        required FoodItem food,
        required PortionUnit unit,
        required double quantity,
        required OilModifier oilModifier,
        required MealType mealType,
        required DateTime loggedAt,
      }) {
        if (entry.id != null) {
          ref.read(dailyFoodLogsProvider.notifier).updateEntry(
                id: entry.id!,
                food: food,
                portionUnit: unit,
                quantity: quantity,
                mealType: mealType,
                oilModifier: oilModifier,
                loggedAt: loggedAt,
              );
        } else {
          ref.read(dailyFoodLogsProvider.notifier).addEntry(
                food: food,
                portionUnit: unit,
                quantity: quantity,
                mealType: mealType,
                oilModifier: oilModifier,
                loggedAt: loggedAt,
              );
        }
      },
      onLogConfirmed: ({
        required PortionUnit unit,
        required double quantity,
        required OilModifier oilModifier,
        required DateTime loggedAt,
      }) {},
    );
  }

  /// Fires celebratory haptic when daily calories or protein first reach their target.
  void _checkAndFireCelebratoryHaptic({
    required double totalCalories,
    required double totalProtein,
    required double targetCalories,
    required double targetProteinGrams,
  }) {
    final calReached = targetCalories > 0 && totalCalories >= targetCalories;
    final proteinReached =
        targetProteinGrams > 0 && totalProtein >= targetProteinGrams;

    if (calReached && !_calHapticFired) {
      _calHapticFired = true;
      AppHaptics.mediumImpact();
      _calHapticTimer?.cancel();
      _calHapticTimer = Timer(const Duration(milliseconds: 120), () {
        if (mounted) AppHaptics.lightImpact();
      });
    }
    if (proteinReached && !_proteinHapticFired) {
      _proteinHapticFired = true;
      AppHaptics.mediumImpact();
      _proteinHapticTimer?.cancel();
      _proteinHapticTimer = Timer(const Duration(milliseconds: 120), () {
        if (mounted) AppHaptics.lightImpact();
      });
    }
  }

  /// Copies entries from yesterday's same hour slot to the current selected date.
  void _copyYesterdayEntries(
    List<DailyFoodLogEntry> yesterdayEntries,
    DateTime selectedDate,
    int hour,
  ) {
    for (final entry in yesterdayEntries) {
      final newLoggedAt = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        hour,
        entry.loggedAt.minute,
      );
      ref.read(dailyFoodLogsProvider.notifier).addEntry(
            food: entry.food,
            portionUnit: PortionUnit(
              id: 0,
              foodId: entry.food.id,
              unitName: entry.unitName,
              gramsPerUnit: entry.gramWeight /
                  (entry.servingQuantity > 0 ? entry.servingQuantity : 1.0),
            ),
            quantity: entry.servingQuantity,
            mealType: MealType.forHour(hour),
            oilModifier: entry.oilModifier,
            loggedAt: newLoggedAt,
          );
    }

    final count = yesterdayEntries.length;
    // Show floating SnackBar with Undo support
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Copied $count ${count == 1 ? 'item' : 'items'} from yesterday',
        ),
        action: SnackBarAction(
          label: 'Undo',
          textColor: context.sc.activeBlue,
          onPressed: () {
            // Remove the just-added entries (last `count` entries of this hour)
            final current = ref.read(dailyFoodLogsProvider);
            final todayStr = DateFormat('yyyy-MM-dd').format(selectedDate);
            final toRemove = current
                .where(
                  (e) => e.date == todayStr && e.loggedAt.hour == hour,
                )
                .toList()
                .reversed
                .take(count)
                .toList();
            for (final e in toRemove) {
              ref.read(dailyFoodLogsProvider.notifier).removeEntry(e.id);
            }
          },
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  void _syncHomeWidgetIfToday(
    NutritionalValues summary,
    MacroTargets targets,
  ) {
    final now = ref.read(clockProvider)();
    final selectedDateStr = ref.read(selectedDateProvider);
    final selectedDate = DateTime.tryParse(selectedDateStr) ?? now;
    if (!_isSameDay(selectedDate, now)) return;
    unawaited(
      HomeWidgetSyncService.updateRemainingMacros(
        caloriesRemaining: targets.targetCalories - summary.calories,
        proteinRemaining: targets.targetProteinGrams - summary.protein,
        carbsRemaining: targets.targetCarbsGrams - summary.carbs,
        fatRemaining: targets.targetFatGrams - summary.fat,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(selectedDateProvider, (prev, next) {
      if (prev != next) {
        // Reset celebratory haptic flags when date changes
        _calHapticFired = false;
        _proteinHapticFired = false;
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
    });
    ref.listen<NutritionalValues>(dailyNutritionSummaryProvider, (_, next) {
      _syncHomeWidgetIfToday(next, ref.read(macroTargetProvider));
    });
    ref.listen<MacroTargets>(macroTargetProvider, (_, next) {
      _syncHomeWidgetIfToday(ref.read(dailyNutritionSummaryProvider), next);
    });

    final clock = ref.watch(clockProvider);
    final now = clock();
    final selectedDateStr = ref.watch(selectedDateProvider);
    final selectedDate = DateTime.tryParse(selectedDateStr) ?? now;
    final allLogs = ref.watch(dailyFoodLogsProvider);
    final macroTargets = ref.watch(macroTargetProvider);

    // Filter logs for selected date
    final dayLogs =
        allLogs.where((log) => _isSameDay(log.loggedAt, selectedDate)).toList();

    // Compute daily nutrition aggregate for selected date
    final dailyAggregate = dayLogs.fold<DailyNutritionAggregate>(
      const DailyNutritionAggregate(
        totalCalories: 0,
        totalProtein: 0,
        totalFat: 0,
        totalCarbs: 0,
      ),
      (acc, entry) => DailyNutritionAggregate(
        totalCalories: acc.totalCalories + entry.effectiveCalories,
        totalProtein: acc.totalProtein + entry.effectiveProtein,
        totalFat: acc.totalFat + entry.effectiveFat,
        totalCarbs: acc.totalCarbs + entry.effectiveCarbs,
      ),
    );

    // Check for celebratory haptic after build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndFireCelebratoryHaptic(
        totalCalories: dailyAggregate.totalCalories,
        totalProtein: dailyAggregate.totalProtein,
        targetCalories: macroTargets.targetCalories,
        targetProteinGrams: macroTargets.targetProteinGrams,
      );
    });

    // Fetch yesterday's logs for Copy Yesterday feature (calendar math is DST-safe)
    final yesterday = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day - 1,
    );
    final yesterdayStr = DateFormat('yyyy-MM-dd').format(yesterday);
    final yesterdayLogs = ref.watch(foodLogsForDateProvider(yesterdayStr));

    // Continuous 24-hour timeline slots (12 AM to 11 PM) when enabled;
    // otherwise only show hours with logged meals for a clean diary view.
    final showEmptyHours = ref.watch(showEmptyHoursSettingProvider);
    final visibleHours = showEmptyHours
        ? List<int>.generate(24, (i) => i)
        : (dayLogs.map((e) => e.loggedAt.hour).toSet().toList()..sort());
    final loggedDateSet = ref.watch(dailyCalorieTotalsProvider).keys.toSet();

    return Scaffold(
      backgroundColor: context.sc.background,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                if (_isMultiSelect)
                  BatchDiaryToolbar(
                    selectedIds: _selectedIds,
                    dayLogs: dayLogs,
                    onClear: () => setState(() {
                      _isMultiSelect = false;
                      _selectedIds.clear();
                    }),
                  ),
                Expanded(
                  child: CustomScrollView(
                    key: const PageStorageKey('timeline_scroll_view'),
                    slivers: [
                      // 1. Signature Date Carousel Ribbon with Authentic Header:
                      // [ ≡ ]           < Today ▾ >           [ ☰ ]
                      // and 7-day circular ribbon (M 12, T 13, W 14...)
                      SliverToBoxAdapter(
                        child: DateCarouselRibbon(
                          selectedDate: selectedDate,
                          now: now,
                          loggedDates: loggedDateSet,
                          onDateSelected: (date) {
                            ScaffoldMessenger.of(context).hideCurrentSnackBar();
                            ref.read(selectedDateProvider.notifier).state =
                                DateFormat('yyyy-MM-dd').format(date);
                          },
                          leading: IconButton(
                            icon: const Icon(Icons.bolt_rounded, size: 22),
                            color: context.sc.calories,
                            tooltip: 'Quick Add Macros',
                            onPressed: () => QuickAddMacrosSheet.show(
                              context,
                              date: selectedDate,
                              mealType: MealType.forHour(now.hour),
                              loggedAt: _selectedDateWithCurrentTime,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: Icon(
                                  _isMultiSelect
                                      ? Icons.checklist_rtl_rounded
                                      : Icons.checklist_rounded,
                                  size: 21,
                                ),
                                color: _isMultiSelect
                                    ? context.sc.activeBlue
                                    : context.sc.textSecondary,
                                tooltip: 'Batch Select',
                                onPressed: () {
                                  setState(() {
                                    _isMultiSelect = !_isMultiSelect;
                                    _selectedIds.clear();
                                  });
                                },
                              ),
                              IconButton(
                                icon: Icon(
                                  _isCollapsed
                                      ? Icons.view_agenda_outlined
                                      : Icons.format_list_bulleted_rounded,
                                  size: 21,
                                ),
                                color: context.sc.textSecondary,
                                tooltip: _isCollapsed
                                    ? 'Expand Timeline'
                                    : 'Collapse Timeline',
                                onPressed: () {
                                  setState(() => _isCollapsed = !_isCollapsed);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SliverToBoxAdapter(child: SizedBox(height: 8)),

                      // 2. Nutrition Summary Progress Banner
                      SliverToBoxAdapter(
                        child: NutritionSummaryBanner(
                          consumed: dailyAggregate,
                          targets: macroTargets,
                        ),
                      ),

                      const SliverToBoxAdapter(child: SizedBox(height: 8)),

                      SliverToBoxAdapter(
                        child: DayNoteAndRepeatsBanner(date: selectedDate),
                      ),

                      // 4. Hourly Timeline Slots (or clean empty state when empty slots are hidden)
                      if (visibleHours.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                            child: Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: context.sc.cardSurface,
                                borderRadius: BorderRadius.circular(18),
                                border:
                                    Border.all(color: context.sc.cardBorder),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.restaurant_menu_rounded,
                                    size: 36,
                                    color: context.sc.textMuted,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No meals logged yet',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: context.sc.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Search or scan a food below to start your day.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: context.sc.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            FoodSearchScreen.route(
                                              mealType:
                                                  MealType.forHour(now.hour),
                                              initialLoggedAt:
                                                  _selectedDateWithCurrentTime,
                                            ),
                                          );
                                        },
                                        icon: const Icon(Icons.add_rounded,
                                            size: 18),
                                        label: const Text('Log Food'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              context.sc.buttonBackground,
                                          foregroundColor:
                                              context.sc.buttonText,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                      ),
                                      if (yesterdayLogs.isNotEmpty)
                                        OutlinedButton.icon(
                                          onPressed: () {
                                            final notifier = ref.read(
                                              dailyFoodLogsProvider.notifier,
                                            );
                                            final insertedIds = notifier
                                                .copyFromDateReturningIds(
                                              yesterdayStr,
                                            );
                                            if (insertedIds.isNotEmpty) {
                                              final count = insertedIds.length;
                                              final messenger =
                                                  ScaffoldMessenger.of(context);
                                              messenger.hideCurrentSnackBar();
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Copied $count ${count == 1 ? 'item' : 'items'} from yesterday',
                                                  ),
                                                  action: SnackBarAction(
                                                    label: 'Undo',
                                                    textColor:
                                                        context.sc.activeBlue,
                                                    onPressed: () {
                                                      notifier.removeEntries(
                                                        insertedIds,
                                                      );
                                                    },
                                                  ),
                                                  behavior:
                                                      SnackBarBehavior.floating,
                                                  duration: const Duration(
                                                    seconds: 5,
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                          icon: const Icon(
                                              Icons.content_copy_rounded,
                                              size: 16),
                                          label: const Text('Copy Yesterday'),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                context.sc.textPrimary,
                                            side: BorderSide(
                                                color: context.sc.cardBorder),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final hour = visibleHours[index];
                              final hourEntries = dayLogs
                                  .where((e) => e.loggedAt.hour == hour)
                                  .toList();
                              final hourYesterday = yesterdayLogs
                                  .where((e) => e.loggedAt.hour == hour)
                                  .toList();
                              final activeFast =
                                  ref.watch(fastingSessionProvider);
                              final slotDt = DateTime(selectedDate.year,
                                  selectedDate.month, selectedDate.day, hour);
                              final isFastingHour = activeFast != null &&
                                  !slotDt.isBefore(activeFast.startTime) &&
                                  slotDt.isBefore(activeFast.targetEndTime);

                              return TimelineHourSlot(
                                key: ValueKey(hour),
                                hour: hour,
                                entries: hourEntries,
                                isCollapsed: _isCollapsed,
                                isFastingWindow: isFastingHour,
                                onAddTap: () => _onAddForHour(hour),
                                onEntryTap: _onEntryTap,
                                yesterdayEntries: hourYesterday,
                                onCopyYesterday: (entriesToCopy) =>
                                    _copyYesterdayEntries(
                                  entriesToCopy,
                                  selectedDate,
                                  hour,
                                ),
                                onEntryDuplicate: (entry) {
                                  HapticFeedback.lightImpact();
                                  final newLoggedAt =
                                      _isSameDay(selectedDate, now)
                                          ? _selectedDateWithCurrentTime
                                          : DateTime(
                                              selectedDate.year,
                                              selectedDate.month,
                                              selectedDate.day,
                                              entry.loggedAt.hour,
                                              entry.loggedAt.minute,
                                            );
                                  final insertedId = ref
                                      .read(dailyFoodLogsProvider.notifier)
                                      .addEntry(
                                        food: entry.food,
                                        portionUnit: entry.portionUnit,
                                        quantity: entry.quantity,
                                        mealType: entry.mealType,
                                        oilModifier: entry.oilModifier,
                                        loggedAt: newLoggedAt,
                                      );
                                  ScaffoldMessenger.of(context)
                                      .hideCurrentSnackBar();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Duplicated ${entry.foodName}'),
                                      action: SnackBarAction(
                                        label: 'Undo',
                                        textColor: context.sc.activeBlue,
                                        onPressed: () {
                                          ref
                                              .read(dailyFoodLogsProvider
                                                  .notifier)
                                              .removeEntry(insertedId);
                                        },
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 5),
                                    ),
                                  );
                                },
                                onEntryDelete: (entry) {
                                  HapticFeedback.heavyImpact();
                                  ref
                                      .read(dailyFoodLogsProvider.notifier)
                                      .removeEntry(entry.id);
                                  ScaffoldMessenger.of(context)
                                      .hideCurrentSnackBar();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Removed ${entry.foodName}'),
                                      action: SnackBarAction(
                                        label: 'Undo',
                                        textColor: context.sc.activeBlue,
                                        onPressed: () {
                                          ref
                                              .read(dailyFoodLogsProvider
                                                  .notifier)
                                              .restoreEntry(entry);
                                        },
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 5),
                                    ),
                                  );
                                },
                              );
                            },
                            childCount: visibleHours.length,
                          ),
                        ),

                      // Bottom padding to avoid persistent search bar and navigation dock overlap (ISS-7-01)
                      const SliverToBoxAdapter(child: SizedBox(height: 110)),
                    ],
                  ),
                ),
              ],
            ),

            // 5. Docked Persistent Quick Search Bar (above Bottom Nav)
            Positioned(
              left: 0,
              right: 0,
              bottom: 4,
              child: PersistentSearchBar(
                onSearchTap: () {
                  final nowHour = ref.read(clockProvider)().hour;
                  Navigator.push(
                    context,
                    FoodSearchScreen.route(
                      mealType: MealType.forHour(nowHour),
                      initialLoggedAt: _selectedDateWithCurrentTime,
                    ),
                  );
                },
                onCustomFoodTap: () {
                  final nowHour = ref.read(clockProvider)().hour;
                  QuickAddMacrosSheet.show(
                    context,
                    date: selectedDate,
                    mealType: MealType.forHour(nowHour),
                    loggedAt: _selectedDateWithCurrentTime,
                  );
                },
                onBarcodeTap: () {
                  final nowHour = ref.read(clockProvider)().hour;
                  BarcodeScannerSheet.show(
                    context,
                    mealType: MealType.forHour(nowHour),
                    loggedAt: _selectedDateWithCurrentTime,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
