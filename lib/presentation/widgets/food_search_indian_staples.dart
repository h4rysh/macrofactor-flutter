import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:sique/presentation/widgets/sique_motion_primitives.dart';
import 'package:sique/presentation/widgets/sique_rolling_digits.dart';
import '../theme/app_theme.dart';
import 'sique_entrance.dart';
import 'sique_frosted_chrome.dart';
import 'sique_shimmer.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// Regional Indian food transliteration dictionary mapping Hindi, Tamil, Telugu,
/// and regional vernacular names to standard English/IFCT searchable terms.
class IndianFoodAliases {
  const IndianFoodAliases._();

  static const Map<String, String> _aliases = {
    // Grains & Breads
    'chawal': 'rice',
    'bhat': 'rice',
    'sadham': 'rice',
    'annam': 'rice',
    'roti': 'chapati',
    'phulka': 'chapati',
    'paratha': 'paratha',
    'parota': 'parotta',
    'porotta': 'parotta',
    'parotta': 'parotta',
    'poha': 'flattened rice',
    'aval': 'flattened rice',
    'upma': 'upma',
    'idli': 'idli',
    'dosa': 'dosa',
    'rava': 'semolina',
    'suji': 'semolina',

    // Street, Indo-Chinese & Middle Eastern
    'shavarma': 'shawarma',
    'shawarma': 'shawarma',
    'kuboos': 'kubboos',
    'kubbos': 'kubboos',
    'kottu': 'kothu',
    'kothu': 'kothu',
    'momo': 'momos',
    'dimsum': 'momos',
    'chowmein': 'hakka noodles',
    'maggie': 'maggi',
    'chilly': 'chilli',

    // Dairy & Beverages
    'dahi': 'curd',
    'thayir': 'curd',
    'perugu': 'curd',
    'yogurt': 'curd',
    'curd': 'curd',
    'paneer': 'paneer',
    'doodh': 'milk',
    'paal': 'milk',
    'paalu': 'milk',
    'makhan': 'butter',
    'vennai': 'butter',
    'ghee': 'ghee',
    'chaas': 'buttermilk',
    'mor': 'buttermilk',
    'chai': 'tea',
    'chaya': 'tea',

    // Pulses & Lentils
    'dal': 'dal',
    'paruppu': 'dal',
    'pappu': 'dal',
    'rajma': 'kidney beans',
    'chole': 'chickpeas',
    'chana': 'chickpeas',
    'moong': 'green gram',
    'urad': 'black gram',
    'masoor': 'lentil',
    'sambar': 'sambar',
    'rasam': 'rasam',

    // Vegetables
    'sabzi': 'vegetables',
    'aloo': 'potato',
    'urulaikizhangu': 'potato',
    'bangaladumpa': 'potato',
    'pyaz': 'onion',
    'vengayam': 'onion',
    'ulli': 'onion',
    'tamatar': 'tomato',
    'thakkali': 'tomato',
    'palak': 'spinach',
    'keerai': 'spinach',
    'gobi': 'cauliflower',
    'phoolgobi': 'cauliflower',
    'patta gobi': 'cabbage',
    'mutter': 'peas',
    'matar': 'peas',
    'pattani': 'peas',
    'bhindi': 'okra',
    'vendakkai': 'okra',
    'baingan': 'eggplant',
    'brinjal': 'eggplant',

    // Protein & Eggs
    'anda': 'egg',
    'muttai': 'egg',
    'guddu': 'egg',
    'murgh': 'chicken',
    'koli': 'chicken',
    'kozhi': 'chicken',
    'machli': 'fish',
    'meen': 'fish',
    'chepa': 'fish',
    'gosht': 'mutton',
    'mamsam': 'mutton',
  };

  static const Map<String, String> _multiWordAliases = {
    'patta gobi': 'cabbage',
    'chow mein': 'hakka noodles',
  };

  /// Translates vernacular tokens in [query] to canonical English/IFCT search
  /// terms (e.g. `"boiled anda"` -> `"boiled egg"`, `"kozhi biryani"` ->
  /// `"chicken biryani"`, `"chicken chawal"` -> `"chicken rice"`).
  ///
  /// Returns `null` when [query] is empty or no token translates to a different
  /// canonical term.
  static String? resolveAlias(String query) {
    final cleaned = query.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return null;

    // Exact whole-string alias match
    final exact = _aliases[cleaned];
    if (exact != null && exact != cleaned) {
      return exact;
    }

    // Multi-word phrase substitutions first
    var working = cleaned;
    for (final entry in _multiWordAliases.entries) {
      working = working.replaceAll(
        RegExp('\\b${RegExp.escape(entry.key)}\\b'),
        entry.value,
      );
    }

    // Per-token translation
    final tokens = working.split(' ');
    var changed = working != cleaned;
    final translated = <String>[];
    for (final token in tokens) {
      final replacement = _aliases[token];
      if (replacement != null && replacement != token) {
        translated.add(replacement);
        changed = true;
      } else {
        translated.add(token);
      }
    }

    if (!changed) return null;
    final result = translated.join(' ').trim();
    return result == cleaned ? null : result;
  }
}

/// Popular Indian staples quick-add chips shown on empty search state.
class IndianStapleChips extends StatelessWidget {
  const IndianStapleChips({
    super.key,
    required this.onStapleSelected,
  });

  final ValueChanged<String> onStapleSelected;

  static const List<String> staples = [
    'Roti',
    'Dal Tadka',
    'Paneer',
    'Basmati Rice',
    'Egg Boiled',
    'Curd / Dahi',
    'Idli',
    'Dosa',
    'Chicken Curry',
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_dining_rounded,
                size: 14,
                color: context.sc.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'POPULAR INDIAN STAPLES',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.sc.textSecondary,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: staples.map((staple) {
              return SiqueBouncy(
                scaleDown: 0.94,
                onTap: () {
                  AppHaptics.lightImpact();
                  onStapleSelected(staple);
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: context.sc.cardSurface,
                    borderRadius: AppRadii.mdBorderRadius,
                    border: Border.all(
                      color: context.sc.cardBorder,
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    staple,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.sc.textPrimary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// Shimmer skeleton loader rendering 4 card placeholders while searching.
class FoodSearchSkeletonList extends StatelessWidget {
  const FoodSearchSkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, __) {
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: context.sc.cardSurface,
            borderRadius: AppRadii.lgBorderRadius,
            border: Border.all(color: context.sc.cardBorder, width: 0.8),
          ),
          child: const Row(
            children: [
              SiqueShimmer(
                width: 44,
                height: 44,
                borderRadius: AppRadii.mdBorderRadius,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SiqueShimmer(
                      width: 140,
                      height: 16,
                      borderRadius: AppRadii.smBorderRadius,
                    ),
                    SizedBox(height: 8),
                    SiqueShimmer(
                      width: 90,
                      height: 12,
                      borderRadius: AppRadii.smBorderRadius,
                    ),
                  ],
                ),
              ),
              SizedBox(width: 12),
              SiqueShimmer(
                width: 50,
                height: 24,
                borderRadius: AppRadii.smBorderRadius,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Floating Dynamic-Island plate review bottom action bar with spring pulse
/// on item-count increments, rolling calorie digits, and vertical swipe-up
/// to expand the staging sheet.
class PlateReviewBar extends StatefulWidget {
  const PlateReviewBar({
    super.key,
    required this.itemCount,
    required this.totalCalories,
    required this.onDone,
    this.onExpand,
    this.buttonLabel = 'Done',
  });

  final int itemCount;
  final int totalCalories;
  final VoidCallback onDone;
  final VoidCallback? onExpand;
  final String buttonLabel;

  @override
  State<PlateReviewBar> createState() => _PlateReviewBarState();
}

class _PlateReviewBarState extends State<PlateReviewBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      lowerBound: 0.94,
      upperBound: 1.08,
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant PlateReviewBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.itemCount > oldWidget.itemCount &&
        !MediaQuery.disableAnimationsOf(context)) {
      _pulseController.value = 1.045;
      _pulseController.animateWith(
        SpringSimulation(
          AppMotion.badgePop,
          _pulseController.value,
          1.0,
          0.0,
          tolerance: AppMotion.springTolerance,
        ),
      );
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final itemCount = widget.itemCount;
    final totalCalories = widget.totalCalories;
    final onExpand = widget.onExpand;
    final onDone = widget.onDone;
    final buttonLabel = widget.buttonLabel;

    return Positioned(
      left: 16,
      right: 16,
      bottom: MediaQuery.paddingOf(context).bottom + 16,
      child: SiqueEntrance(
        duration: AppMotion.normal,
        curve: AppMotion.easeOut,
        offsetY: 20.0,
        child: GestureDetector(
          onVerticalDragEnd: onExpand == null
              ? null
              : (details) {
                  if ((details.primaryVelocity ?? 0) < -180) {
                    AppHaptics.lightImpact();
                    onExpand();
                  }
                },
          child: ScaleTransition(
            scale: _pulseController,
            child: Semantics(
              button: true,
              label:
                  'Review Plate: $itemCount items, $totalCalories calories total',
              child: SiqueFrostedChrome(
                borderRadius: AppRadii.xlBorderRadius,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: InkWell(
                  onTap: onExpand,
                  borderRadius: AppRadii.xlBorderRadius,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: context.sc.cardElevated,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.restaurant_menu_rounded,
                          size: 18,
                          color: context.sc.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SiqueNumberTick(
                              valueKey: itemCount,
                              child: Text(
                                '$itemCount ${itemCount == 1 ? 'item' : 'items'} staged · Tap to edit',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: context.sc.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ),
                            SiqueRollingDigits(
                              text: '$totalCalories kcal total',
                              numericValue: totalCalories.toDouble(),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: context.sc.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SiqueBouncy(
                        scaleDown: 0.94,
                        haptic: SiqueHaptic.none,
                        onTap: onDone,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: context.sc.buttonBackground,
                            borderRadius: AppRadii.lgBorderRadius,
                          ),
                          child: Text(
                            buttonLabel,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: context.sc.buttonText,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
