import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/data/repo.dart';
import 'package:platewise/domain/body.dart';
import 'package:platewise/domain/food.dart';
import 'package:platewise/ui/kit/tokens.dart';
import 'package:platewise/ui/progress/progress_screen.dart';

import 'support/fakes.dart';

String _d(int i) => '2026-12-${(i + 1).toString().padLeft(2, '0')}';

void main() {
  for (final (name, dark, scale) in [('light', false, 1.0), ('dark', true, 1.0), ('light_200', false, 2.0)]) {
    testWidgets('Progress golden $name', (t) async {
      final db = FakeFirebaseFirestore();
      final repo = PlateWiseRepo(db);
      await repo.saveProfile(
          'u1',
          Profile(sex: Sex.male, birthYear: 1996, heightCm: 175, weightG: 82000, goalWeightG: 76000,
              activity: Activity.moderate, ratePerWeekG: 500));
      for (var i = 0; i <= 13; i++) {
        await db.doc('users/u1/weights/${_d(i)}').set({'grams': 82000 - 430 * i + (i.isEven ? 150 : -100)});
        repo.addEntry(
            'u1',
            MealEntry(id: '', date: _d(i), meal: 'lunch', source: 'manual', createdAtMs: i, items: [
              FoodItem(name: 'Meal', portionText: '1', grams: 100, kcal: 1500 + i * 60, proteinG: 70 + i, carbsG: 30, fatG: 8, confidence: null)
            ]));
      }
      t.view.physicalSize = const Size(1080, 2600);
      t.view.devicePixelRatio = 2.5;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
        overrides: overrides(db, FakeReader(), today: _d(13)),
        child: MaterialApp(
          theme: pwTheme(dark ? Brightness.dark : Brightness.light),
          builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
          home: const ProgressScreen(),
        ),
      ));
      await settleReal(t);
      await expectLater(find.byType(ProgressScreen), matchesGoldenFile('goldens/progress_$name.png'));
    });
  }
}
