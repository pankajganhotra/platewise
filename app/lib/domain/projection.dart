sealed class Projection {}

class OnCourse extends Projection {
  OnCourse(this.date, this.days);

  /// yyyy-mm-dd the goal is reached.
  final String date;

  /// Days from today.
  final int days;
}

class NeedMoreData extends Projection {}

class NotOnCourse extends Projection {}

const _maxDays = 365 * 3;

DateTime _p(String ymd) => DateTime.parse('${ymd}T00:00:00Z');
String _f(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 7-day exponential moving average, one point per day; days without a weigh-in carry the last value.
List<(String, double)> emaTrend(Map<String, int> weightsG, {int days = 7}) {
  if (weightsG.isEmpty) return [];
  final keys = weightsG.keys.toList()..sort();
  final a = 2 / (days + 1);
  final out = <(String, double)>[];
  double? ema;
  for (var d = _p(keys.first); !d.isAfter(_p(keys.last)); d = d.add(const Duration(days: 1))) {
    final w = weightsG[_f(d)];
    if (w != null) ema = ema == null ? w.toDouble() : a * w + (1 - a) * ema;
    out.add((_f(d), ema!));
  }
  return out;
}

/// Least-squares line through the weigh-ins in the 21 days ending [today]:
/// slope in g/day and the fitted weight on [today]. Null with < 5 weigh-ins or a span < 10 days.
(double slope, double atToday)? _fit(Map<String, int> weightsG, String today) {
  final end = _p(today);
  final from = end.subtract(const Duration(days: 20));
  final pts = [
    for (final e in weightsG.entries)
      if (!_p(e.key).isBefore(from) && !_p(e.key).isAfter(end)) (end.difference(_p(e.key)).inDays * -1.0, e.value.toDouble())
  ];
  if (pts.length < 5) return null;
  final xs = pts.map((p) => p.$1);
  if (xs.reduce((a, b) => a > b ? a : b) - xs.reduce((a, b) => a < b ? a : b) < 10) return null;
  final n = pts.length;
  double sx = 0, sy = 0, sxx = 0, sxy = 0;
  for (final (x, y) in pts) {
    sx += x;
    sy += y;
    sxx += x * x;
    sxy += x * y;
  }
  final den = n * sxx - sx * sx;
  final slope = den == 0 ? 0.0 : (n * sxy - sx * sy) / den;
  // x is 0 on today, so the intercept is the fitted weight today.
  return (slope, (sy - slope * sx) / n);
}

Projection _toGoal(double remainingG, double gPerDay, String today) {
  if (remainingG.abs() < 1) return OnCourse(today, 0);
  if (gPerDay == 0 || remainingG.sign != gPerDay.sign) return NotOnCourse();
  final days = (remainingG / gPerDay).ceil();
  if (days > _maxDays) return NotOnCourse();
  return OnCourse(_f(_p(today).add(Duration(days: days))), days);
}

/// Goal date from the scale: linear fit of the trend; needs ≥ 5 weigh-ins spanning ≥ 10 days.
Projection scaleGoalDate(Map<String, int> weightsG, int goalWeightG, String today) {
  final fit = _fit(weightsG, today);
  if (fit == null) return NeedMoreData();
  final (slope, atToday) = fit;
  return _toGoal(goalWeightG - atToday, slope, today);
}

/// Goal date from the food log: average daily deficit over the 14 days ending [today]; needs ≥ 7 logged days.
Projection logGoalDate({
  required int tdee,
  required Map<String, int> kcalByDay,
  required int weightG,
  required int goalWeightG,
  required String today,
}) {
  final end = _p(today);
  final from = end.subtract(const Duration(days: 13));
  final days = [
    for (final e in kcalByDay.entries)
      if (!_p(e.key).isBefore(from) && !_p(e.key).isAfter(end)) e.value
  ];
  if (days.length < 7) return NeedMoreData();
  final avg = days.reduce((a, b) => a + b) / days.length;
  // 7.7 kcal per gram of body weight.
  return _toGoal((goalWeightG - weightG).toDouble(), (avg - tdee) / 7.7, today);
}

/// True when both projections give a date and their days-to-goal differ by more than 30%.
bool diverges(Projection a, Projection b) {
  if (a is! OnCourse || b is! OnCourse) return false;
  final hi = a.days > b.days ? a.days : b.days;
  return hi > 0 && (a.days - b.days).abs() / hi > 0.3;
}

/// Weight on [date] if the current trend holds; the last weigh-in when there is too little data.
int projectedWeightG(Map<String, int> weightsG, String date) {
  if (weightsG.isEmpty) return 0;
  final keys = weightsG.keys.toList()..sort();
  final fit = _fit(weightsG, keys.last);
  if (fit == null) return weightsG[keys.last]!;
  final (slope, atLast) = fit;
  return (atLast + slope * _p(date).difference(_p(keys.last)).inDays).round();
}
