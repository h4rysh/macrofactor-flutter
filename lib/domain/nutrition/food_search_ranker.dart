import 'package:sique/domain/models/food_models.dart';

/// Ranks food browse and FTS5 search results so everyday Indian staples appear
/// first, canonical dishes beat synthetic size/modifier clones, and broad
/// queries match Indian culinary intent (`coffee` -> Filter Coffee,
/// `tea` -> Masala Chai).
class FoodSearchRanker {
  const FoodSearchRanker._();

  static const List<String> _syntheticCloneTokens = [
    '- small / half serving',
    '- large / double serving',
    '- sugar-free / low-oil version',
    '- festive / extra rich',
    '- standard',
    '· family / double',
    '· half portion',
    '· post-workout macro',
    '· spicy peri-peri',
    '· whole wheat base',
    '· with side salad',
    '· no cheese / light',
    '· low oil / air-fried',
    '· regular serving',
    '· extra protein',
  ];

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

  /// Curated everyday Indian popularity boosts (higher = surfaces earlier on
  /// empty-query browse and breaks ties on search queries).
  static const Map<String, int> _popularityKeywords = {
    'masala chai': 480,
    'filter coffee': 470,
    'steamed white rice': 460,
    'roti': 450,
    'chapati': 450,
    'phulka': 440,
    'boiled egg': 440,
    'whole egg': 435,
    'omelette': 420,
    'idli': 430,
    'masala dosa': 425,
    'plain dosa': 420,
    'dosa': 400,
    'dal tadka': 420,
    'toor dal': 410,
    'chicken breast': 415,
    'chicken curry': 405,
    'paneer bhurji': 400,
    'paneer': 380,
    'curd': 395,
    'dahi': 395,
    'poha': 390,
    'upma': 385,
    'sambar': 380,
    'banana': 390,
    'oats': 385,
    'whey protein': 385,
    'paratha': 375,
    'chicken biryani': 375,
    'biryani': 350,
    'khichdi': 360,
    'rajma': 360,
    'chole': 360,
    'chicken 65': 345,
    'momos': 330,
    'samosa': 330,
    'medu vada': 325,
    'chapathi': 320,
    'milk': 350,
    'apple': 340,
    'almonds': 330,
    'peanut butter': 330,
    'brown bread': 320,
    'whole wheat bread': 325,
  };

  /// Canonical Indian query-intent boosts so broad queries rank the everyday
  /// Indian staple #1 instead of niche/cafe/herbal variants.
  static const Map<String, List<String>> _queryIntentBoosts = {
    'coffee': ['filter coffee', 'south indian kaapi'],
    'tea': ['masala chai', 'chai'],
    'chai': ['masala chai'],
    'dosa': ['plain dosa', 'masala dosa'],
    'rice': ['steamed white rice', 'white rice'],
    'roti': ['wheat roti', 'roti', 'chapati', 'phulka'],
    'chapati': ['chapati', 'roti', 'phulka'],
    'egg': ['boiled egg', 'whole egg'],
    'chicken': ['chicken breast', 'chicken curry'],
    'paneer': ['paneer', 'paneer bhurji'],
    'dal': ['dal tadka', 'toor dal'],
    'momo': ['steamed veg momos', 'steamed chicken momos', 'fried momos'],
    'momos': ['steamed veg momos', 'steamed chicken momos', 'fried momos'],
  };

  /// Curated popularity score for empty-query browsing and tie-breaking.
  static int popularityScore(FoodItem item) {
    final name = item.name.toLowerCase().trim();
    var score = 0;

    for (final entry in _popularityKeywords.entries) {
      if (name.contains(entry.key)) {
        if (entry.value > score) {
          score = entry.value;
        }
      }
    }

    // Penalize synthetic multi-variant clones heavily.
    for (final clone in _syntheticCloneTokens) {
      if (name.contains(clone)) {
        score -= 500;
        break;
      }
    }

    // Shorter, cleaner canonical names win ties.
    score -= name.length;
    return score;
  }

  /// Returns a newly sorted list of [items] ordered by popularity + user log
  /// frequency (for empty queries) or canonical best-match score.
  static List<FoodItem> rank(
    List<FoodItem> items,
    String rawQuery, {
    Map<int, int> frequencyMap = const {},
  }) {
    if (items.length <= 1) return items;
    final q = rawQuery.trim().toLowerCase();
    final ranked = List<FoodItem>.from(items);

    if (q.isEmpty) {
      ranked.sort((a, b) {
        final scoreA = (frequencyMap[a.id] ?? 0) * 200 + popularityScore(a);
        final scoreB = (frequencyMap[b.id] ?? 0) * 200 + popularityScore(b);
        return scoreB.compareTo(scoreA);
      });
      return ranked;
    }

    ranked.sort((a, b) {
      final scoreA = (frequencyMap[a.id] ?? 0) * 60 + canonicalScore(a, q);
      final scoreB = (frequencyMap[b.id] ?? 0) * 60 + canonicalScore(b, q);
      return scoreB.compareTo(scoreA);
    });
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

    final intentBoosts = _queryIntentBoosts[q];
    if (intentBoosts != null) {
      for (var i = 0; i < intentBoosts.length; i++) {
        if (name.contains(intentBoosts[i])) {
          score += 650 - (i * 80);
          break;
        }
      }
    }

    for (final kw in _variantKeywords) {
      if (name.contains(kw) && !q.contains(kw)) {
        score -= 120;
      }
    }

    for (final clone in _syntheticCloneTokens) {
      if (name.contains(clone)) {
        score -= 500;
        break;
      }
    }

    // Small popularity tie-breaker so canonical everyday dishes win.
    final pop = popularityScore(item);
    score += (pop / 8).round();
    return score;
  }
}
