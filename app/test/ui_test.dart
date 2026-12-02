import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue, SetOptions;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/ai/meal_reader.dart';
import 'package:platewise/data/repo.dart';
import 'package:platewise/domain/body.dart';
import 'package:platewise/domain/food.dart';
import 'package:platewise/providers.dart';
import 'package:tvc_core/tvc_core.dart';
import 'package:platewise/ui/home.dart';

import 'support/fakes.dart';

FoodItem item(String name, int kcal, {double? confidence}) =>
    FoodItem(name: name, portionText: '1 bowl', grams: 100, kcal: kcal, proteinG: 10, carbsG: 20, fatG: 6, confidence: confidence);

Profile prof({int weightG = 80000}) => Profile(
    sex: Sex.male, birthYear: 1996, heightCm: 175, weightG: weightG, goalWeightG: 75000,
    activity: Activity.moderate, ratePerWeekG: 500);

class FakeAuth implements AuthActions {
  final calls = <String>[];
  @override
  Future<void> deleteUser() async => calls.add('deleteUser');
  @override
  Future<void> signOut() async => calls.add('signOut');
  @override
  Future<void> signInWithGoogle() async => calls.add('signInWithGoogle');
}

String d(int offset) => ymd(DateTime(2026, 12, 1).add(Duration(days: offset)));

void main() {
  late FakeFirebaseFirestore db;
  late PlateWiseRepo repo;
  late FakeAuth auth;

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = PlateWiseRepo(db);
    auth = FakeAuth();
    await repo.saveProfile('u1', prof());
    await repo.setAiConsent('u1');
  });

  Future<void> open(WidgetTester t, MealReader reader, {String today = '2026-12-01', String tab = 'Today'}) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [...overrides(db, reader, today: today), authActionsProvider.overrideWithValue(auth)],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await settleReal(t);
    if (tab == 'Log') {
      await t.tap(find.byTooltip('Add food'));
      await settleReal(t);
    } else if (tab != 'Today') {
      await t.tap(find.text(tab).last);
      await settleReal(t);
    }
  }

  Future<void> photo(WidgetTester t) async {
    await t.tap(find.text('Take photo'));
    await settleReal(t);
  }

  Future<List<Map<String, dynamic>>> entries() async =>
      [for (final d in (await db.collection('users/u1/entries').get()).docs) d.data()];

  group('Log', () {
    testWidgets('photo flow lists parsed items for review, nothing saved yet', (t) async {
      await open(t, FakeReader(items: [item('roti', 240), item('dal', 210)]), tab: 'Log');
      await photo(t);
      expect(find.text('roti'), findsOneWidget);
      expect(find.text('dal'), findsOneWidget);
      expect(find.text('Total 450 kcal'), findsOneWidget);
      expect(await entries(), isEmpty);
    });

    testWidgets('½× chip halves the total', (t) async {
      await open(t, FakeReader(items: [item('roti', 240)]), tab: 'Log');
      await photo(t);
      await t.tap(find.text('½×'));
      await t.pump();
      expect(find.text('Total 120 kcal'), findsOneWidget);
    });

    testWidgets('deleting an item updates the total', (t) async {
      await open(t, FakeReader(items: [item('roti', 240), item('dal', 210)]), tab: 'Log');
      await photo(t);
      await t.tap(find.byKey(const Key('delete-0')));
      await t.pump();
      expect(find.text('roti'), findsNothing);
      expect(find.text('Total 210 kcal'), findsOneWidget);
    });

    testWidgets('Save adds one entry', (t) async {
      await open(t, FakeReader(items: [item('roti', 240), item('dal', 210)]), tab: 'Log');
      await photo(t);
      await t.tap(find.text('Save to Lunch'));
      await settleReal(t);
      final e = await entries();
      expect(e, hasLength(1));
      expect(e.single['source'], 'photo');
      expect(e.single['totals']['kcal'], 450);
    });

    testWidgets('confidence below 0.5 is highlighted', (t) async {
      await open(t, FakeReader(items: [item('roti', 240, confidence: 0.9), item('aloo gobi', 120, confidence: 0.4)]), tab: 'Log');
      await photo(t);
      expect(find.byKey(const Key('low-1')), findsOneWidget);
      expect(find.byKey(const Key('low-0')), findsNothing);
    });

    testWidgets('recents re-add makes no reader call', (t) async {
      repo.addEntry('u1', MealEntry(id: '', date: '2026-11-30', meal: 'lunch', source: 'photo', items: [item('rajma chawal', 450)], createdAtMs: 1));
      final reader = FakeReader(items: [item('roti', 240)]);
      await open(t, reader, tab: 'Log');
      await t.tap(find.byTooltip('Add 1×').first);
      await settleReal(t);
      expect(reader.calls, 0);
      final today = (await entries()).where((e) => e['date'] == '2026-12-01').toList();
      expect(today, hasLength(1));
      expect(today.single['source'], 'recent');
      expect(today.single['totals']['kcal'], 450);
    });

    testWidgets('quota used up disables the camera and says so', (t) async {
      await db.doc('users/u1').set({'aiDay': '2026-12-01', 'aiCount': 40}, SetOptions(merge: true));
      await open(t, FakeReader(items: [item('roti', 240)]), tab: 'Log');
      expect(find.text('40 photo logs used today, add by hand.'), findsOneWidget);
      final btn = t.widget<ButtonStyleButton>(find.ancestor(of: find.text('Take photo'), matching: find.bySubtype<ButtonStyleButton>()));
      expect(btn.onPressed, isNull);
    });

    testWidgets('first photo log shows the AI consent sheet once and stores aiConsentAt', (t) async {
      await db.doc('users/u1').update({'aiConsentAt': FieldValue.delete()});
      final reader = FakeReader(items: [item('roti', 240)]);
      await open(t, reader, tab: 'Log');
      await photo(t);
      expect(find.textContaining('Google Gemini'), findsOneWidget);
      expect(reader.calls, 0);
      await t.tap(find.text('I agree'));
      await settleReal(t);
      expect((await db.doc('users/u1').get()).data()!['aiConsentAt'], isNotNull);
      expect(reader.calls, 1);
      await t.tap(find.byKey(const Key('discard')));
      await settleReal(t);
      await photo(t);
      expect(find.textContaining('Google Gemini'), findsNothing);
      expect(reader.calls, 2);
    });
  });

  testWidgets('Today: over target shows "120 kcal over" in neutral ink', (t) async {
    final target = (await db.doc('users/u1').get()).data()!['targets']['kcal'] as int;
    repo.addEntry('u1', MealEntry(id: '', date: '2026-12-01', meal: 'lunch', source: 'manual', items: [item('thali', target + 120)], createdAtMs: 1));
    await open(t, FakeReader());
    expect(find.bySemanticsLabel(RegExp('120 kcal over')), findsOneWidget);
    final label = find.text('kcal over');
    expect(label, findsOneWidget);
    final ctx = t.element(label);
    expect(t.widget<Text>(label).style?.color, isNot(Theme.of(ctx).colorScheme.error));
  });

  group('Progress', () {
    testWidgets('too few weigh-ins shows the need-more copy', (t) async {
      await t.runAsync(() => repo.setWeight('u1', '2026-12-01', 80000));
      await open(t, FakeReader(), tab: 'Progress');
      expect(find.textContaining('Need more weigh-ins'), findsOneWidget);
    });

    testWidgets('under 18: no goal dates, a note instead', (t) async {
      await t.runAsync(() => repo.saveProfile('u1', Profile.fromMap(prof().toMap())..birthYear = 2012));
      for (var i = 0; i <= 20; i++) {
        await db.doc('users/u1/weights/${d(i)}').set({'grams': (80000 - 500 * i / 7).round()});
      }
      await open(t, FakeReader(), today: d(20), tab: 'Progress');
      expect(find.textContaining('goal by'), findsNothing);
      expect(find.textContaining('under 18'), findsOneWidget);
    });

    testWidgets('diverging projections show the portions note', (t) async {
      for (var i = 0; i <= 20; i++) {
        await db.doc('users/u1/weights/${d(i)}').set({'grams': (80000 - 500 * i / 7).round()});
      }
      for (var i = 7; i <= 20; i++) {
        repo.addEntry('u1', MealEntry(id: '', date: d(i), meal: 'lunch', source: 'manual', items: [item('food', 1611)], createdAtMs: i));
      }
      await open(t, FakeReader(), today: d(20), tab: 'Progress');
      expect(find.textContaining('portions may be underestimated'), findsOneWidget);
    });
  });

  group('Settings', () {
    testWidgets('editing the profile recomputes targets', (t) async {
      final before = (await db.doc('users/u1').get()).data()!['targets']['kcal'] as int;
      await open(t, FakeReader(), tab: 'Settings');
      await t.tap(find.text('Edit profile'));
      await settleReal(t);
      for (var i = 0; i < 2; i++) {
        await t.tap(find.text('Continue'));
        await settleReal(t);
      }
      await t.enterText(find.byKey(const Key('weight')), '90');
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('Continue'));
        await settleReal(t);
      }
      await t.tap(find.text('Start tracking'));
      await settleReal(t);
      final doc = (await db.doc('users/u1').get()).data()!;
      expect(doc['profile']['weightG'], 90000);
      expect(doc['targets']['kcal'], greaterThan(before));
    });

    testWidgets('delete account needs DELETE typed, then deletes and signs out', (t) async {
      repo.addEntry('u1', MealEntry(id: '', date: '2026-12-01', meal: 'lunch', source: 'manual', items: [item('dal', 210)], createdAtMs: 1));
      await open(t, FakeReader(), tab: 'Settings');
      await t.ensureVisible(find.text('Delete account'));
      await t.tap(find.text('Delete account'));
      await settleReal(t);
      Finder confirm() => find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete'));
      ButtonStyleButton btn() => t.widget<ButtonStyleButton>(find.ancestor(of: confirm(), matching: find.bySubtype<ButtonStyleButton>()));
      expect(btn().onPressed, isNull);
      await t.enterText(find.byKey(const Key('confirmDelete')), 'delete');
      await t.pump();
      expect(btn().onPressed, isNull);
      await t.enterText(find.byKey(const Key('confirmDelete')), 'DELETE');
      await t.pump();
      await t.tap(confirm());
      await settleReal(t);
      expect((await db.doc('users/u1').get()).exists, isFalse);
      expect(await entries(), isEmpty);
      expect(auth.calls, ['deleteUser', 'signOut']);
    });
  });
}
