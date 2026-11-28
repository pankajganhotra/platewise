import 'package:flutter_test/flutter_test.dart';
import 'package:platewise/domain/food.dart';

FoodItem roti() => FoodItem(name: 'roti', portionText: '2 pieces', grams: 80, kcal: 240, proteinG: 8, carbsG: 44, fatG: 5);

void main() {
  test('½× scales kcal and macros, rounding each', () {
    final h = scaleItem(roti(), 0.5);
    expect(h.kcal, 120);
    expect(h.grams, 40);
    expect(h.proteinG, 4);
    expect(h.carbsG, 22);
    expect(h.fatG, 3); // 2.5 rounds up
    expect(h.name, 'roti');
  });

  test('meal from local time', () {
    expect(mealForTime(DateTime(2026, 12, 1, 10, 59)), 'breakfast');
    expect(mealForTime(DateTime(2026, 12, 1, 11)), 'lunch');
    expect(mealForTime(DateTime(2026, 12, 1, 16)), 'snacks');
    expect(mealForTime(DateTime(2026, 12, 1, 19)), 'dinner');
    expect(mealForTime(DateTime(2026, 12, 1, 23, 50)), 'dinner');
    expect(mealForTime(DateTime(2026, 12, 2, 0, 10)), 'breakfast');
  });

  test('entry totals and map round trip', () {
    final e = MealEntry(id: 'a', date: '2026-12-01', meal: 'lunch', source: 'photo', items: [roti(), roti()], createdAtMs: 1);
    expect(e.totals.kcal, 480);
    expect(e.totals.proteinG, 16);
    final back = MealEntry.fromMap('a', e.toMap());
    expect(back.toMap(), e.toMap());
    expect(e.toMap()['totals'], {'kcal': 480, 'proteinG': 16, 'carbsG': 88, 'fatG': 10, 'grams': 160});
  });
}
