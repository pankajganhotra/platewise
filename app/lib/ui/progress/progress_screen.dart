import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/body.dart';
import '../../domain/projection.dart';
import '../../domain/units.dart';
import '../../providers.dart';

final _fmt = DateFormat('d MMM yyyy');

String _scaleText(Projection p) => switch (p) {
      OnCourse(:final date) => 'From your scale: goal by ${_fmt.format(DateTime.parse(date))}',
      NeedMoreData() => 'Need more weigh-ins: at least 5 across 10 days to project a date from your scale.',
      NotOnCourse() => 'From your scale: not on course at this pace.',
    };

String _logText(Projection p) => switch (p) {
      OnCourse(:final date) => 'From your log: goal by ${_fmt.format(DateTime.parse(date))}',
      NeedMoreData() => 'Log at least 7 days in two weeks to project a date from your food log.',
      NotOnCourse() => 'From your log: not on course at this pace.',
    };

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  final _weight = TextEditingController();

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  Future<void> _log(String today) async {
    final kg = double.tryParse(_weight.text.trim());
    if (kg == null || kg < 20 || kg > 400) return;
    await ref.read(repoProvider).setWeight(ref.read(uidProvider)!, today, (kg * 1000).round());
    _weight.clear();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final today = ymd(now);
    final from14 = ymd(now.subtract(const Duration(days: 13)));
    final profile = ref.watch(profileProvider).value;
    final weights = ref.watch(weightsProvider).value ?? const <String, int>{};
    final entries = ref.watch(rangeProvider((from14, today))).value ?? const [];
    final target = ((ref.watch(userDocProvider).value?['targets'] as Map?)?['kcal'] as num?)?.toInt();
    final text = Theme.of(context).textTheme;

    final kcal = <String, int>{};
    final protein = <String, int>{};
    for (final e in entries) {
      kcal[e.date] = (kcal[e.date] ?? 0) + e.totals.kcal;
      protein[e.date] = (protein[e.date] ?? 0) + e.totals.proteinG;
    }
    final last7 = [for (var i = 0; i < 7; i++) ymd(now.subtract(Duration(days: i)))].where(protein.containsKey).toList();
    final proteinAvg = last7.isEmpty ? null : (last7.map((d) => protein[d]!).reduce((a, b) => a + b) / last7.length).round();

    final keys = weights.keys.toList()..sort();
    final current = keys.isEmpty ? profile?.weightG : weights[keys.last];
    Projection? scale, log;
    final minor = profile != null && now.year - profile.birthYear < 18;
    if (profile != null && current != null && !minor) {
      scale = scaleGoalDate(weights, profile.goalWeightG, today);
      final p = Profile.fromMap(profile.toMap())..weightG = current;
      log = logGoalDate(tdee: tdee(p, now.year), kcalByDay: kcal, weightG: current, goalWeightG: profile.goalWeightG, today: today);
    }
    final trend = emaTrend(weights);

    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(
            child: TextField(
              key: const Key('weighIn'),
              controller: _weight,
              decoration: const InputDecoration(labelText: "Today's weight, kg"),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(onPressed: () => _log(today), child: const Text('Log weight')),
        ]),
        const SizedBox(height: 16),
        if (current != null) Text('Now ${fmtKg(current)}${profile == null ? '' : ' · goal ${fmtKg(profile.goalWeightG)}'}', style: text.titleMedium),
        if (trend.length > 1)
          SizedBox(
            height: 180,
            child: LineChart(LineChartData(
              titlesData: const FlTitlesData(show: false),
              gridData: const FlGridData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: [for (var i = 0; i < trend.length; i++) FlSpot(i.toDouble(), trend[i].$2 / 1000)],
                  dotData: const FlDotData(show: false),
                  isCurved: true,
                ),
              ],
            )),
          ),
        const SizedBox(height: 12),
        if (minor)
          const Text("You're under 18, so PlateWise doesn't project goal dates. "
              'Talk to a doctor before changing how you eat.'),
        if (scale != null) Text(_scaleText(scale)),
        if (log != null) Text(_logText(log)),
        if (scale is OnCourse && log is OnCourse && diverges(scale, log))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(log.days < scale.days
                ? 'Your log suggests faster than the scale; portions may be underestimated.'
                : 'Your scale is moving faster than your log suggests; some of it may be water weight.'),
          ),
        if (profile?.targetDate != null && weights.isNotEmpty) ...[
          const SizedBox(height: 8),
          Builder(builder: (_) {
            final w = projectedWeightG(weights, profile!.targetDate!);
            return Text('On ${_fmt.format(DateTime.parse(profile.targetDate!))}: about ${fmtKg(w)}, '
                'BMI ${bmi(w, profile.heightCm).toStringAsFixed(1)}');
          }),
        ],
        const Divider(height: 32),
        Text('Last 14 days', style: text.titleMedium),
        if (proteinAvg != null) Text('Protein, 7-day average: $proteinAvg g'),
        SizedBox(
          height: 160,
          child: BarChart(BarChartData(
            minY: 0,
            // An explicit range: with every bar at 0, fl_chart has no scale to work from.
            maxY: ([target ?? 0, ...kcal.values, 500].reduce((a, b) => a > b ? a : b) * 1.15),
            titlesData: const FlTitlesData(show: false),
            gridData: const FlGridData(show: false),
            extraLinesData: target == null
                ? null
                : ExtraLinesData(horizontalLines: [HorizontalLine(y: target.toDouble(), dashArray: [4, 4])]),
            barGroups: [
              for (var i = 13; i >= 0; i--)
                BarChartGroupData(x: 13 - i, barRods: [
                  BarChartRodData(toY: (kcal[ymd(now.subtract(Duration(days: i)))] ?? 0).toDouble(), width: 10),
                ]),
            ],
          )),
        ),
      ]),
    );
  }
}
