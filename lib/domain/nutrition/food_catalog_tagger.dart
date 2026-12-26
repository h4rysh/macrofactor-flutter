import 'package:meta/meta.dart';

/// Deterministic diet, allergen, and single-ingredient classification result
/// for a food catalog entry.
@immutable
class FoodTagResult {
  const FoodTagResult({
    this.dietTags,
    this.allergenTags,
    required this.tagsVerified,
    required this.isSingleIngredient,
  });

  /// Pipe-delimited canonical diet tags (e.g. `|vegan|vegetarian|`,
  /// `|vegetarian|dairy|`, `|egg|`, `|fish|`, `|meat|`), or `null` when
  /// [tagsVerified] is `0`.
  final String? dietTags;

  /// Pipe-delimited canonical allergen tags (`|dairy|`, `|gluten|`, `|nuts|`,
  /// `|shellfish|`, `|soy|`), `''` when verified allergen-free, or `null` when
  /// [tagsVerified] is `0`.
  final String? allergenTags;

  /// `1` when the catalog entry was classified with high confidence; `0` when
  /// ambiguous/composite and left unknown (`null` tags).
  final int tagsVerified;

  /// `1` when the catalog entry is a verified single-ingredient whole food
  /// eligible for `food_gap` challenge prescriptions.
  final int isSingleIngredient;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FoodTagResult &&
          runtimeType == other.runtimeType &&
          dietTags == other.dietTags &&
          allergenTags == other.allergenTags &&
          tagsVerified == other.tagsVerified &&
          isSingleIngredient == other.isSingleIngredient;

  @override
  int get hashCode =>
      Object.hash(dietTags, allergenTags, tagsVerified, isSingleIngredient);

  @override
  String toString() =>
      'FoodTagResult(dietTags: $dietTags, allergenTags: $allergenTags, '
      'tagsVerified: $tagsVerified, isSingleIngredient: $isSingleIngredient)';
}

/// Whole-word, false-friend-safe classifier and compatibility evaluator for the
/// food catalog.
class FoodCatalogTagger {
  const FoodCatalogTagger._();

  static const Set<String> _authoritativeSources = {
    'ICMR-NIN IFCT 2017',
    'ICMR_NIN_USDA',
  };

  static const Set<String> _wholeFoodWhitelistCategories = {
    'fruits & produce',
    'vegetables',
    'dals & lentils',
    'raw staples & legumes',
    'millets & grains',
    'nuts & seeds',
    'dairy & eggs',
    'seafood & fish',
    'fish & seafood',
    'seafood',
    'dairy & beverages',
    'meat & poultry',
    'rice & grains',
  };

  static const Set<String> _ambiguousCategories = {
    'qsr & dining',
    'street food',
    'street food & snacks',
    'snacks',
    'sweets & desserts',
    'global bowls',
    'chutneys & condiments',
    'dips & spreads',
    'breakfast',
    'sports nutrition',
    'dairy & protein',
  };

  static final RegExp _syntheticExcludedUsdaSuffix = RegExp(
    r'\((roasted / grilled|steamed / boiled|chopped / diced|'
    r'large / double portion|soaked / sprouted|smoothie / blend base|'
    r'dry roasted \(unsalted\)|salted / seasoned|organic / local cultivar|'
    r'high-yield strain / trim|snack pack|breakfast bowl addition)\)\s*$',
  );

  static final RegExp _compositeKeywords = RegExp(
    r'\b(poha|kurma|korma|biryani|pulao|pulav|naan|paratha|parotta|kulcha|'
    r'puri|poori|bhatura|bhature|roti|chapati|phulka|bhakri|thepla|dosa|idli|'
    r'uttapam|vada|upma|khichdi|pongal|halwa|ladoo|laddu|kheer|payasam|'
    r'rasmalai|gulab\s+jamun|jalebi|kalakand|sandesh|barfi|katli|samosa|'
    r'kachori|pakora|chaat|bhel|pani\s+puri|sev\s+puri|dahi\s+puri|'
    r'vada\s+pav|pav\s+bhaji|dabeli|litti|raita|chutney|pickle|achar|podi|'
    r'curry|masala|makhani|kadai|shahi|kofta|tadka|dal\s+fry|bhurji|tikka|'
    r'kebab|gravy|stew|bowl|toast|burrito|poke|salad|shake|smoothie|latte|'
    r'pudding|sabzi|bharta|poriyal|thoran|avial|kootu|kadhi|handvo|dhokla|'
    r'khandvi|patra|thalipeeth|chilla|cheela|pesarattu|adai|appam|puttu|'
    r'idiyappam|paniyaram|sevai|dalia|makhana|sattu|murukku|chakli|misal|'
    r'cake|cakes|pizza|burger|sandwich|stir\s+fry|dum|saagwala|chettinad|'
    r'sukka|methi\s+malai|ghee\s+roast|sweet\s+lassi|mango\s+lassi|'
    r'masala\s+chaas|filter\s+coffee|cold\s+coffee|masala\s+chai|'
    r'golden\s+milk)\b',
  );

  static final RegExp _ambiguousModifierKeywords = RegExp(
    r'\b(restaurant|dhaba|festive|extra\s+rich|extra\s+ghee|high-protein|'
    r'stuffed|enriched|twist|variant|add-on|style|mix\s+vegetable|mixed|'
    r'ghee\s+tadka|butter\s+masala|chaap|omelette|omelet)\b',
  );

  static final RegExp _negatedEggRx = RegExp(
    r'\b(eggless|egg-free|egg\s+free|no\s+eggs?|without\s+eggs?)\b',
  );
  static final RegExp _negatedDairyRx = RegExp(
    r'\b(dairy-free|dairy\s+free|non-dairy|nondairy|no\s+dairy|without\s+dairy|'
    r'no\s+cheese|cheese-free|without\s+cheese|vegan\s+'
    r'(?:cheese|butter|ghee|milk|yogurt|curd|paneer|cream))\b',
  );
  static final RegExp _negatedGlutenRx = RegExp(
    r'\b(gluten-free|gluten\s+free|no\s+gluten|without\s+gluten)\b',
  );
  static final RegExp _negatedSoyRx = RegExp(
    r'\b(soy-free|soy\s+free|soya-free|soya\s+free|no\s+soy|without\s+soy)\b',
  );
  static final RegExp _negatedNutsRx = RegExp(
    r'\b(nut-free|nut\s+free|peanut-free|peanut\s+free|no\s+nuts|without\s+nuts)\b',
  );

  static final RegExp _plantMilkRx = RegExp(
    r'\b(almond|soy|soya|oat|oats|coconut|rice|cashew|hemp|pea|hazelnut|'
    r'pistachio|walnut|plant|nariyal|badam|kaju)\s+(?:milk|doodh)\b',
  );
  static final RegExp _plantButterRx = RegExp(
    r'\b(peanut|almond|cashew|walnut|pistachio|hazelnut|macadamia|pecan|'
    r'sunflower|sesame|tahini|soy|nut|seed|coconut|cocoa|shea|apple|pumpkin|'
    r'vegan)\s+butter\b',
  );
  static final RegExp _plantMeatRx = RegExp(
    r'\b(soya|soy|veg|vegan|mock|plant|plant-based)\s+'
    r'(meat|duck|chicken|keema|chaap)\b',
  );

  static final RegExp _meatRx = RegExp(
    r'\b(chicken|mutton|lamb|goat|beef|pork|turkey|duck|bacon|ham|sausage|'
    r'meat|keema|pepperoni)\b',
  );
  static final RegExp _fishRx = RegExp(
    r'\b(fish|salmon|rohu|katla|pomfret|tuna|surmai|kingfish|king\s+fish|'
    r'sardine|mackerel|bangda|mathi|tarli|ayila|prawn|prawns|shrimp|crab|'
    r'lobster|clam|clams|mussel|mussels|oyster|oysters|scallop|scallops|'
    r'squid|calamari|seafood|anchovy|hilsa|bhetki)\b',
  );
  static final RegExp _shellfishRx = RegExp(
    r'\b(prawn|prawns|shrimp|crab|lobster|clam|clams|mussel|mussels|oyster|'
    r'oysters|scallop|scallops|squid|calamari|shellfish|crustacean)\b',
  );
  static final RegExp _eggRx = RegExp(r'\b(egg|eggs|omelette|omelet|anda)\b');
  static final RegExp _dairyRx = RegExp(
    r'\b(milk|curd|dahi|yogurt|yoghurt|paneer|cheese|butter|ghee|makhan|'
    r'makkhan|cream|malai|lassi|chaas|buttermilk|whey|casein|skyr|chakka|'
    r'chhena|khoya|mawa|kheer|payasam|rabri|shrikhand|raita|tzatziki|'
    r'halloumi|latte|cappuccino|kaapi|doodh|ice\s+cream|kulfi)\b',
  );
  static final RegExp _glutenRx = RegExp(
    r'\b(wheat|atta|maida|gluten|barley|rye|semolina|rava|suji|sooji|dalia|'
    r'daliya|couscous|seitan|naan|roti|chapati|phulka|paratha|parotta|kulcha|'
    r'puri|poori|bhatura|bhature|bread|toast|sourdough|bun|burger|pizza|pasta|'
    r'noodle|noodles|vermicelli|sevai|pita|pav|croissant|muffin|cake|cakes|'
    r'biscuit|cookie|cracker)\b',
  );
  static final RegExp _nutsRx = RegExp(
    r'\b(almond|almonds|badam|walnut|walnuts|akhrot|cashew|cashews|kaju|'
    r'pistachio|pistachios|pista|peanut|peanuts|groundnut|groundnuts|'
    r'mungfali|moongfali|hazelnut|hazelnuts|pecan|pecans|macadamia|'
    r'brazil\s+nut|pine\s+nut|tree\s+nut|tree\s+nuts|mixed\s+nuts|nuts)\b',
  );
  static final RegExp _soyRx = RegExp(
    r'\b(soy|soya|soybean|soybeans|tofu|tempeh|edamame|miso|natto)\b',
  );

  /// Classifies a catalog food entry deterministically.
  ///
  /// Ambiguous or composite entries without authoritative specification receive
  /// `tagsVerified = 0` and `null` tags rather than guessing.
  static FoodTagResult classify({
    required String name,
    String aliases = '',
    required String category,
    required String source,
  }) {
    final normName = name.trim().toLowerCase();
    final normAliases = aliases.trim().toLowerCase();
    final normCat = category.trim().toLowerCase();
    final normSource = source.trim();
    final combined = '$normName $normAliases'.trim();

    final negatedEgg = _negatedEggRx.hasMatch(combined);
    final negatedDairy = _negatedDairyRx.hasMatch(combined);
    final negatedGluten = _negatedGlutenRx.hasMatch(combined);
    final negatedSoy = _negatedSoyRx.hasMatch(combined);
    final negatedNuts = _negatedNutsRx.hasMatch(combined);

    final sanitized = _sanitizeFalseFriends(combined);

    final isSingleIngredient = _computeIsSingleIngredient(
      normName: normName,
      normCat: normCat,
      normSource: normSource,
    );

    final isConfident = _computeIsConfident(
      normName: normName,
      normCat: normCat,
      normSource: normSource,
      isSingleIngredient: isSingleIngredient == 1,
    );

    if (!isConfident) {
      return FoodTagResult(
        dietTags: null,
        allergenTags: null,
        tagsVerified: 0,
        isSingleIngredient: isSingleIngredient,
      );
    }

    final isSeafoodCat =
        normCat == 'seafood & fish' ||
        normCat == 'fish & seafood' ||
        normCat == 'seafood';

    final hasMeat = _meatRx.hasMatch(sanitized);
    final hasFish = isSeafoodCat || _fishRx.hasMatch(sanitized);
    final hasEgg = !negatedEgg && _eggRx.hasMatch(sanitized);
    final hasDairy = !negatedDairy && _dairyRx.hasMatch(sanitized);

    final dietTokens = <String>[];
    if (hasMeat || hasFish || hasEgg) {
      if (hasMeat) dietTokens.add('meat');
      if (hasFish) dietTokens.add('fish');
      if (hasEgg) dietTokens.add('egg');
      if (hasDairy) dietTokens.add('dairy');
    } else if (hasDairy) {
      dietTokens.addAll(['vegetarian', 'dairy']);
    } else {
      dietTokens.addAll(['vegan', 'vegetarian']);
    }

    final allergens = <String>[];
    if (hasDairy) allergens.add('dairy');
    if (!negatedGluten && _glutenRx.hasMatch(sanitized)) {
      allergens.add('gluten');
    }
    if (!negatedNuts && _nutsRx.hasMatch(sanitized)) {
      allergens.add('nuts');
    }
    if (_shellfishRx.hasMatch(sanitized)) {
      allergens.add('shellfish');
    }
    if (!negatedSoy && _soyRx.hasMatch(sanitized)) {
      allergens.add('soy');
    }

    return FoodTagResult(
      dietTags: '|${dietTokens.join('|')}|',
      allergenTags: allergens.isEmpty ? '' : '|${allergens.join('|')}|',
      tagsVerified: 1,
      isSingleIngredient: isSingleIngredient,
    );
  }

  /// Evaluates whether a food with the given catalog tags is compatible with
  /// [dietType] and [userAllergies].
  ///
  /// Unknown/unverified foods (`tagsVerified != 1` or `null` tags) are treated
  /// as INCOMPATIBLE whenever [userAllergies] is non-empty OR [dietType] is a
  /// strict diet (`vegan`, `pure_veg`, `eggetarian`).
  static bool isCompatible({
    String? dietTags,
    String? allergenTags,
    required int tagsVerified,
    required String dietType,
    required Set<String> userAllergies,
  }) {
    final normalizedDiet = dietType.trim().toLowerCase();
    final normalizedAllergies = userAllergies
        .map((a) => a.trim().toLowerCase())
        .where((a) => a.isNotEmpty)
        .toSet();

    if (normalizedAllergies.isNotEmpty) {
      if (tagsVerified != 1 || allergenTags == null) {
        return false;
      }
      for (final allergy in normalizedAllergies) {
        if (allergenTags.contains('|$allergy|')) {
          return false;
        }
      }
    }

    switch (normalizedDiet) {
      case 'vegan':
        if (tagsVerified != 1 || dietTags == null) return false;
        return dietTags.contains('|vegan|') &&
            !dietTags.contains('|egg|') &&
            !dietTags.contains('|dairy|') &&
            !dietTags.contains('|fish|') &&
            !dietTags.contains('|meat|');
      case 'pure_veg':
        if (tagsVerified != 1 || dietTags == null) return false;
        return dietTags.contains('|vegetarian|') &&
            !dietTags.contains('|egg|') &&
            !dietTags.contains('|fish|') &&
            !dietTags.contains('|meat|');
      case 'eggetarian':
        if (tagsVerified != 1 || dietTags == null) return false;
        return (dietTags.contains('|vegetarian|') ||
                dietTags.contains('|egg|')) &&
            !dietTags.contains('|fish|') &&
            !dietTags.contains('|meat|');
      case 'non_veg':
      case 'standard':
      default:
        return true;
    }
  }

  static String _sanitizeFalseFriends(String input) {
    var s = input;
    s = s.replaceAll(RegExp(r'\begg-?plants?\b'), 'aubergine');
    s = s.replaceAll(RegExp(r'\begg\s*fruit\b'), 'canistel');
    s = s.replaceAll(_negatedEggRx, 'egg_free_marker');
    s = s.replaceAll(_negatedDairyRx, 'dairy_free_marker');
    s = s.replaceAll(_negatedGlutenRx, 'gluten_free_marker');
    s = s.replaceAll(_negatedSoyRx, 'soy_free_marker');
    s = s.replaceAll(_negatedNutsRx, 'nut_free_marker');
    s = s.replaceAll(RegExp(r'\bbutter\s*fruit\b'), 'avocado');
    s = s.replaceAll(RegExp(r'\bbutternut\b'), 'winter_squash');
    s = s.replaceAll(
      RegExp(r'\b(tender\s+)?coconut\s+meat\s*/\s*malai\b'),
      'coconut_flesh',
    );
    s = s.replaceAll(RegExp(r'\bcoconut\s+meat\b'), 'coconut_flesh');
    s = s.replaceAll(RegExp(r'\b(coconut|nariyal)\s+malai\b'), 'coconut_flesh');
    s = s.replaceAll(RegExp(r'\bcoconut\s+cream\b'), 'coconut_extract');
    s = s.replaceAll(RegExp(r'\bcoconut\s+water\b'), 'coconut_beverage');
    s = s.replaceAll(
      RegExp(
        r'\b(steamed\s+fermented\s+rice|steamed\s+rice\s*&\s*urad|'
        r'rice\s*&\s*urad|steamed\s+rice|rice|besan|lentil|coriander|'
        r'cilantro|fish|crab)\s+cakes?\b',
      ),
      'savory_patty',
    );
    s = s.replaceAllMapped(_plantMilkRx, (m) => '${m.group(1)} plant_beverage');
    s = s.replaceAllMapped(_plantButterRx, (m) => '${m.group(1)} plant_spread');
    s = s.replaceAllMapped(
      _plantMeatRx,
      (m) => '${m.group(1)} plant_protein_marker',
    );
    s = s.replaceAll(RegExp(r'\bbuckwheat\b'), 'kuttu_pseudocereal');
    return s;
  }

  static int _computeIsSingleIngredient({
    required String normName,
    required String normCat,
    required String normSource,
  }) {
    if (!_authoritativeSources.contains(normSource)) {
      return 0;
    }

    if (normSource == 'ICMR_NIN_USDA' &&
        _syntheticExcludedUsdaSuffix.hasMatch(normName)) {
      return 0;
    }

    if (_compositeKeywords.hasMatch(normName) ||
        _ambiguousModifierKeywords.hasMatch(normName)) {
      return 0;
    }

    // Explicit exemption for plain tofu / tempeh even when cataloged under
    // Vegetarian Curries.
    if (normCat == 'vegetarian curries') {
      final isPlainSoyProtein =
          (normName.startsWith('tofu (firm plain)') ||
              normName.startsWith('tempeh (fermented soy)') ||
              normName == 'tofu' ||
              normName == 'tempeh') &&
          !normName.contains('bhurji') &&
          !normName.contains('palak') &&
          !normName.contains('matar');
      return isPlainSoyProtein ? 1 : 0;
    }

    if (!_wholeFoodWhitelistCategories.contains(normCat)) {
      return 0;
    }

    if (normCat == 'dairy & beverages') {
      // Exclude clarified/extracted fats & sweetened/spiced beverages.
      if (RegExp(
        r'\b(ghee|butter|lassi|chaas|buttermilk|coffee|chai|tea|shikanji|'
        r'nimbu|whey|casein|sweet|masala)\b',
      ).hasMatch(normName)) {
        return 0;
      }
    }

    if (normCat == 'meat & poultry') {
      final isPlainCutOrEgg =
          normName.contains('chicken breast') ||
          normName.contains('chicken thigh') ||
          normName.contains('chicken keema') ||
          normName.contains('boiled egg') ||
          normName.contains('egg white');
      if (!isPlainCutOrEgg) {
        return 0;
      }
    }

    if (normCat == 'rice & grains') {
      final isPlainCookedGrain =
          normName.contains('cooked white rice') ||
          normName.contains('cooked brown rice');
      if (!isPlainCookedGrain) {
        return 0;
      }
    }

    return 1;
  }

  static bool _computeIsConfident({
    required String normName,
    required String normCat,
    required String normSource,
    required bool isSingleIngredient,
  }) {
    if (_authoritativeSources.contains(normSource)) {
      return true;
    }

    if (isSingleIngredient) {
      return true;
    }

    if (normSource == 'COOKED_GLOBAL') {
      return false;
    }

    if (_ambiguousCategories.contains(normCat)) {
      return false;
    }

    if (normCat == 'traditional snacks & specialties') {
      return normName.startsWith('black tea') ||
          normName.startsWith('green tea') ||
          normName.startsWith('roasted chana');
    }

    if (_ambiguousModifierKeywords.hasMatch(normName)) {
      return false;
    }

    if (_isExplicitUnambiguousCookedItem(normName, normCat)) {
      return true;
    }

    if (_compositeKeywords.hasMatch(normName)) {
      return false;
    }

    if (normCat == 'dairy & beverages' || normCat == 'dairy') {
      return true;
    }

    if (normCat == 'dals & lentils') {
      return normName.contains('boiled') && !normName.contains('curry');
    }

    return false;
  }

  static bool _isExplicitUnambiguousCookedItem(
    String normName,
    String normCat,
  ) {
    if (normName.contains('butter / ghee')) {
      return false;
    }

    if (normCat == 'dairy & beverages' || normCat == 'dairy') {
      return normName.startsWith('greek yogurt') ||
          normName.startsWith('hung curd') ||
          normName.startsWith('low fat paneer') ||
          normName.startsWith('whey protein') ||
          normName.startsWith('chaas') ||
          normName.startsWith('masala chaas') ||
          normName.startsWith('sweet lassi') ||
          normName.startsWith('mango lassi') ||
          normName.startsWith('filter coffee') ||
          normName.startsWith('cold coffee') ||
          normName.startsWith('masala chai') ||
          normName.startsWith('turmeric golden milk') ||
          normName.startsWith('fresh coconut water') ||
          normName.startsWith('nimbu pani');
    }

    if (normCat == 'rice & grains') {
      if (normName.contains('with butter') ||
          normName.contains('ghee') ||
          normName.contains('overnight') ||
          normName.contains('masala')) {
        return false;
      }
      return normName.startsWith('steamed basmati rice') ||
          normName.startsWith('sona masoori white rice') ||
          normName.startsWith('brown rice (cooked)') ||
          normName.startsWith('cooked quinoa') ||
          normName.startsWith('cooked millet') ||
          normName.startsWith('rolled oats (cooked with water)');
    }

    if (normCat == 'breads & flatbreads') {
      if (normName.contains('naan') ||
          normName.contains('paratha') ||
          normName.contains('parotta') ||
          normName.contains('kulcha') ||
          normName.contains('puri') ||
          normName.contains('poori') ||
          normName.contains('bhatura') ||
          normName.contains('with butter')) {
        return false;
      }
      return normName.startsWith('whole wheat phulka') ||
          normName.startsWith('tandoori roti (whole wheat)') ||
          normName.startsWith('tandoori butter roti') ||
          normName.startsWith('ghee roti');
    }

    if (normCat == 'south indian breakfast') {
      return normName == 'plain idli (steamed rice & urad cake)' ||
          normName == 'plain dosa (sada dosa)' ||
          normName == 'ghee roast dosa';
    }

    return false;
  }
}
