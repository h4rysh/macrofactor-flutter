import 'dart:async';
import 'package:sique/presentation/widgets/sique_snackbar_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/food_models.dart';
import '../../domain/models/oil_modifier_display.dart';
import '../../domain/nutrition/food_search_ranker.dart';
import '../../domain/nutrition/portion_conversion_service.dart';
import '../providers/app_providers.dart';
import '../providers/plate_staging_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/food/barcode_scanner_sheet.dart';
import '../widgets/food/best_match_food_card.dart';
import '../widgets/food/quick_add_macros_sheet.dart';
import '../widgets/food/recipe_builder_sheet.dart';
import '../widgets/food/search_food_result_tile.dart';
import '../widgets/food/staging_plate_sheet.dart';
import '../widgets/food_search_indian_staples.dart';
import '../widgets/food_svg_icon.dart';
import '../widgets/sique_empty_state.dart';
import 'plate_serving_sheet.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_celebration.dart';
import 'package:sique/presentation/widgets/sique_page_route.dart';

enum FoodFilterType {
  all('All'),
  southIndian('South Indian'),
  northIndian('North Indian'),
  highProtein('High Protein'),
  vegetarian('Vegetarian'),
  streetFood('Street Food'),
  indoChinese('Indo-Chinese');

  const FoodFilterType(this.displayName);
  final String displayName;
}

/// Instant FTS5 Food Search screen for Indian & Global foods.
/// Features cuisine and macro filter pills, and opens the authentic PlateServingSheet.
class FoodSearchScreen extends ConsumerStatefulWidget {
  const FoodSearchScreen({
    super.key,
    this.mealType = MealType.lunch,
    this.initialLoggedAt,
  });

  final MealType mealType;
  final DateTime? initialLoggedAt;

  static Route<void> route({
    MealType mealType = MealType.lunch,
    DateTime? initialLoggedAt,
    Rect? sourceRect,
    BorderRadius? sourceBorderRadius,
    Color? sourceColor,
  }) {
    return SiquePageRoute.spatialRise<void>(
      builder: (_) => FoodSearchScreen(
        mealType: mealType,
        initialLoggedAt: initialLoggedAt,
      ),
    );
  }

  @override
  ConsumerState<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends ConsumerState<FoodSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;
  int _searchSequence = 0;
  List<FoodItem> _searchResults = [];
  bool _isLoading = false;
  String? _searchError;
  FoodFilterType _selectedFilter = FoodFilterType.all;

  DateTime get _resolvedLoggedAt =>
      widget.initialLoggedAt ?? ref.read(clockProvider)();

  void _quickAddFromSearch(FoodItem food) {
    final db = ref.read(databaseProvider);
    final portionUnits = db.getPortionUnits(food.id);
    final defaultUnit = OilModifierDisplay.resolveDefaultUnit(
      portionUnits,
      db.getSetting('default_portion_unit', 'Smart (Food Default)'),
      food.defaultPortionUnit,
    );
    final defaultOil = PortionConversionService.isEligibleForOilModifier(food)
        ? OilModifierDisplay.fromPreferenceSetting(
            db.getSetting('default_oil_modifier', 'none'),
          )
        : OilModifier.none;

    final isGramUnit = defaultUnit.unitName.toLowerCase().contains('gram') ||
        defaultUnit.gramsPerUnit <= 1.0;
    ref.read(plateStagingProvider.notifier).addItem(
          food,
          unit: defaultUnit,
          quantity: isGramUnit ? 100.0 : 1.0,
          oilModifier: defaultOil,
        );

    final staged = ref.read(plateStagingProvider);
    final totalKcal =
        staged.fold(0.0, (sum, i) => sum + i.nutrition.calories).round();
    SemanticsService.sendAnnouncement(
      View.of(context),
      'Staged ${food.name} on plate. ${staged.length} items staged, $totalKcal calories total',
      TextDirection.ltr,
    );
  }

  void _openStagingSheet() {
    StagingPlateSheet.show(
      context,
      mealType: widget.mealType,
      loggedAt: _resolvedLoggedAt,
      onCommitted: (count) {
        if (!mounted || count <= 0) return;
        Navigator.of(context).pop();
      },
    );
  }

  void _commitStagedPlate() {
    final loggedAt = _resolvedLoggedAt;
    final count = ref.read(plateStagingProvider.notifier).commitToLog(
          mealType: widget.mealType,
          loggedAt: loggedAt,
        );
    if (!mounted) return;
    if (count > 0) {
      AppFeedback.playPair(
        haptic: SiqueHaptic.success,
        sound: SiqueSound.logFood,
      );
      showSiqueLogCelebration(
        context,
        label: 'Logged $count ${count == 1 ? 'item' : 'items'}',
      );
      showSiqueSnackBar(
        context,
        'Logged $count staged ${count == 1 ? 'item' : 'items'}',
        aboveDock: true,
        backgroundColor: context.sc.cardElevated,
        duration: const Duration(seconds: 2),
      );
    }
    Navigator.pop(context);
  }

  void _openManualFoodSheet() {
    final loggedAt = _resolvedLoggedAt;
    QuickAddMacrosSheet.show(
      context,
      date: loggedAt,
      mealType: widget.mealType,
      loggedAt: loggedAt,
    );
  }

  @override
  void initState() {
    super.initState();
    _searchResults = ref.read(defaultFoodBrowseProvider);
    _isLoading = false;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 150), () {
      _performSearch(text);
    });
  }

  Future<void> _performSearch(String query) async {
    final searchId = ++_searchSequence;
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty && _selectedFilter == FoodFilterType.all) {
      final cached = ref.read(defaultFoodBrowseProvider);
      if (!mounted) return;
      setState(() {
        _searchResults = cached;
        _isLoading = false;
        _searchError = null;
      });
      return;
    }
    setState(() {
      if (_searchResults.isEmpty) {
        _isLoading = true;
      }
      _searchError = null;
    });
    try {
      final db = ref.read(databaseProvider);
      final filterKey = _selectedFilter.name;
      final alias = trimmedQuery.isNotEmpty
          ? IndianFoodAliases.resolveAlias(trimmedQuery)
          : null;
      final hasDistinctAlias =
          alias != null && alias.toLowerCase() != trimmedQuery.toLowerCase();

      var results = await db.foodDao.searchFoodsFilteredAsync(
        query,
        filterKey: filterKey,
        limit: 60,
      );
      final hadRawResults = results.isNotEmpty;
      var effectiveRankQuery = query;
      if (hasDistinctAlias) {
        final aliasResults = await db.foodDao.searchFoodsFilteredAsync(
          alias,
          filterKey: filterKey,
          limit: 60,
        );
        if (aliasResults.isNotEmpty) {
          final mergedById = <int, FoodItem>{
            for (final item in results) item.id: item,
            for (final item in aliasResults) item.id: item,
          };
          results = mergedById.values.toList(growable: false);
          if (!hadRawResults) {
            effectiveRankQuery = alias;
          }
        }
      }
      if (!mounted || searchId != _searchSequence) return;

      final rankedResults = effectiveRankQuery == query
          ? results
          : FoodSearchRanker.rank(results, effectiveRankQuery);
      setState(() {
        _searchResults = rankedResults;
        _isLoading = false;
      });
      if (query.trim().isNotEmpty) {
        SemanticsService.sendAnnouncement(
          View.of(context),
          '${rankedResults.length} food items found for "$query"',
          TextDirection.ltr,
        );
      }
    } catch (_) {
      if (!mounted || searchId != _searchSequence) return;
      setState(() {
        _isLoading = false;
        _searchError = 'Unable to search local food catalog right now.';
      });
    }
  }

  void _openPlateSheet(FoodItem food) {
    final db = ref.read(databaseProvider);
    final profile = ref.read(userProfileProvider);
    final portionUnits = db.getPortionUnits(food.id);
    final macroTargets = ref.read(macroTargetProvider);
    final summary = ref.read(dailyNutritionSummaryProvider);
    final defaultOil = PortionConversionService.isEligibleForOilModifier(food)
        ? OilModifierDisplay.fromPreferenceSetting(
            db.getSetting('default_oil_modifier', 'none'),
          )
        : OilModifier.none;
    final nav = Navigator.of(context);

    PlateServingSheet.show(
      context: context,
      food: food,
      portionUnits: portionUnits,
      macroTargets: macroTargets,
      initialLoggedAt: _resolvedLoggedAt,
      initialMealType: widget.mealType,
      initialOilModifier: defaultOil,
      defaultPortionPreference:
          db.getSetting('default_portion_unit', 'Smart (Food Default)'),
      isVegan: OilModifierDisplay.isVegan(profile.dietType),
      remainingCaloriesToday: macroTargets.targetCalories - summary.calories,
      onDetailedConfirm: ({
        required FoodItem food,
        required PortionUnit unit,
        required double quantity,
        required OilModifier oilModifier,
        required MealType mealType,
        required DateTime loggedAt,
      }) {
        ref.read(dailyFoodLogsProvider.notifier).addEntry(
              food: food,
              portionUnit: unit,
              quantity: quantity,
              mealType: mealType,
              oilModifier: oilModifier,
              loggedAt: loggedAt,
            );

        final snackBg = context.sc.cardElevated;
        showSiqueSnackBar(
          context,
          'Logged ${food.name} to Plate',
          aboveDock: true,
          backgroundColor: snackBg,
          duration: const Duration(seconds: 2),
        );

        nav.pop();
      },
      onLogConfirmed: ({
        required PortionUnit unit,
        required double quantity,
        required OilModifier oilModifier,
        required DateTime loggedAt,
      }) {},
    );
  }

  void _quickLogFood(FoodItem food) {
    AppHaptics.mediumImpact();
    final db = ref.read(databaseProvider);
    final portionUnits = db.getPortionUnits(food.id);
    final defaultUnit = OilModifierDisplay.resolveDefaultUnit(
      portionUnits,
      db.getSetting('default_portion_unit', 'Smart (Food Default)'),
      food.defaultPortionUnit,
    );
    final defaultOil = PortionConversionService.isEligibleForOilModifier(food)
        ? OilModifierDisplay.fromPreferenceSetting(
            db.getSetting('default_oil_modifier', 'none'),
          )
        : OilModifier.none;

    final isGramUnit = defaultUnit.unitName.toLowerCase().contains('gram') ||
        defaultUnit.gramsPerUnit <= 1.0;
    ref.read(dailyFoodLogsProvider.notifier).addEntry(
          food: food,
          portionUnit: defaultUnit,
          quantity: isGramUnit ? 100.0 : 1.0,
          mealType: widget.mealType,
          oilModifier: defaultOil,
          loggedAt: _resolvedLoggedAt,
        );

    showSiqueLogCelebration(context, label: 'Logged');
    showSiqueSnackBar(
      context,
      'Logged ${isGramUnit ? '100g' : '1×'} ${food.name} to Plate',
      aboveDock: true,
      backgroundColor: context.sc.cardElevated,
      duration: const Duration(seconds: 2),
    );

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final recentFoods = ref.watch(recentLoggedFoodsProvider);
    final stagedItems = ref.watch(plateStagingProvider);
    final stagedCountsByFoodId = <int, int>{};
    for (final item in stagedItems) {
      final qtyCount = item.quantity >= 1 ? item.quantity.round() : 1;
      stagedCountsByFoodId[item.food.id] =
          (stagedCountsByFoodId[item.food.id] ?? 0) + qtyCount;
    }
    final stagedKcal =
        stagedItems.fold(0.0, (sum, i) => sum + i.nutrition.calories).round();

    return Scaffold(
      backgroundColor: context.sc.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Search Food',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Custom Recipes',
            icon: const Icon(Icons.menu_book_rounded, size: 22),
            onPressed: () {
              RecipeBuilderSheet.show(
                context,
                mealType: widget.mealType,
                loggedAt: widget.initialLoggedAt ?? ref.read(clockProvider)(),
                onLogged: (msg) {
                  if (!mounted) return;
                  showSiqueSnackBar(
                    context,
                    msg,
                    aboveDock: true,
                    backgroundColor: context.sc.cardElevated,
                  );
                  Navigator.of(context).pop();
                },
              );
            },
          ),
          IconButton(
            tooltip: 'Scan Barcode',
            icon: Icon(
              Icons.qr_code_scanner_rounded,
              size: 22,
              color: context.sc.accent,
            ),
            onPressed: () {
              BarcodeScannerSheet.show(
                context,
                mealType: widget.mealType,
                loggedAt: widget.initialLoggedAt ?? ref.read(clockProvider)(),
                stageMode: true,
              );
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(
            (124.0 * MediaQuery.textScalerOf(context).scale(1.0))
                .clamp(124.0, 180.0),
          ),
          child: Column(
            children: [
              // Search Input Box
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(100),
                  ],
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.search,
                  textCapitalization: TextCapitalization.none,
                  scrollPadding: const EdgeInsets.only(bottom: 250),
                  onSubmitted: (query) {
                    _debounceTimer?.cancel();
                    _performSearch(query);
                    FocusScope.of(context).unfocus();
                  },
                  style: TextStyle(
                    color: context.sc.textPrimary,
                    fontSize: 16,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search foods...',
                    hintStyle: TextStyle(
                      color: context.sc.textSecondary,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: context.sc.accent,
                    ),
                    suffixIcon: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _searchController,
                      builder: (context, value, _) {
                        if (value.text.isEmpty) return const SizedBox.shrink();
                        return IconButton(
                          tooltip: 'Clear search',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            Icons.clear_rounded,
                            color: context.sc.textSecondary,
                          ),
                          onPressed: () {
                            _debounceTimer?.cancel();
                            _searchController.clear();
                            _performSearch('');
                          },
                        );
                      },
                    ),
                    filled: true,
                    fillColor: context.sc.cardElevated,
                    contentPadding: const EdgeInsets.symmetric(
                        vertical: 12, horizontal: 16),
                    border: const OutlineInputBorder(
                        borderRadius: AppRadii.lgBorderRadius,
                        borderSide: BorderSide.none),
                    enabledBorder: const OutlineInputBorder(
                        borderRadius: AppRadii.lgBorderRadius,
                        borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: AppRadii.lgBorderRadius,
                        borderSide:
                            BorderSide(color: context.sc.accent, width: 1.5)),
                  ),
                  onChanged: _onSearchChanged,
                ),
              ),

              const SizedBox(height: 14),

              // Filter Pills Row
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: FoodFilterType.values.map((filter) {
                    final isSelected = _selectedFilter == filter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Semantics(
                        button: true,
                        selected: isSelected,
                        label: 'Filter: ${filter.displayName}',
                        child: SiqueBouncy(
                          scaleDown: 0.94,
                          onTap: () {
                            _debounceTimer?.cancel();
                            setState(() {
                              if (isSelected && filter != FoodFilterType.all) {
                                _selectedFilter = FoodFilterType.all;
                              } else {
                                _selectedFilter = filter;
                              }
                            });
                            _performSearch(_searchController.text);
                          },
                          child: AnimatedScale(
                            scale: isSelected ? 1.05 : 1.0,
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : AppMotion.fast,
                            curve: AppMotion.stitchSpring,
                            child: AnimatedContainer(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : AppMotion.micro,
                              curve: AppMotion.easeOut,
                              constraints: const BoxConstraints(minHeight: 48),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? context.sc.buttonBackground
                                    : context.sc.cardElevated,
                                borderRadius: AppRadii.xlBorderRadius,
                                border: Border.all(
                                  color: isSelected
                                      ? context.sc.buttonBackground
                                      : context.sc.cardBorder,
                                  width: isSelected ? 1.2 : 0.8,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedContainer(
                                    duration:
                                        MediaQuery.disableAnimationsOf(context)
                                            ? Duration.zero
                                            : AppMotion.fast,
                                    curve: AppMotion.easeOut,
                                    width: isSelected ? 6 : 0,
                                    height: 6,
                                    margin: EdgeInsets.only(
                                      right: isSelected ? 6 : 0,
                                    ),
                                    decoration: BoxDecoration(
                                      color: context.sc.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  Text(
                                    filter.displayName,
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
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      body: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Recent & Frequent 1-Tap Row
              if (_searchController.text.isEmpty && recentFoods.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 16,
                        color: context.sc.accent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'RECENT & FREQUENT (1-TAP)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: context.sc.textSecondary,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 58,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: recentFoods.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final food = recentFoods[index];
                      return SiqueBouncy(
                        scaleDown: 0.94,
                        onTap: () => _openPlateSheet(food),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: context.sc.cardSurface,
                            borderRadius: AppRadii.mdBorderRadius,
                            border: Border.all(
                              color: context.sc.cardBorder,
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FoodSvgIcon(iconName: food.iconName, size: 22),
                              const SizedBox(width: 6),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 160),
                                child: Text(
                                  food.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: context.sc.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Semantics(
                                button: true,
                                label: 'Quick log ${food.name}',
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _quickLogFood(food),
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Center(
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: context.sc.accentSoft,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.add_rounded,
                                          size: 16,
                                          color: context.sc.accent,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Divider(height: 1, color: context.sc.cardBorder),
              ],
              if (_searchController.text.isEmpty &&
                  _selectedFilter == FoodFilterType.all &&
                  _searchResults.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 4, 0, 4),
                  child: IndianStapleChips(
                    onStapleSelected: (staple) {
                      _searchController.text = staple;
                      _performSearch(staple);
                    },
                  ),
                ),
              ],
              Expanded(
                child: _isLoading
                    ? const FoodSearchSkeletonList()
                    : _searchError != null
                        ? SiqueEmptyState(
                            icon: Icons.error_outline_rounded,
                            title: 'Search unavailable',
                            message: _searchError!,
                            actionLabel: 'Retry',
                            onAction: () =>
                                _performSearch(_searchController.text),
                          )
                        : _searchResults.isEmpty
                            ? (_searchController.text.isEmpty
                                ? IndianStapleChips(
                                    onStapleSelected: (staple) {
                                      _searchController.text = staple;
                                      _performSearch(staple);
                                    },
                                  )
                                : SiqueEmptyState(
                                    icon: Icons.search_off_rounded,
                                    title: 'No foods found',
                                    message:
                                        'No results for "${_searchController.text}".',
                                    actionLabel: _searchController.text
                                            .trim()
                                            .isNotEmpty
                                        ? 'Quick add "${_searchController.text.trim()}" manually'
                                        : null,
                                    onAction:
                                        _searchController.text.trim().isNotEmpty
                                            ? _openManualFoodSheet
                                            : null,
                                  ))
                            : ListView.separated(
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                padding: EdgeInsets.fromLTRB(
                                  16,
                                  16,
                                  16,
                                  (stagedItems.isNotEmpty ? 96 : 16) +
                                      MediaQuery.paddingOf(context).bottom,
                                ),
                                itemCount: _searchResults.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final food = _searchResults[index];
                                  final hasQuery =
                                      _searchController.text.trim().isNotEmpty;
                                  if (hasQuery && index == 0) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        BestMatchFoodCard(
                                          key: ValueKey('best_${food.id}'),
                                          food: food,
                                          isStaged: stagedCountsByFoodId
                                              .containsKey(food.id),
                                          stagedCount:
                                              stagedCountsByFoodId[food.id] ??
                                                  0,
                                          onTap: () => _openPlateSheet(food),
                                          onQuickStage: () =>
                                              _quickAddFromSearch(food),
                                          onStagedTap: _openStagingSheet,
                                        ),
                                        if (_searchResults.length > 1) ...[
                                          const SizedBox(height: 16),
                                          Text(
                                            'OTHER VARIATIONS',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: context.sc.textSecondary,
                                              letterSpacing: 0.7,
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  }
                                  return SearchFoodResultTile(
                                    key: ValueKey('result_${food.id}'),
                                    food: food,
                                    searchQuery: _searchController.text,
                                    index: index,
                                    totalCount: _searchResults.length,
                                    isStaged: stagedCountsByFoodId
                                        .containsKey(food.id),
                                    stagedCount:
                                        stagedCountsByFoodId[food.id] ?? 0,
                                    onTap: () => _openPlateSheet(food),
                                    onQuickStage: () =>
                                        _quickAddFromSearch(food),
                                    onStagedTap: _openStagingSheet,
                                  );
                                },
                              ),
              ),
            ],
          ),
          if (stagedItems.isNotEmpty)
            PlateReviewBar(
              itemCount: stagedItems.length,
              totalCalories: stagedKcal,
              buttonLabel: 'Log (${stagedItems.length})',
              onExpand: _openStagingSheet,
              onDone: _commitStagedPlate,
            ),
        ],
      ),
    );
  }
}
