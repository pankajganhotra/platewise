enum Sex { male, female }

enum Activity {
  sedentary(1.2),
  light(1.375),
  moderate(1.55),
  active(1.725),
  veryActive(1.9);

  const Activity(this.factor);
  final double factor;
}

class Profile {
  Profile({
    required this.sex,
    required this.birthYear,
    required this.heightCm,
    required this.weightG,
    required this.goalWeightG,
    required this.activity,
    required this.ratePerWeekG,
    this.targetDate,
  });

  Sex sex;
  int birthYear;
  int heightCm;
  int weightG;
  int goalWeightG;
  Activity activity;
  int ratePerWeekG;
  String? targetDate;

  Map<String, Object?> toMap() => {
        'sex': sex.name,
        'birthYear': birthYear,
        'heightCm': heightCm,
        'weightG': weightG,
        'goalWeightG': goalWeightG,
        'activity': activity.name,
        'ratePerWeekG': ratePerWeekG,
        'targetDate': targetDate,
      };

  factory Profile.fromMap(Map<String, Object?> m) => Profile(
        sex: Sex.values.byName(m['sex'] as String),
        birthYear: m['birthYear'] as int,
        heightCm: m['heightCm'] as int,
        weightG: m['weightG'] as int,
        goalWeightG: m['goalWeightG'] as int,
        activity: Activity.values.byName(m['activity'] as String),
        ratePerWeekG: m['ratePerWeekG'] as int,
        targetDate: m['targetDate'] as String?,
      );
}

class Targets {
  Targets({required this.kcal, required this.proteinG, required this.ratePerWeekG, required this.limited});
  final int kcal;
  final int proteinG;
  final int ratePerWeekG;

  /// True when the intake floor or the 1%-per-week loss cap changed the plan.
  final bool limited;
}

/// kcal per day for each gram per week of change (7700 kcal per kg).
const _kcalPerGWeek = 7.7 / 7;

double bmi(int weightG, int heightCm) {
  final m = heightCm / 100;
  return weightG / 1000 / (m * m);
}

/// Asian cut-offs (WHO expert consultation 2004).
String bmiBand(double bmi) => bmi < 18.5
    ? 'under'
    : bmi < 23
        ? 'normal'
        : bmi < 25
            ? 'overweight'
            : 'obese';

double _bmr(Profile p, int year) =>
    10 * p.weightG / 1000 + 6.25 * p.heightCm - 5 * (year - p.birthYear) + (p.sex == Sex.male ? 5 : -161);

int bmr(Profile p, int year) => _bmr(p, year).round();

int tdee(Profile p, int year) => (_bmr(p, year) * p.activity.factor).round();

int _floor(Sex s) => s == Sex.male ? 1500 : 1200;

Targets? planTargets(Profile p, int year) {
  if (year - p.birthYear < 18) return null;
  final t = tdee(p, year);
  final protein = (p.goalWeightG / 1000 * 1.2).round();
  final change = p.goalWeightG - p.weightG;
  if (change == 0) return Targets(kcal: t, proteinG: protein, ratePerWeekG: 0, limited: false);
  if (change > 0) {
    return Targets(
        kcal: t + (p.ratePerWeekG * _kcalPerGWeek).round(), proteinG: protein, ratePerWeekG: p.ratePerWeekG, limited: false);
  }
  var rate = p.ratePerWeekG;
  var limited = false;
  final cap = p.weightG ~/ 100;
  if (rate > cap) {
    rate = cap;
    limited = true;
  }
  var kcal = t - (rate * _kcalPerGWeek).round();
  final floor = _floor(p.sex);
  if (kcal < floor) {
    kcal = floor;
    rate = ((t - floor) / _kcalPerGWeek).floor().clamp(0, rate);
    limited = true;
  }
  return Targets(kcal: kcal, proteinG: protein, ratePerWeekG: rate, limited: limited);
}

/// Error text for a goal we won't plan for, or null when it's fine.
String? validateGoal(Profile p) {
  if (p.heightCm <= 0 || p.weightG <= 0 || p.goalWeightG <= 0) return 'Enter your height, weight and goal weight.';
  if (bmi(p.goalWeightG, p.heightCm) < 18.5) {
    final m = p.heightCm / 100;
    final minKg = (18.5 * m * m * 10).ceil() / 10;
    return 'A goal below BMI 18.5 is underweight. The lowest goal we plan for at your height is $minKg kg.';
  }
  return null;
}

/// Earliest date the goal can be reached without breaking the loss cap or intake floor.
String earliestSafeDate(Profile p, String today) {
  final start = DateTime.parse(today);
  final diff = (p.goalWeightG - p.weightG).abs();
  int maxRate;
  if (p.goalWeightG > p.weightG) {
    maxRate = 750;
  } else {
    final room = ((tdee(p, start.year) - _floor(p.sex)) / _kcalPerGWeek).floor();
    maxRate = [p.weightG ~/ 100, room].reduce((a, b) => a < b ? a : b);
  }
  if (diff == 0) return today;
  if (maxRate <= 0) maxRate = 1;
  final days = (diff / maxRate * 7).ceil();
  final d = DateTime.utc(start.year, start.month, start.day + days);
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
