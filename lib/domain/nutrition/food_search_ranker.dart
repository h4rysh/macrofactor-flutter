import 'package:sique/domain/models/food_models.dart';

/// Ranks FTS5 search results so canonical plain staples appear before
/// size/restaurant/combo variants.
class FoodSearchRanker {
  const FoodSearchRanker._();

  static const List<String> _variantKeywords = [
    'regular serving',
    'large',
    'small',
    'mini',
    'extra',
    'restaurant',
    'combo',
    'stuffed',
    'cheese',
    'butter',
    'ghee',
    'dum',
  ];

  /// Returns a newly sorted list of [items] ordered by canonical match score
  /// for [rawQuery].
  static List<FoodItem> rank(List<FoodItem> items, String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty || items.length <= 1) return items;

    final ranked = List<FoodItem>.from(items);
    ranked.sort((a, b) => canonicalScore(b, q).compareTo(canonicalScore(a, q)));
    return ranked;
  }

  /// Computes a deterministic relevance score for [item] against lowercase [q].
  static int canonicalScore(FoodItem item, String q) {
    final name = item.name.toLowerCase().trim();
    var score = 0;
    if (name == q) {
      score += 1000;
    } else if (name.startsWith('$q ') || name.startsWith('$q/')) {
      score += 500;
    } else if (name.startsWith(q)) {
      score += 350;
    } else if (name.contains(q)) {
      score += 150;
    }

    for (final kw in _variantKeywords) {
      if (name.contains(kw) && !q.contains(kw)) {
        score -= 120;
      }
    }

    // Shorter, cleaner canonical names win ties.
    score -= name.length;
    return score;
  }
}
