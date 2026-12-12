/// Canonical food classification token sets used by nutrition and coaching
/// aggregators to classify oil modifiers and produce servings.
class FoodClassificationTokens {
  const FoodClassificationTokens._();

  static const Set<String> zeroAddedOilNames = {'lowoil', 'standard', 'none'};

  static const Set<String> homestyleOilNames = {
    'lowoil',
    'standard',
    'none',
    'halftsp',
    'onetsp',
    'light',
  };

  static const List<String> produceTokens = [
    'apple',
    'banana',
    'orange',
    'spinach',
    'palak',
    'broccoli',
    'guava',
    'papaya',
    'mango',
    'tomato',
    'cucumber',
    'bhindi',
    'lauki',
    'sabzi',
    'fruit',
    'vegetable',
  ];

  static const Set<String> produceCategories = {
    'fruits & produce',
    'vegetables',
  };

  static bool isZeroAddedOil(String oilModifierLower) =>
      zeroAddedOilNames.contains(oilModifierLower);

  static bool isHomestyleOil(String oilModifierLower) =>
      homestyleOilNames.contains(oilModifierLower);

  static bool isProduce({String? category, required String lowerFoodName}) {
    if (category != null) {
      return produceCategories.contains(category.trim().toLowerCase());
    }
    return produceTokens.any(lowerFoodName.contains);
  }
}
