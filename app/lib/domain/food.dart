class FoodItem {
  FoodItem({
    required this.name,
    required this.portionText,
    required this.grams,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.confidence,
  });

  String name;
  String portionText;
  int grams;
  int kcal;
  int proteinG;
  int carbsG;
  int fatG;

  /// 0–1 from the model; null for items added by hand.
  double? confidence;

  Map<String, Object?> toMap() => {
        'name': name,
        'portionText': portionText,
        'grams': grams,
        'kcal': kcal,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
        if (confidence != null) 'confidence': confidence,
      };

  factory FoodItem.fromMap(Map<String, Object?> m) => FoodItem(
        name: m['name'] as String,
        portionText: m['portionText'] as String? ?? '',
        grams: (m['grams'] as num).round(),
        kcal: (m['kcal'] as num).round(),
        proteinG: (m['proteinG'] as num).round(),
        carbsG: (m['carbsG'] as num).round(),
        fatG: (m['fatG'] as num).round(),
        confidence: (m['confidence'] as num?)?.toDouble(),
      );
}

class Totals {
  const Totals({this.kcal = 0, this.proteinG = 0, this.carbsG = 0, this.fatG = 0, this.grams = 0});
  final int kcal, proteinG, carbsG, fatG, grams;

  Totals operator +(FoodItem i) => Totals(
      kcal: kcal + i.kcal,
      proteinG: proteinG + i.proteinG,
      carbsG: carbsG + i.carbsG,
      fatG: fatG + i.fatG,
      grams: grams + i.grams);

  Map<String, int> toMap() => {'kcal': kcal, 'proteinG': proteinG, 'carbsG': carbsG, 'fatG': fatG, 'grams': grams};
}

class MealEntry {
  MealEntry({
    required this.id,
    required this.date,
    required this.meal,
    required this.source,
    required this.items,
    required this.createdAtMs,
  });

  String id;

  /// Local yyyy-mm-dd.
  String date;

  /// breakfast | lunch | snacks | dinner
  String meal;

  /// photo | text | recent | manual
  String source;
  List<FoodItem> items;
  int createdAtMs;

  Totals get totals => items.fold(const Totals(), (t, i) => t + i);

  Map<String, Object?> toMap() => {
        'date': date,
        'meal': meal,
        'source': source,
        'items': [for (final i in items) i.toMap()],
        'createdAt': createdAtMs,
        'totals': totals.toMap(),
      };

  factory MealEntry.fromMap(String id, Map<String, Object?> m) => MealEntry(
        id: id,
        date: m['date'] as String,
        meal: m['meal'] as String,
        source: m['source'] as String,
        items: [for (final i in m['items'] as List) FoodItem.fromMap(Map<String, Object?>.from(i as Map))],
        createdAtMs: (m['createdAt'] as num).toInt(),
      );
}

FoodItem scaleItem(FoodItem i, double factor) => FoodItem(
      name: i.name,
      portionText: i.portionText,
      grams: (i.grams * factor).round(),
      kcal: (i.kcal * factor).round(),
      proteinG: (i.proteinG * factor).round(),
      carbsG: (i.carbsG * factor).round(),
      fatG: (i.fatG * factor).round(),
      confidence: i.confidence,
    );

/// breakfast < 11:00 ≤ lunch < 16:00 ≤ snacks < 19:00 ≤ dinner, in local time.
String mealForTime(DateTime local) {
  final h = local.hour;
  if (h < 11) return 'breakfast';
  if (h < 16) return 'lunch';
  if (h < 19) return 'snacks';
  return 'dinner';
}
