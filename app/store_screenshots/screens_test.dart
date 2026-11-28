// Play Store screenshots, rendered from the real screens with sample data.
// Run: flutter test store_screenshots   → store_screenshots/out/*.png (1080x1920)
// Lives outside test/ so the normal `flutter test` run skips it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/data/repo.dart';
import 'package:platewise/domain/body.dart';
import 'package:platewise/domain/food.dart';
import 'package:platewise/providers.dart' show ymd;
import 'package:platewise/ui/home.dart';

import '../test/support/fakes.dart';

FoodItem f(String name, String portion, int grams, int kcal, int p, int c, int fat, {double conf = 0.9}) =>
    FoodItem(name: name, portionText: portion, grams: grams, kcal: kcal, proteinG: p, carbsG: c, fatG: fat, confidence: conf);

String day(int offset) => ymd(DateTime(2026, 12, 1).add(Duration(days: offset)));

Future<void> loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/sdk/flutter';
  final cache = '$root/bin/cache/artifacts/material_fonts';
  Future<void> family(String name, List<String> files) async {
    final l = FontLoader(name);
    for (final f in files) {
      l.addFont(Future.value(ByteData.sublistView(File('$cache/$f').readAsBytesSync())));
    }
    await l.load();
  }

  await family('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
  await family('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

final shotKey = GlobalKey();

void main() {
  late FakeFirebaseFirestore db;
  late PlateWiseRepo repo;
  const today = 30; // 2026-12-31

  setUpAll(loadFonts);

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = PlateWiseRepo(db);
    await repo.saveProfile('u1', Profile(sex: Sex.male, birthYear: 1994, heightCm: 175, weightG: 84000, goalWeightG: 76000,
        activity: Activity.light, ratePerWeekG: 500));
    await repo.setAiConsent('u1');
    // A month of weigh-ins trending down, with day-to-day noise, and roughly on-target eating.
    for (var i = 0; i <= today; i++) {
      final noise = [0, 300, -200, 100, -300, 200, 0][i % 7];
      await db.doc('users/u1/weights/${day(i)}').set({'grams': (84000 - 520 * i / 7).round() + noise});
      if (i < today) {
        repo.addEntry('u1', MealEntry(id: '', date: day(i), meal: 'lunch', source: 'photo',
            items: [f('Daily meals', '1 day', 1500, 1850 + (i % 5) * 60, 90, 220, 60)], createdAtMs: i));
      }
    }
    repo.addEntry('u1', MealEntry(id: '', date: day(today), meal: 'breakfast', source: 'photo',
        items: [f('Poha', '1 plate', 180, 290, 6, 48, 8), f('Masala chai', '1 cup', 150, 90, 3, 12, 3)], createdAtMs: 1000));
    repo.addEntry('u1', MealEntry(id: '', date: day(today), meal: 'lunch', source: 'photo',
        items: [f('Dal tadka', '1 katori', 150, 180, 9, 22, 6), f('Roti', '2 pieces', 80, 240, 8, 46, 4), f('Bhindi sabzi', '1 katori', 120, 150, 3, 12, 10)],
        createdAtMs: 2000));
  });

  Future<void> shoot(WidgetTester t, String name, {String tab = 'Today', FakeReader? reader, Future<void> Function()? then}) async {
    t.view.physicalSize = const Size(1080, 1920);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: overrides(db, reader ?? FakeReader(), today: day(today)),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF2E7D5B), fontFamily: 'Roboto'),
        home: RepaintBoundary(key: shotKey, child: const HomeScreen()),
      ),
    ));
    await settleReal(t);
    if (tab != 'Today') {
      await t.tap(find.text(tab).last);
      await settleReal(t);
    }
    if (then != null) await then();
    final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(shotKey));
    await t.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: t.view.devicePixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('store_screenshots/out/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('01 today', (t) => shoot(t, '01_today'));

  testWidgets('02 photo log', (t) => shoot(t, '02_photo_log', tab: 'Log',
      reader: FakeReader(items: [
        f('Paneer butter masala', '1 katori', 160, 340, 14, 12, 26),
        f('Jeera rice', '1 plate', 180, 250, 5, 52, 3),
        f('Butter naan', '1 piece', 90, 260, 7, 40, 8),
        f('Cucumber raita', '1 small bowl', 100, 60, 3, 5, 3, conf: 0.45),
      ]),
      then: () async {
        await t.tap(find.text('Take photo'));
        await settleReal(t);
      }));

  testWidgets('03 progress', (t) => shoot(t, '03_progress', tab: 'Progress'));

  testWidgets('04 settings', (t) => shoot(t, '04_settings', tab: 'Settings'));
}
