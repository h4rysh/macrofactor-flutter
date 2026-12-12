/// SQL predicate and LIKE-escaping helpers for filtered food search in `FoodDao`.
class FoodSearchFilterSql {
  const FoodSearchFilterSql._();

  static String escapeLikeToken(String raw) =>
      raw.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

  static String buildFilterPredicate(String filterKey, String tableAlias) {
    final col = tableAlias.isEmpty ? '' : '$tableAlias.';
    switch (filterKey) {
      case 'southIndian':
        return "LOWER(${col}region) LIKE '%south%'";
      case 'northIndian':
        return "LOWER(${col}region) LIKE '%north%'";
      case 'streetFood':
        return "(LOWER(${col}region) LIKE '%street%' OR LOWER(${col}category) LIKE '%street%')";
      case 'indoChinese':
        return "(LOWER(${col}region) LIKE '%indo-chinese%' OR LOWER(${col}category) LIKE '%indo-chinese%')";
      case 'highProtein':
        return '${col}protein >= 12.0';
      case 'vegetarian':
        return '''
          LOWER(${col}category) NOT LIKE '%meat%'
          AND LOWER(${col}category) NOT LIKE '%poultry%'
          AND LOWER(${col}category) NOT LIKE '%fish%'
          AND LOWER(${col}category) NOT LIKE '%seafood%'
          AND LOWER(${col}category) NOT LIKE '%egg%'
          AND LOWER(${col}name) NOT LIKE '%chicken%'
          AND LOWER(${col}name) NOT LIKE '%mutton%'
          AND LOWER(${col}name) NOT LIKE '%fish%'
          AND LOWER(${col}name) NOT LIKE '%prawn%'
          AND LOWER(${col}name) NOT LIKE '%shrimp%'
          AND LOWER(${col}name) NOT LIKE '%crab%'
          AND LOWER(${col}name) NOT LIKE '%beef%'
          AND LOWER(${col}name) NOT LIKE '%pork%'
          AND LOWER(${col}name) NOT LIKE '%lamb%'
          AND LOWER(${col}name) NOT LIKE '%turkey%'
          AND LOWER(${col}name) NOT LIKE '%keema%'
          AND LOWER(${col}name) NOT LIKE '%tuna%'
          AND LOWER(${col}name) NOT LIKE '%salmon%'
          AND (
            LOWER(${col}name) NOT LIKE '%egg%'
            OR LOWER(${col}name) LIKE '%eggplant%'
            OR LOWER(${col}name) LIKE '%eggless%'
          )
        ''';
      default:
        return '1 = 1';
    }
  }
}
