import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/data/repo.dart';
import 'package:platewise/domain/body.dart';
import 'package:platewise/domain/food.dart';
import 'package:platewise/ui/kit/tokens.dart';
import 'package:platewise/ui/today/today_screen.dart';

import 'support/fakes.dart';

FoodItem _i(String n, int kcal, int p) =>
    FoodItem(name: n, portionText: '1 bowl', grams: 100, kcal: kcal, proteinG: p, carbsG: 30, fatG: 8, confidence: null);

void main() {
  for (final (name, dark, scale) in [('light', false, 1.0), ('dark', true, 1.0), ('light_200', false, 2.0)]) {
    testWidgets('Today golden $name', (t) async {
      final db = FakeFirebaseFirestore();
      final repo = PlateWiseRepo(db);
      await repo.saveProfile(
          'u1',
          Profile(sex: Sex.male, birthYear: 1996, heightCm: 175, weightG: 80000, goalWeightG: 75000,
              activity: Activity.moderate, ratePerWeekG: 500));
      repo.addEntry('u1', MealEntry(id: '', date: '2026-12-01', meal: 'breakfast', source: 'manual', items: [_i('Oats with banana', 320, 12)], createdAtMs: 1));
      repo.addEntry('u1', MealEntry(id: '', date: '2026-12-01', meal: 'lunch', source: 'manual', items: [_i('Dal, rice and salad', 630, 24)], createdAtMs: 2));
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.5;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
        overrides: overrides(db, FakeReader()),
        child: MaterialApp(
          theme: pwTheme(dark ? Brightness.dark : Brightness.light),
          builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
          home: const TodayScreen(),
        ),
      ));
      await settleReal(t);
      await expectLater(find.byType(TodayScreen), matchesGoldenFile('goldens/today_$name.png'));
    });
  }
}
