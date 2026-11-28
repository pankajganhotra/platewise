import 'package:flutter_test/flutter_test.dart';
import 'package:platewise/domain/body.dart';

Profile p({
  Sex sex = Sex.male,
  int birthYear = 1996,
  int heightCm = 175,
  int weightG = 80000,
  int goalWeightG = 75000,
  Activity activity = Activity.moderate,
  int ratePerWeekG = 500,
}) =>
    Profile(
      sex: sex,
      birthYear: birthYear,
      heightCm: heightCm,
      weightG: weightG,
      goalWeightG: goalWeightG,
      activity: activity,
      ratePerWeekG: ratePerWeekG,
    );

void main() {
  test('bmi and Asian bands', () {
    expect(bmi(70000, 175), closeTo(22.86, 0.01));
    expect(bmiBand(bmi(70000, 175)), 'normal');
    expect(bmi(72000, 175), closeTo(23.5, 0.02));
    expect(bmiBand(bmi(72000, 175)), 'overweight');
    expect(bmiBand(25.0), 'obese');
    expect(bmiBand(18.4), 'under');
  });

  test('bmr and tdee, male 30 y 175 cm 80 kg moderate', () {
    expect(bmr(p(), 2026), 1749);
    expect(tdee(p(), 2026), 2711);
  });

  test('500 g/week loss → tdee − 550', () {
    final t = planTargets(p(), 2026)!;
    expect(t.kcal, 2711 - 550);
    expect(t.ratePerWeekG, 500);
    expect(t.limited, isFalse);
    expect(t.proteinG, 90); // 1.2 × 75 kg
  });

  test('female plan below 1200 kcal is floored and limited', () {
    final t = planTargets(
        p(sex: Sex.female, heightCm: 152, weightG: 55000, goalWeightG: 50000, activity: Activity.sedentary, ratePerWeekG: 500),
        2026)!;
    expect(t.kcal, 1200);
    expect(t.limited, isTrue);
  });

  test('60 kg asking 750 g/week is capped at 1% (600 g)', () {
    final t = planTargets(p(weightG: 60000, goalWeightG: 55000, ratePerWeekG: 750), 2026)!;
    expect(t.ratePerWeekG, 600);
    expect(t.limited, isTrue);
  });

  test('goal BMI below 18.5 is refused; under 18 gets no targets', () {
    expect(validateGoal(p(goalWeightG: 54800)), isNotNull); // BMI 17.9
    expect(validateGoal(p()), isNull);
    expect(planTargets(p(birthYear: 2010), 2026), isNull);
  });

  test('earliest safe date 80 → 72 kg male from 2026-12-01', () {
    expect(earliestSafeDate(p(goalWeightG: 72000), '2026-12-01'), '2027-02-09');
  });

  test('profile map round trip', () {
    final a = p();
    final b = Profile.fromMap(a.toMap());
    expect(b.toMap(), a.toMap());
  });
}
