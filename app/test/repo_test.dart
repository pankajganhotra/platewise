import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platewise/data/repo.dart';
import 'package:platewise/domain/body.dart';
import 'package:platewise/domain/food.dart';

Profile prof() => Profile(
    sex: Sex.male, birthYear: 1996, heightCm: 175, weightG: 80000, goalWeightG: 75000,
    activity: Activity.moderate, ratePerWeekG: 500);

MealEntry entry(String date, int kcal, {int at = 1}) => MealEntry(
    id: '', date: date, meal: 'lunch', source: 'manual', createdAtMs: at,
    items: [FoodItem(name: 'dal', portionText: '1 bowl', grams: 180, kcal: kcal, proteinG: 10, carbsG: 20, fatG: 5)]);

void main() {
  late FakeFirebaseFirestore db;
  late PlateWiseRepo repo;
  setUp(() {
    db = FakeFirebaseFirestore();
    repo = PlateWiseRepo(db);
  });

  test('entry lands under users/{uid}/entries with its date', () async {
    final id = repo.addEntry('u1', entry('2026-12-01', 210));
    final doc = await db.doc('users/u1/entries/$id').get();
    expect(doc.data()!['date'], '2026-12-01');
    expect((await repo.day('u1', '2026-12-01').first).single.totals.kcal, 210);
    expect(await repo.day('u1', '2026-12-02').first, isEmpty);
  });

  test('addEntry hands back the id without waiting for the server', () async {
    final String id = repo.addEntry('u1', entry('2026-12-01', 210));
    expect(id, isNotEmpty);
  });

  test('update and delete an entry', () async {
    final id = repo.addEntry('u1', entry('2026-12-01', 210));
    final e = (await repo.day('u1', '2026-12-01').first).single;
    e.items.first.kcal = 300;
    await repo.updateEntry('u1', e);
    expect((await repo.day('u1', '2026-12-01').first).single.totals.kcal, 300);
    await repo.deleteEntry('u1', id);
    expect(await repo.day('u1', '2026-12-01').first, isEmpty);
  });

  test('kcalByDay sums each day in range', () async {
    repo.addEntry('u1', entry('2026-12-01', 200));
    repo.addEntry('u1', entry('2026-12-01', 300));
    repo.addEntry('u1', entry('2026-12-02', 400));
    repo.addEntry('u1', entry('2026-12-05', 999));
    expect(await repo.kcalByDay('u1', '2026-12-01', '2026-12-04').first, {'2026-12-01': 500, '2026-12-02': 400});
  });

  test('range returns entries between two dates, inclusive', () async {
    repo.addEntry('u1', entry('2026-11-30', 100));
    repo.addEntry('u1', entry('2026-12-01', 200));
    repo.addEntry('u1', entry('2026-12-03', 300));
    repo.addEntry('u1', entry('2026-12-04', 400));
    final r = await repo.range('u1', '2026-12-01', '2026-12-03').first;
    expect(r.map((e) => e.totals.kcal).toList()..sort(), [200, 300]);
  });

  test('recents newest first, limited', () async {
    for (var i = 0; i < 20; i++) {
      repo.addEntry('u1', entry('2026-12-01', 100 + i, at: i));
    }
    final r = await repo.recents('u1').first;
    expect(r, hasLength(15));
    expect(r.first.totals.kcal, 119);
  });

  test('takeAiCall: 40 a day, resets on a new day', () async {
    for (var i = 0; i < 40; i++) {
      expect(await repo.takeAiCall('u1', '2026-12-01'), isTrue, reason: 'call $i');
    }
    expect(await repo.takeAiCall('u1', '2026-12-01'), isFalse);
    expect(await repo.takeAiCall('u1', '2026-12-02'), isTrue);
  });

  test('takeAiCall keeps the rest of the user doc', () async {
    await repo.saveProfile('u1', prof());
    await repo.setAiConsent('u1');
    expect(await repo.takeAiCall('u1', '2026-12-01'), isTrue);
    final doc = (await db.doc('users/u1').get()).data()!;
    expect(doc['profile'], isNotNull);
    expect(doc['targets'], isNotNull);
    expect(doc['aiConsentAt'], isNotNull);
    expect(doc['aiCount'], 1);
  });

  test('saveProfile writes targets equal to planTargets', () async {
    await repo.saveProfile('u1', prof());
    final t = planTargets(prof(), DateTime.now().year)!;
    final doc = (await db.doc('users/u1').get()).data()!;
    expect(doc['targets']['kcal'], t.kcal);
    expect(doc['targets']['proteinG'], t.proteinG);
    expect((await repo.profile('u1').first)!.weightG, 80000);
  });

  test('setWeight 2 kg below updates weight and lowers target; 1.9 kg changes neither', () async {
    await repo.saveProfile('u1', prof());
    final before = (await db.doc('users/u1').get()).data()!['targets']['kcal'] as int;
    await repo.setWeight('u1', '2026-12-10', 78100);
    var doc = (await db.doc('users/u1').get()).data()!;
    expect(doc['profile']['weightG'], 80000);
    expect(doc['targets']['kcal'], before);
    await repo.setWeight('u1', '2026-12-11', 78000);
    doc = (await db.doc('users/u1').get()).data()!;
    expect(doc['profile']['weightG'], 78000);
    expect(doc['targets']['kcal'], lessThan(before));
    expect(await repo.weights('u1').first, {'2026-12-10': 78100, '2026-12-11': 78000});
  });

  test('favourites toggle on and off', () async {
    final e = entry('2026-12-01', 210)..id = 'e1';
    await repo.toggleFavourite('u1', e);
    expect((await repo.favourites('u1').first).single.totals.kcal, 210);
    await repo.toggleFavourite('u1', e);
    expect(await repo.favourites('u1').first, isEmpty);
  });

  test('deleteAccount leaves nothing under users/{uid}', () async {
    await repo.saveProfile('u1', prof());
    repo.addEntry('u1', entry('2026-12-01', 210));
    await repo.setWeight('u1', '2026-12-01', 80000);
    await repo.toggleFavourite('u1', entry('2026-12-01', 210)..id = 'f1');
    await repo.saveProfile('u2', prof());
    await repo.deleteAccount('u1');
    expect((await db.doc('users/u1').get()).exists, isFalse);
    for (final c in ['entries', 'weights', 'favourites']) {
      expect((await db.collection('users/u1/$c').get()).docs, isEmpty, reason: c);
    }
    expect((await db.doc('users/u2').get()).exists, isTrue);
  });
}
