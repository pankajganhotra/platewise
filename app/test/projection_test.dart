import 'package:flutter_test/flutter_test.dart';
import 'package:platewise/domain/projection.dart';

String d(int offset) {
  final x = DateTime.utc(2026, 12, 1).add(Duration(days: offset));
  return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
}

/// Daily weigh-ins on [days] from 2026-12-01, losing [gPerWeek].
Map<String, int> steady(List<int> days, {int start = 80000, int gPerWeek = -500}) =>
    {for (final i in days) d(i): (start + gPerWeek * i / 7).round()};

void main() {
  test('ema carries the last value over gaps', () {
    final t = emaTrend({d(0): 80000, d(3): 80000});
    expect(t.length, 4);
    expect(t.map((e) => e.$2), everyElement(80000.0));
  });

  test('steady −0.5 kg/week from 80 kg, goal 75 → reaches it about 10 weeks after the start', () {
    final days = List.generate(21, (i) => i);
    final p = scaleGoalDate(steady(days), 75000, d(20));
    expect(p, isA<OnCourse>());
    final date = DateTime.parse((p as OnCourse).date);
    expect(date.difference(DateTime.utc(2026, 12, 1).add(const Duration(days: 70))).inDays.abs(), lessThanOrEqualTo(3));
  });

  test('4 weigh-ins → need more data', () {
    expect(scaleGoalDate(steady([0, 5, 10, 15]), 75000, d(15)), isA<NeedMoreData>());
  });

  test('6 weigh-ins spanning 5 days → need more data', () {
    expect(scaleGoalDate(steady(List.generate(6, (i) => i)), 75000, d(5)), isA<NeedMoreData>());
  });

  test('flat weight → not on course', () {
    final flat = {for (var i = 0; i < 21; i += 2) d(i): 80000};
    expect(scaleGoalDate(flat, 75000, d(20)), isA<NotOnCourse>());
  });

  test('rising weight with a loss goal → not on course', () {
    expect(scaleGoalDate(steady(List.generate(21, (i) => i), gPerWeek: 300), 75000, d(20)), isA<NotOnCourse>());
  });

  test('550 kcal/day deficit for 14 days with 5 kg to go → 70 days', () {
    final log = {for (var i = 7; i <= 20; i++) d(i): 2161};
    final p = logGoalDate(tdee: 2711, kcalByDay: log, weightG: 80000, goalWeightG: 75000, today: d(20));
    expect(p, isA<OnCourse>());
    expect((p as OnCourse).days, 70);
    expect(p.date, d(90));
  });

  test('fewer than 7 logged days → need more data', () {
    final log = {for (var i = 15; i <= 20; i++) d(i): 2161};
    expect(logGoalDate(tdee: 2711, kcalByDay: log, weightG: 80000, goalWeightG: 75000, today: d(20)), isA<NeedMoreData>());
  });

  test('diverges at 50 vs 80 days, not at 70 vs 80', () {
    expect(diverges(OnCourse(d(50), 50), OnCourse(d(80), 80)), isTrue);
    expect(diverges(OnCourse(d(70), 70), OnCourse(d(80), 80)), isFalse);
    expect(diverges(OnCourse(d(50), 50), NeedMoreData()), isFalse);
  });

  test('projected weight follows the trend', () {
    final w = projectedWeightG(steady(List.generate(21, (i) => i)), d(48));
    expect(w, closeTo(80000 - 500 * 48 / 7, 400));
  });
}
