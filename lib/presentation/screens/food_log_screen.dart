import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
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
import '../widgets/food/batch_diary_toolbar.dart';
import '../widgets/food/day_note_banner.dart';
import '../widgets/food/quick_add_macros_sheet.dart';
import '../widgets/nutrition_summary_banner.dart';
import '../widgets/sique_container_route.dart';
import '../widgets/sique_illustrations.dart';
import '../widgets/sique_lottie.dart';
import '../widgets/sique_origin_menu.dart';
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
    final initialSummary = ref.read(dailyNutritionSummaryProvider);
    final initialLogs = ref.read(dailyFoodLogsProvider);
    _hapticDateKey = ref.read(selectedDateProvider);
    _hapticEpoch = ref.read(userDataEpochProvider);
    _firstMealDateKey = _hapticDateKey;
    _firstMealEpoch = _hapticEpoch;
    _prevDayLogCount = initialLogs.length;
    _lastCalories = initialSummary.calories;
    _lastProtein = initialSummary.protein;
  }

  /// Tracks whether we have already fired the celebratory haptic this session
  /// for calories and protein independently to avoid repeat firing.
  bool _calHapticFired = false;
  bool _proteinHapticFired = false;
  late String _hapticDateKey;
  late int _hapticEpoch;
  late String _firstMealDateKey;
  late int _firstMealEpoch;
  int? _prevDayLogCount;
  final Set<String> _celebratedFirstMealDates = <String>{};
  late double _lastCalories;
  late double _lastProtein;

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
        AppHaptics.selectionClick();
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
    final rawFood = entry.foodId != 0 ? db.getFoodById(entry.foodId) : null;
    final sheetFood = rawFood ?? entry.food;
    final portionUnits = rawFood != null
        ? db.getPortionUnits(rawFood.id)
        : [entry.portionUnit];
    final macroTargets = ref.read(macroTargetProvider);
    final currentDayLogs = ref.read(dailyFoodLogsProvider);
    final consumedToday = currentDayLogs.fold<double>(
      0.0,
      (s, e) => s + e.effectiveCalories,
    );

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
      defaultPortionPreference: db.getSetting(
        'default_portion_unit',
        'Smart (Food Default)',
      ),
      isVegan: OilModifierDisplay.isVegan(profile.dietType),
      remainingCaloriesToday:
          macroTargets.targetCalories - consumedToday + entry.effectiveCalories,
      onDetailedConfirm:
          ({
            required FoodItem food,
            required PortionUnit unit,
            required double quantity,
            required OilModifier oilModifier,
            required MealType mealType,
            required DateTime loggedAt,
          }) {
            if (entry.id != null) {
              ref
                  .read(dailyFoodLogsProvider.notifier)
                  .updateEntry(
                    id: entry.id!,
                    food: food,
                    portionUnit: unit,
                    quantity: quantity,
                    mealType: mealType,
                    oilModifier: oilModifier,
                    loggedAt: loggedAt,
                  );
            } else {
              ref
                  .read(dailyFoodLogsProvider.notifier)
                  .addEntry(
                    food: food,
                    portionUnit: unit,
                    quantity: quantity,
                    mealType: mealType,
                    oilModifier: oilModifier,
                    loggedAt: loggedAt,
                  );
            }
          },
      onLogConfirmed:
          ({
            required PortionUnit unit,
            required double quantity,
            required OilModifier oilModifier,
            required DateTime loggedAt,
          }) {},
    );
  }

  /// Fires celebratory haptic when daily calories or protein first cross their
  /// target from a hydrated baseline on the same date and user epoch.
  void _checkAndFireCelebratoryHaptic({
    required NutritionalValues next,
    required MacroTargets targets,
    required String dateKey,
    required int epoch,
  }) {
    if (_hapticDateKey != dateKey || _hapticEpoch != epoch) {
      _hapticDateKey = dateKey;
      _hapticEpoch = epoch;
      _lastCalories = next.calories;
      _lastProtein = next.protein;
      _calHapticFired = false;
      _proteinHapticFired = false;
      return;
    }

    final prevCal = _lastCalories;
    final prevProt = _lastProtein;
    _lastCalories = next.calories;
    _lastProtein = next.protein;

    final calCrossed =
        targets.targetCalories > 0 &&
        prevCal < targets.targetCalories &&
        next.calories >= targets.targetCalories &&
        next.calories <= targets.targetCalories * 1.15 &&
        !_calHapticFired;
    final proteinCrossed =
        targets.targetProteinGrams > 0 &&
        prevProt < targets.targetProteinGrams &&
        next.protein >= targets.targetProteinGrams &&
        next.protein <= targets.targetProteinGrams * 1.15 &&
        !_proteinHapticFired;

    if (!calCrossed && !proteinCrossed) return;
    if (calCrossed) _calHapticFired = true;
    if (proteinCrossed) _proteinHapticFired = true;

    unawaited(
      AppFeedback.playPair(
        haptic: SiqueHaptic.success,
        sound: SiqueSound.weightSettle,
      ),
    );
  }

  /// Copies entries from yesterday's same hour slot to the current selected date.
  void _copyYesterdayEntries(
    List<DailyFoodLogEntry> yesterdayEntries,
    DateTime selectedDate,
    int hour,
  ) {
    final targetDateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
    final entriesToCopy = <FoodLogEntry>[
      for (final entry in yesterdayEntries)
        FoodLogEntry(
          id: 0,
          date: targetDateStr,
          mealType: MealType.forHour(hour),
          foodId: entry.foodId,
          foodName: entry.foodName,
          servingQuantity: entry.servingQuantity,
          unitName: entry.unitName,
          gramWeight: entry.gramWeight,
          calories: entry.calories,
          protein: entry.protein,
          carbs: entry.carbs,
          fat: entry.fat,
          fiber: entry.fiber,
          oilModifier: entry.oilModifier,
          loggedAt: DateTime(
            selectedDate.year,
            selectedDate.month,
            selectedDate.day,
            hour,
            entry.loggedAt.minute,
          ),
          iconSvg: entry.iconSvg,
        ),
    ];
    final insertedIds = ref
        .read(dailyFoodLogsProvider.notifier)
        .addEntriesBatch(entriesToCopy);
    if (insertedIds.isNotEmpty) {
      unawaited(AppSounds.logFood());
    }

    final count = insertedIds.length;
    showSiqueSnackBar(
      context,
      'Copied $count ${count == 1 ? 'item' : 'items'} from yesterday',
      aboveDock: true,
      duration: const Duration(seconds: 5),
      action: SnackBarAction(
        label: 'Undo',
        textColor: context.sc.activeBlueText,
        onPressed: () {
          ref.read(dailyFoodLogsProvider.notifier).removeEntries(insertedIds);
        },
      ),
    );
  }

  void _syncHomeWidgetIfToday(NutritionalValues summary, MacroTargets targets) {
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
    ref.listen<int>(foodLogSettingsRevisionProvider, (_, __) {
      final autoExpand =
          ref.read(databaseProvider).getSetting('auto_expand_meals', 'true') ==
          'true';
      if (_isCollapsed != !autoExpand) {
        setState(() => _isCollapsed = !autoExpand);
      }
    });
    ref.listen<String>(selectedDateProvider, (prev, next) {
      if (prev != next) {
        dismissSiqueSnackBars();
      }
    });
    ref.listen<List<FoodLogEntry>>(dailyFoodLogsProvider, (prev, next) {
      final dateKey = ref.read(selectedDateProvider);
      final epoch = ref.read(userDataEpochProvider);
      if (_firstMealEpoch != epoch) {
        _celebratedFirstMealDates.clear();
      }
      if (_firstMealDateKey != dateKey || _firstMealEpoch != epoch) {
        _firstMealDateKey = dateKey;
        _firstMealEpoch = epoch;
        _prevDayLogCount = next.length;
        return;
      }
      final prevCount = _prevDayLogCount;
      _prevDayLogCount = next.length;
      if (prevCount == 0 &&
          next.isNotEmpty &&
          !_celebratedFirstMealDates.contains(dateKey)) {
        final freshLoggedIds = ref.read(lastLoggedEntryIdsProvider);
        final hasFreshLoggedEntry = next.any(
          (entry) => freshLoggedIds.containsKey(entry.id),
        );
        if (!hasFreshLoggedEntry) return;

        _celebratedFirstMealDates.add(dateKey);
        final now = ref.read(clockProvider)();
        final selectedDate = DateTime.tryParse(dateKey) ?? now;
        final message = _isSameDay(selectedDate, now)
            ? 'First meal logged today'
            : 'First meal logged';
        final sc = context.sc;
        unawaited(
          AppFeedback.playPair(
            haptic: SiqueHaptic.success,
            sound: SiqueSound.weightSettle,
          ),
        );
        showSiqueSnackBar(
          context,
          message,
          aboveDock: true,
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SiqueLottie(
                assetPath: SiqueLottie.firstMealSpark,
                size: 32,
                fallback: Icon(
                  Icons.auto_awesome_rounded,
                  color: sc.accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(child: Text(message)),
            ],
          ),
        );
      }
    });
    ref.listen<NutritionalValues>(dailyNutritionSummaryProvider, (_, next) {
      final targets = ref.read(macroTargetProvider);
      final dateKey = ref.read(selectedDateProvider);
      final epoch = ref.read(userDataEpochProvider);
      _syncHomeWidgetIfToday(next, targets);
      _checkAndFireCelebratoryHaptic(
        next: next,
        targets: targets,
        dateKey: dateKey,
        epoch: epoch,
      );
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
    final activeFastSession = ref.watch(fastingSessionProvider);
    final freshLoggedMap = ref.watch(lastLoggedEntryIdsProvider);
    final freshEntryIds = <int>{
      for (final e in freshLoggedMap.entries)
        if (now.difference(e.value) <= kFreshLogArrivalWindow) e.key,
    };

    // Filter logs for selected date
    final dayLogs = allLogs
        .where((log) => _isSameDay(log.loggedAt, selectedDate))
        .toList();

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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Stack(
              children: [
                Column(
                  children: [
                    AnimatedSize(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : AppMotion.inlineSize,
                      curve: AppMotion.stitchEaseOut,
                      child: _isMultiSelect
                          ? BatchDiaryToolbar(
                              selectedIds: _selectedIds,
                              dayLogs: dayLogs,
                              onClear: () => setState(() {
                                _isMultiSelect = false;
                                _selectedIds.clear();
                              }),
                            )
                          : const SizedBox.shrink(),
                    ),
                    Expanded(
                      child: CustomScrollView(
                        key: const PageStorageKey('timeline_scroll_view'),
                        slivers: [
                          // 1. Signature Date Carousel Ribbon with Authentic Header:
                          // [ ≡ ]           < Today ▾ >           [ ☰ ]
                          // and 7-day circular ribbon (M 12, T 13, W 14...)
                          SliverToBoxAdapter(
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onHorizontalDragEnd: (details) {
                                final vx = details.primaryVelocity ?? 0;
                                if (vx.abs() < 320) return;
                                final maxFuture = DateTime(
                                  now.year,
                                  now.month,
                                  now.day + 7,
                                );
                                final deltaDays = vx < 0 ? 1 : -1;
                                final nextDate = DateTime(
                                  selectedDate.year,
                                  selectedDate.month,
                                  selectedDate.day + deltaDays,
                                );
                                if (nextDate.isAfter(maxFuture)) return;
                                AppHaptics.detent();
                                dismissSiqueSnackBars();
                                ref
                                    .read(selectedDateProvider.notifier)
                                    .set(
                                      DateFormat('yyyy-MM-dd').format(nextDate),
                                    );
                              },
                              child: DateCarouselRibbon(
                                selectedDate: selectedDate,
                                now: now,
                                loggedDates: loggedDateSet,
                                onDateSelected: (date) {
                                  dismissSiqueSnackBars();
                                  ref
                                      .read(selectedDateProvider.notifier)
                                      .set(
                                        DateFormat('yyyy-MM-dd').format(date),
                                      );
                                },
                                trailing: SiqueOriginMenuButton<String>(
                                  icon: Icon(
                                    Icons.more_horiz_rounded,
                                    size: 22,
                                    color: _isMultiSelect
                                        ? context.sc.accent
                                        : context.sc.textSecondary,
                                  ),
                                  tooltip: 'Food Log Actions',
                                  onSelected: (value) {
                                    if (value == 'quick_add') {
                                      QuickAddMacrosSheet.show(
                                        context,
                                        date: selectedDate,
                                        mealType: MealType.forHour(now.hour),
                                        loggedAt: _selectedDateWithCurrentTime,
                                      );
                                    } else if (value == 'batch_select') {
                                      setState(() {
                                        _isMultiSelect = !_isMultiSelect;
                                        _selectedIds.clear();
                                      });
                                    } else if (value == 'toggle_collapse') {
                                      setState(
                                        () => _isCollapsed = !_isCollapsed,
                                      );
                                    }
                                  },
                                  items: [
                                    SiqueOriginMenuItem<String>(
                                      value: 'quick_add',
                                      label: 'Quick Add Macros',
                                      icon: Icons.bolt_rounded,
                                      iconColor: context.sc.calories,
                                    ),
                                    SiqueOriginMenuItem<String>(
                                      value: 'batch_select',
                                      label: _isMultiSelect
                                          ? 'Exit Batch Select'
                                          : 'Batch Select',
                                      icon: _isMultiSelect
                                          ? Icons.checklist_rtl_rounded
                                          : Icons.checklist_rounded,
                                      iconColor: _isMultiSelect
                                          ? context.sc.accent
                                          : context.sc.textSecondary,
                                    ),
                                    SiqueOriginMenuItem<String>(
                                      value: 'toggle_collapse',
                                      label: _isCollapsed
                                          ? 'Expand Timeline'
                                          : 'Collapse Timeline',
                                      icon: _isCollapsed
                                          ? Icons.view_agenda_outlined
                                          : Icons.format_list_bulleted_rounded,
                                      iconColor: context.sc.textSecondary,
                                    ),
                                  ],
                                ),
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
                                padding: const EdgeInsets.fromLTRB(
                                  24,
                                  48,
                                  24,
                                  48,
                                ),
                                child: Column(
                                  children: [
                                    const SiqueLottie(
                                      assetPath: SiqueLottie.emptyPlatePulse,
                                      size: 72,
                                      repeat: true,
                                      maxRepeats: 2,
                                      fallback: SiquePlateIllustration(
                                        size: 72,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'No meals logged yet',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.2,
                                        color: context.sc.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    Builder(
                                      builder: (btnCtx) => ElevatedButton.icon(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            FoodSearchScreen.route(
                                              mealType: MealType.forHour(
                                                now.hour,
                                              ),
                                              initialLoggedAt:
                                                  _selectedDateWithCurrentTime,
                                              sourceRect:
                                                  SiqueContainerRoute.rectOf(
                                                    btnCtx,
                                                  ),
                                              sourceBorderRadius:
                                                  BorderRadius.circular(
                                                    AppRadii.pill,
                                                  ),
                                              sourceColor:
                                                  context.sc.buttonBackground,
                                            ),
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.add_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Log Food'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              context.sc.buttonBackground,
                                          foregroundColor:
                                              context.sc.buttonText,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 22,
                                            vertical: 12,
                                          ),
                                          shape: const StadiumBorder(),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      alignment: WrapAlignment.center,
                                      spacing: 12,
                                      runSpacing: 8,
                                      children: [
                                        if (yesterdayLogs.isNotEmpty)
                                          TextButton.icon(
                                            onPressed: () =>
                                                _copyYesterdayEntries(
                                                  yesterdayLogs,
                                                  selectedDate,
                                                  now.hour,
                                                ),
                                            icon: const Icon(
                                              Icons.content_copy_rounded,
                                              size: 16,
                                            ),
                                            label: const Text('Copy yesterday'),
                                            style: TextButton.styleFrom(
                                              foregroundColor:
                                                  context.sc.textSecondary,
                                            ),
                                          ),
                                        TextButton.icon(
                                          onPressed: () =>
                                              QuickAddMacrosSheet.show(
                                                context,
                                                date: selectedDate,
                                                mealType: MealType.forHour(
                                                  now.hour,
                                                ),
                                                loggedAt:
                                                    _selectedDateWithCurrentTime,
                                              ),
                                          icon: const Icon(
                                            Icons.bolt_rounded,
                                            size: 16,
                                          ),
                                          label: const Text('Quick add'),
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                context.sc.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            SliverList(
                              delegate: SliverChildBuilderDelegate((
                                context,
                                index,
                              ) {
                                final hour = visibleHours[index];
                                final hourEntries = dayLogs
                                    .where((e) => e.loggedAt.hour == hour)
                                    .toList();
                                final hourYesterday = yesterdayLogs
                                    .where((e) => e.loggedAt.hour == hour)
                                    .toList();
                                final activeFast = activeFastSession;
                                final slotDt = DateTime(
                                  selectedDate.year,
                                  selectedDate.month,
                                  selectedDate.day,
                                  hour,
                                );
                                final isFastingHour =
                                    activeFast != null &&
                                    !slotDt.isBefore(activeFast.startTime) &&
                                    slotDt.isBefore(activeFast.targetEndTime);

                                return TimelineHourSlot(
                                  key: ValueKey(hour),
                                  hour: hour,
                                  entries: hourEntries,
                                  isCollapsed: _isCollapsed,
                                  isFastingWindow: isFastingHour,
                                  isMultiSelect: _isMultiSelect,
                                  selectedIds: _selectedIds,
                                  freshEntryIds: freshEntryIds,
                                  onArrivalHighlightComplete: (id) {
                                    if (!mounted) return;
                                    final current = ref.read(
                                      lastLoggedEntryIdsProvider,
                                    );
                                    if (!current.containsKey(id)) {
                                      return;
                                    }
                                    final next = Map<int, DateTime>.of(current)
                                      ..remove(id);
                                    ref
                                        .read(
                                          lastLoggedEntryIdsProvider.notifier,
                                        )
                                        .set(
                                          Map<int, DateTime>.unmodifiable(next),
                                        );
                                  },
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
                                    AppFeedback.playPair(
                                      haptic: SiqueHaptic.light,
                                      sound: SiqueSound.logFood,
                                    );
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
                                    showSiqueSnackBar(
                                      context,
                                      'Duplicated ${entry.foodName}',
                                      aboveDock: true,
                                      duration: const Duration(seconds: 5),
                                      action: SnackBarAction(
                                        label: 'Undo',
                                        textColor: context.sc.activeBlueText,
                                        onPressed: () {
                                          AppSounds.deleteUndo();
                                          ref
                                              .read(
                                                dailyFoodLogsProvider.notifier,
                                              )
                                              .removeEntry(insertedId);
                                        },
                                      ),
                                    );
                                  },
                                  onEntryDelete: (entry) {
                                    AppFeedback.playPair(
                                      haptic: SiqueHaptic.heavy,
                                      sound: SiqueSound.deleteUndo,
                                    );
                                    ref
                                        .read(dailyFoodLogsProvider.notifier)
                                        .removeEntry(entry.id);
                                    showSiqueSnackBar(
                                      context,
                                      'Removed ${entry.foodName}',
                                      aboveDock: true,
                                      duration: const Duration(seconds: 5),
                                      action: SnackBarAction(
                                        label: 'Undo',
                                        textColor: context.sc.activeBlueText,
                                        onPressed: () {
                                          AppSounds.deleteUndo();
                                          ref
                                              .read(
                                                dailyFoodLogsProvider.notifier,
                                              )
                                              .restoreEntry(entry);
                                        },
                                      ),
                                    );
                                  },
                                );
                              }, childCount: visibleHours.length),
                            ),

                          // Bottom padding to avoid floating navigation dock overlap
                          const SliverToBoxAdapter(
                            child: SizedBox(height: 110),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
