import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/recipes_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';
import 'package:sique/presentation/widgets/sique_dialog_helper.dart';

/// Bottom sheet for browsing, creating, and logging Custom Recipes
/// with MacroFactor-style "Explode Ingredients to Timeline" decomposition.
class RecipeBuilderSheet extends ConsumerStatefulWidget {
  const RecipeBuilderSheet({
    super.key,
    required this.mealType,
    required this.loggedAt,
    this.onLogged,
  });

  final MealType mealType;
  final DateTime loggedAt;
  final ValueChanged<String>? onLogged;

  static Future<void> show(
    BuildContext context, {
    required MealType mealType,
    required DateTime loggedAt,
    ValueChanged<String>? onLogged,
  }) {
    return showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RecipeBuilderSheet(
        mealType: mealType,
        loggedAt: loggedAt,
        onLogged: onLogged,
      ),
    );
  }

  @override
  ConsumerState<RecipeBuilderSheet> createState() => _RecipeBuilderSheetState();
}

class _RecipeBuilderSheetState extends ConsumerState<RecipeBuilderSheet> {
  Future<void> _openCreateRecipeDialog() async {
    final nameCtrl = TextEditingController();
    final servingsCtrl = TextEditingController();
    final totalWeightCtrl = TextEditingController();
    final kcalCtrl = TextEditingController();
    final pCtrl = TextEditingController();
    final cCtrl = TextEditingController();
    final fCtrl = TextEditingController();
    String? validationError;

    try {
      final confirmed = await showSiqueDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: context.sc.cardSurface,
            title: Text(
              'Create Quick Custom Recipe',
              style: TextStyle(color: context.sc.textPrimary, fontSize: 17),
            ),
            content: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    inputFormatters: [LengthLimitingTextInputFormatter(80)],
                    style: TextStyle(color: context.sc.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Recipe Name',
                      hintText: 'e.g. Paneer Bhurji Bowl',
                      labelStyle: TextStyle(color: context.sc.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: servingsCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    style: TextStyle(
                      color: context.sc.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      labelText: 'Total Servings',
                      hintText: 'e.g. 2',
                      labelStyle: TextStyle(color: context.sc.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: kcalCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(7),
                          ],
                          style: TextStyle(
                            color: context.sc.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          decoration: InputDecoration(
                            labelText: 'Batch kcal',
                            hintText: 'e.g. 450',
                            labelStyle: TextStyle(
                              color: context.sc.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: pCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(6),
                          ],
                          style: TextStyle(
                            color: context.sc.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          decoration: InputDecoration(
                            labelText: 'Protein (g)',
                            hintText: 'e.g. 35',
                            labelStyle: TextStyle(
                              color: context.sc.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: cCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(6),
                          ],
                          style: TextStyle(
                            color: context.sc.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          decoration: InputDecoration(
                            labelText: 'Carbs (g)',
                            hintText: 'e.g. 45',
                            labelStyle: TextStyle(
                              color: context.sc.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: fCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(6),
                          ],
                          style: TextStyle(
                            color: context.sc.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          decoration: InputDecoration(
                            labelText: 'Fat (g)',
                            hintText: 'e.g. 12',
                            labelStyle: TextStyle(
                              color: context.sc.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('recipe_total_weight_field'),
                    controller: totalWeightCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [LengthLimitingTextInputFormatter(7)],
                    style: TextStyle(
                      color: context.sc.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      labelText: 'Total Weight (g, optional)',
                      hintText: 'Defaults to 250g × servings',
                      labelStyle: TextStyle(color: context.sc.textSecondary),
                    ),
                  ),
                  if (validationError != null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        container: true,
                        liveRegion: true,
                        child: Text(
                          validationError!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: context.sc.errorText,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty) {
                    setDialogState(
                      () => validationError = 'Please enter a recipe name.',
                    );
                    return;
                  }
                  final s = int.tryParse(servingsCtrl.text.trim());
                  if (s == null || s < 1) {
                    setDialogState(
                      () => validationError = 'Servings must be at least 1.',
                    );
                    return;
                  }
                  final macroFields = [
                    ('Calories', kcalCtrl.text.trim()),
                    ('Protein', pCtrl.text.trim()),
                    ('Carbs', cCtrl.text.trim()),
                    ('Fat', fCtrl.text.trim()),
                  ];
                  for (final (label, raw) in macroFields) {
                    if (raw.isEmpty) continue;
                    final parsed = double.tryParse(raw.replaceAll(',', '.'));
                    if (parsed == null || !parsed.isFinite || parsed < 0) {
                      setDialogState(
                        () => validationError =
                            '$label must be a non-negative number.',
                      );
                      return;
                    }
                  }
                  final rawWeight = totalWeightCtrl.text.trim();
                  if (rawWeight.isNotEmpty) {
                    final parsedWeight = double.tryParse(
                      rawWeight.replaceAll(',', '.'),
                    );
                    if (parsedWeight == null ||
                        !parsedWeight.isFinite ||
                        parsedWeight <= 0) {
                      setDialogState(
                        () => validationError =
                            'Total Weight must be a positive number.',
                      );
                      return;
                    }
                  }
                  Navigator.of(ctx).pop(true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.sc.accent,
                  foregroundColor: context.sc.buttonText,
                ),
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );

      if (confirmed == true && nameCtrl.text.trim().isNotEmpty && mounted) {
        final db = ref.read(databaseProvider);
        final now = ref.read(clockProvider)();
        final id = 'rec_${now.millisecondsSinceEpoch}';
        final servings = (int.tryParse(servingsCtrl.text.trim()) ?? 1).clamp(
          1,
          100,
        );
        final rawTotalWeight = double.tryParse(
          totalWeightCtrl.text.trim().replaceAll(',', '.'),
        );
        final totalWeightG = rawTotalWeight != null
            ? rawTotalWeight.clamp(1.0, 50000.0)
            : 250.0 * servings;
        final kcal =
            double.tryParse(kcalCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
        final p =
            double.tryParse(pCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
        final c =
            double.tryParse(cCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
        final f =
            double.tryParse(fCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;

        final recipe = CustomRecipe(
          id: id,
          userId: db.currentUserId,
          name: nameCtrl.text.trim(),
          servings: servings,
          totalWeightG: totalWeightG,
          createdAt: now,
          updatedAt: now,
          ingredients: [
            RecipeIngredient(
              id: '${id}_base',
              recipeId: id,
              foodId: -999,
              foodName: '${nameCtrl.text.trim()} Base Mix',
              servingQuantity: servings.toDouble(),
              unitName: '1 Batch Unit',
              gramWeight: totalWeightG,
              calories: kcal,
              protein: p,
              carbs: c,
              fat: f,
              fiber: 2.0,
            ),
          ],
        );
        ref.read(customRecipesProvider.notifier).saveRecipe(recipe);
        AppFeedback.playPair(
          haptic: SiqueHaptic.success,
          sound: SiqueSound.logFood,
        );
      }
    } finally {
      nameCtrl.dispose();
      servingsCtrl.dispose();
      totalWeightCtrl.dispose();
      kcalCtrl.dispose();
      pCtrl.dispose();
      cCtrl.dispose();
      fCtrl.dispose();
    }
  }

  Future<void> _showLogRecipeOptions(CustomRecipe recipe) async {
    var servings = 1.0;
    await showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.sc.cardSurface,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final kcal = (recipe.caloriesPerServing * servings).round();
          final protein = (recipe.proteinPerServing * servings);
          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 10)),
                  Text(
                    recipe.name,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: context.sc.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$kcal kcal · ${protein.toStringAsFixed(1)}g P for $servings ${servings == 1.0 ? 'serving' : 'servings'}',
                    style: TextStyle(
                      fontSize: 13,
                      color: context.sc.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Decrease servings',
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                        onPressed: () {
                          if (servings > 0.5) {
                            setSheetState(() => servings -= 0.5);
                          }
                        },
                      ),
                      Text(
                        '${servings.toStringAsFixed(servings == servings.roundToDouble() ? 0 : 1)} servings',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.sc.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Increase servings',
                        icon: const Icon(Icons.add_circle_outline_rounded),
                        onPressed: () {
                          if (servings < 50.0) {
                            setSheetState(() => servings += 0.5);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        AppFeedback.playPair(
                          haptic: SiqueHaptic.success,
                          sound: SiqueSound.logFood,
                        );
                        ref
                            .read(customRecipesProvider.notifier)
                            .logRecipe(
                              recipe: recipe,
                              servings: servings,
                              mealType: widget.mealType,
                              loggedAt: widget.loggedAt,
                              explodeIngredients: false,
                            );
                        Navigator.of(ctx).pop();
                        Navigator.of(context).pop();
                        widget.onLogged?.call(
                          'Logged $servings× ${recipe.name}',
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        splashFactory: NoSplash.splashFactory,
                        backgroundColor: context.sc.buttonBackground,
                        foregroundColor: context.sc.buttonText,
                      ),
                      child: const Text('Log as Single Recipe Entry'),
                    ),
                  ),
                  if (recipe.ingredients.length > 1) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          splashFactory: NoSplash.splashFactory,
                        ),
                        onPressed: () {
                          AppFeedback.playPair(
                            haptic: SiqueHaptic.success,
                            sound: SiqueSound.logFood,
                          );
                          final count = ref
                              .read(customRecipesProvider.notifier)
                              .logRecipe(
                                recipe: recipe,
                                servings: servings,
                                mealType: widget.mealType,
                                loggedAt: widget.loggedAt,
                                explodeIngredients: true,
                              );
                          Navigator.of(ctx).pop();
                          Navigator.of(context).pop();
                          widget.onLogged?.call(
                            'Exploded ${recipe.name} into $count ingredients',
                          );
                        },
                        icon: const Icon(Icons.call_split_rounded, size: 18),
                        label: Text(
                          'Explode ${recipe.ingredients.length} Ingredients to Timeline',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recipes = ref.watch(customRecipesProvider);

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
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 10)),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Custom Recipes',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: context.sc.textPrimary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _openCreateRecipeDialog,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New Recipe'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (recipes.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 32,
                    horizontal: 16,
                  ),
                  child: Text(
                    'No custom recipes yet. Stage items on your plate and tap "Save Recipe", or tap "+ New Recipe".',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.sc.textSecondary),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    itemCount: recipes.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final recipe = recipes[idx];
                      return SiqueBouncy(
                        onTap: () => _showLogRecipeOptions(recipe),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.sc.cardElevated,
                            borderRadius: AppRadii.mdBorderRadius,
                            border: Border.all(
                              color: context.sc.cardBorder,
                              width: 0.7,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      recipe.name,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: context.sc.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${recipe.caloriesPerServing.round()} kcal / serving · ${recipe.proteinPerServing.toStringAsFixed(1)}g P · ${recipe.ingredients.length} items',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.sc.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit recipe & cooked weight',
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 20,
                                  color: context.sc.activeBlue,
                                ),
                                onPressed: () => _openEditRecipeDialog(recipe),
                              ),
                              IconButton(
                                tooltip: 'Delete recipe',
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 20,
                                  color: context.sc.textSecondary,
                                ),
                                onPressed: () async {
                                  final confirmed = await showSiqueDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      backgroundColor: context.sc.cardSurface,
                                      title: const Text('Delete recipe?'),
                                      content: Text(
                                        'Delete "${recipe.name}" permanently?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(ctx).pop(false),
                                          child: const Text('Cancel'),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(ctx).pop(true),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed == true && mounted) {
                                    ref
                                        .read(customRecipesProvider.notifier)
                                        .deleteRecipe(recipe.id);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openEditRecipeDialog(CustomRecipe recipe) async {
    final nameCtrl = TextEditingController(text: recipe.name);
    final servingsCtrl = TextEditingController(
      text: recipe.servings.toString(),
    );
    final cookedCtrl = TextEditingController(
      text: recipe.cookedWeightG?.toStringAsFixed(0) ?? '',
    );

    try {
      final ok = await showSiqueDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: context.sc.cardSurface,
          title: Text(
            'Edit Recipe',
            style: TextStyle(color: context.sc.textPrimary),
          ),
          content: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  inputFormatters: [LengthLimitingTextInputFormatter(80)],
                  decoration: const InputDecoration(labelText: 'Recipe Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: servingsCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  decoration: const InputDecoration(labelText: 'Servings'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: cookedCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [LengthLimitingTextInputFormatter(7)],
                  decoration: const InputDecoration(
                    labelText: 'Total Cooked Weight (g, optional)',
                    hintText: 'Overrides raw ingredient weight',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (ok == true && mounted) {
        final rawCooked = double.tryParse(
          cookedCtrl.text.trim().replaceAll(',', '.'),
        );
        final safeCooked =
            rawCooked != null && rawCooked.isFinite && rawCooked > 0
            ? rawCooked.clamp(1.0, 50000.0)
            : null;
        final updated = recipe.copyWith(
          name: nameCtrl.text.trim().isEmpty
              ? recipe.name
              : nameCtrl.text.trim(),
          servings: (int.tryParse(servingsCtrl.text.trim()) ?? recipe.servings)
              .clamp(1, 100),
          cookedWeightG: safeCooked,
          updatedAt: ref.read(clockProvider)(),
        );
        ref.read(customRecipesProvider.notifier).saveRecipe(updated);
      }
    } finally {
      nameCtrl.dispose();
      servingsCtrl.dispose();
      cookedCtrl.dispose();
    }
  }
}
