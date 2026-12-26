// TVC-209 "after" screenshots (set the goldens prefix to before- on the old commit for the before set) of the real screens with real fonts (goldens use Ahem blocks).
// Run: flutter test tool/shots_test.dart --update-goldens   -> tool/shots/after-*.png (390 x 844 dp)
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/data/repo.dart';
import 'package:platewise/domain/body.dart';
import 'package:platewise/domain/food.dart';
import 'package:platewise/ui/home.dart';
import 'package:platewise/ui/intro_pages.dart';
import 'package:platewise/ui/log/log_screen.dart';
import 'package:platewise/ui/kit/tokens.dart';
import 'package:platewise/ui/progress/progress_screen.dart';
import 'package:tvc_core/tvc_core.dart';

import '../test/support/fakes.dart';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

FoodItem _i(String n, int kcal, int p) =>
    FoodItem(name: n, portionText: '1 bowl', grams: 100, kcal: kcal, proteinG: p, carbsG: 30, fatG: 8, confidence: null);
String _d(int i) => '2026-12-${(i + 1).toString().padLeft(2, '0')}';

void main() {
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/sdk/flutter';
  final mf = '$sdk/bin/cache/artifacts/material_fonts';
  final core = Platform.environment['TVC_CORE'] ??
      '/home/user/.pub-cache/git/tvc-core-e6863186c10b8686680b339344dec3be791a5cfa/packages/tvc_core/fonts';

  setUpAll(() async {
    await _font('Roboto', ['$mf/Roboto-Regular.ttf', '$mf/Roboto-Medium.ttf', '$mf/Roboto-Bold.ttf']);
    await _font('MaterialIcons', ['$mf/MaterialIcons-Regular.otf']);
    final inter = ['$core/Inter-Regular.ttf', '$core/Inter-Medium.ttf', '$core/Inter-SemiBold.ttf'];
    final jak = ['$core/PlusJakartaSans-SemiBold.ttf', '$core/PlusJakartaSans-Bold.ttf', '$core/PlusJakartaSans-ExtraBold.ttf'];
    await _font('packages/tvc_core/Inter', inter);
    await _font('Inter', inter);
    await _font('packages/tvc_core/PlusJakartaSans', jak);
    await _font('PlusJakartaSans', jak);
    await _font('Fraunces', ['assets/fonts/Fraunces.ttf']);
  });

  Future<void> shoot(WidgetTester t, String name, bool dark, double scale, Widget home, List<Override> ov) async {
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    await t.binding.setSurfaceSize(const Size(390, 844));
    t.view.devicePixelRatio = 2;
    await t.pumpWidget(ProviderScope(
      overrides: ov,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: pwTheme(dark ? Brightness.dark : Brightness.light),
        builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
        home: home,
      ),
    ));
    await settleReal(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/after-$name.png'));
  }

  for (final (v, dark, scale) in [('light', false, 1.0), ('dark', true, 1.0), ('light-200', false, 2.0)]) {
    testWidgets('today $v', (t) async {
      final db = FakeFirebaseFirestore();
      final repo = PlateWiseRepo(db);
      await repo.saveProfile('u1', Profile(sex: Sex.male, birthYear: 1996, heightCm: 175, weightG: 80000, goalWeightG: 75000, activity: Activity.moderate, ratePerWeekG: 500));
      repo.addEntry('u1', MealEntry(id: '', date: '2026-12-01', meal: 'breakfast', source: 'manual', items: [_i('Oats with banana', 320, 12)], createdAtMs: 1));
      repo.addEntry('u1', MealEntry(id: '', date: '2026-12-01', meal: 'lunch', source: 'manual', items: [_i('Dal, rice and salad', 630, 24)], createdAtMs: 2));
      await shoot(t, 'today-$v', dark, scale, const HomeScreen(), overrides(db, FakeReader()));
    });
    testWidgets('progress $v', (t) async {
      final db = FakeFirebaseFirestore();
      final repo = PlateWiseRepo(db);
      await repo.saveProfile('u1', Profile(sex: Sex.male, birthYear: 1996, heightCm: 175, weightG: 82000, goalWeightG: 76000, activity: Activity.moderate, ratePerWeekG: 500));
      for (var i = 0; i <= 13; i++) {
        await db.doc('users/u1/weights/${_d(i)}').set({'grams': 82000 - 430 * i + (i.isEven ? 150 : -100)});
        repo.addEntry('u1', MealEntry(id: '', date: _d(i), meal: 'lunch', source: 'manual', createdAtMs: i, items: [_i('Meal', 1500 + i * 60, 70 + i)]));
      }
      await shoot(t, 'progress-$v', dark, scale, const Scaffold(body: ProgressScreen()), overrides(db, FakeReader(), today: _d(13)));
    });
  }

  for (final (v, dark, scale) in [('light', false, 1.0), ('dark', true, 1.0), ('light-200', false, 2.0)]) {
    testWidgets('intro $v', (t) async {
      await shoot(t, 'intro-$v', dark, scale, Scaffold(body: TvcOnboarding(pages: introPages, onDone: () {})), []);
    });
    testWidgets('log $v', (t) async {
      final db = FakeFirebaseFirestore();
      await shoot(t, 'log-$v', dark, scale, const LogScreen(), overrides(db, FakeReader()));
    });
  }
}
