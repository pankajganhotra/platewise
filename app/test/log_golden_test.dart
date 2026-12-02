import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/data/repo.dart';
import 'package:platewise/domain/food.dart';
import 'package:platewise/ui/kit/tokens.dart';
import 'package:platewise/ui/log/log_screen.dart';

import 'support/fakes.dart';

FoodItem _i(String n, int kcal, {double? confidence}) =>
    FoodItem(name: n, portionText: '1 bowl', grams: 100, kcal: kcal, proteinG: 12, carbsG: 30, fatG: 8, confidence: confidence);

void main() {
  for (final review in [false, true]) {
    for (final (name, dark, scale) in [('light', false, 1.0), ('dark', true, 1.0), ('light_200', false, 2.0)]) {
      testWidgets('Log golden ${review ? 'review' : 'start'} $name', (t) async {
        final db = FakeFirebaseFirestore();
        final repo = PlateWiseRepo(db);
        await db.doc('users/u1').set({'aiConsentAt': 1});
        repo.addEntry('u1', MealEntry(id: '', date: '2026-11-30', meal: 'lunch', source: 'photo', items: [_i('Rajma chawal', 450)], createdAtMs: 1));
        repo.addEntry('u1', MealEntry(id: '', date: '2026-11-30', meal: 'breakfast', source: 'manual', items: [_i('Masala chai', 90)], createdAtMs: 2));
        t.view.physicalSize = const Size(1080, 2400);
        t.view.devicePixelRatio = 2.5;
        addTearDown(t.view.reset);
        await t.pumpWidget(ProviderScope(
          overrides: overrides(db, FakeReader(items: [_i('Roti', 240), _i('Aloo gobi', 120, confidence: 0.4)])),
          child: MaterialApp(
            theme: pwTheme(dark ? Brightness.dark : Brightness.light),
            builder: (c, w) => MediaQuery(
                data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true), child: w!),
            home: const LogScreen(),
          ),
        ));
        await settleReal(t);
        if (review) {
          await t.tap(find.text('Take photo'));
          await settleReal(t);
        }
        await expectLater(find.byType(LogScreen), matchesGoldenFile('goldens/log_${review ? 'review' : 'start'}_$name.png'));
      });
    }
  }
}
