import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/body.dart';
import '../../domain/projection.dart';
import '../../domain/units.dart';
import '../../providers.dart';
import '../kit/tokens.dart';
import '../kit/widgets.dart';

final _fmt = DateFormat('d MMM yyyy');

String _scaleText(Projection p) => switch (p) {
      OnCourse(:final date) => 'From your scale: ${_fmt.format(DateTime.parse(date))}',
      NeedMoreData() => 'Need more weigh-ins: at least 5 across 10 days to project a date from your scale.',
      NotOnCourse() => 'From your scale: not on course at this pace.',
    };

String _logText(Projection p) => switch (p) {
      OnCourse(:final date) => 'From your log: ${_fmt.format(DateTime.parse(date))}',
      NeedMoreData() => 'Log at least 7 days in two weeks to project a date from your food log.',
      NotOnCourse() => 'From your log: not on course at this pace.',
    };

const _tabular = [FontFeature.tabularFigures()];

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  int _rangeDays = 14;

  Future<void> _openLogSheet(String today, int? currentG) async {
    final g = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(PwRadius.xl))),
      builder: (_) => _LogWeightSheet(initialG: currentG),
    );
    if (g == null) return;
    await ref.read(repoProvider).setWeight(ref.read(uidProvider)!, today, g);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final today = ymd(now);
    final from14 = ymd(now.subtract(const Duration(days: 13)));
    final profile = ref.watch(profileProvider).value;
    final weights = ref.watch(weightsProvider).value ?? const <String, int>{};
    final entries = ref.watch(rangeProvider((from14, today))).value ?? const [];
    final targets = ref.watch(userDocProvider).value?['targets'] as Map?;
    final target = (targets?['kcal'] as num?)?.toInt();
    final proteinTarget = (targets?['proteinG'] as num?)?.toInt();
    final text = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;

    final kcal = <String, int>{};
    final protein = <String, int>{};
    for (final e in entries) {
      kcal[e.date] = (kcal[e.date] ?? 0) + e.totals.kcal;
      protein[e.date] = (protein[e.date] ?? 0) + e.totals.proteinG;
    }
    final last7 = [for (var i = 0; i < 7; i++) ymd(now.subtract(Duration(days: i)))].where(protein.containsKey).toList();
    final proteinAvg = last7.isEmpty ? null : (last7.map((d) => protein[d]!).reduce((a, b) => a + b) / last7.length).round();
    final kcalDays = kcal.values.where((v) => v > 0).toList();
    final kcalAvg = kcalDays.isEmpty ? null : (kcalDays.reduce((a, b) => a + b) / kcalDays.length).round();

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
    final shown = trend.length <= _rangeDays ? trend : trend.sublist(trend.length - _rangeDays);
    final weekDelta = trend.length > 7 ? (trend.last.$2 - trend[trend.length - 8].$2).round() : null;
    final toGo = current == null || profile == null ? null : (current - profile.goalWeightG).abs();

    final disagree = scale is OnCourse && log is OnCourse && diverges(scale, log);
    final weighIns = weights.length;

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(PwSpace.gutter, PwSpace.lg, PwSpace.gutter, PwSpace.xl), children: [
          Text('Progress', style: text.headlineMedium),
          const SizedBox(height: PwSpace.md),
          Wrap(spacing: PwSpace.sm, children: [
            for (final (label, days) in const [('2W', 14), ('1M', 30), ('3M', 90)])
              ChoiceChip(
                label: Text(label),
                selected: _rangeDays == days,
                onSelected: (_) => setState(() => _rangeDays = days),
              ),
          ]),
          const SizedBox(height: PwSpace.lg),
          if (current == null)
            PwCard(
              child: Column(children: [
                Text('Log your weight to see your trend', style: text.titleLarge, textAlign: TextAlign.center),
                const SizedBox(height: PwSpace.md),
                FilledButton.tonal(onPressed: () => _openLogSheet(today, null), child: const Text('Log weight')),
              ]),
            )
          else
            PwCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(fmtKg(current), style: text.displayMedium?.copyWith(fontFeatures: _tabular)),
                if (profile != null && toGo != null)
                  Text('Goal ${fmtKg(profile.goalWeightG)} · ${(toGo / 1000).toStringAsFixed(1)} to go',
                      style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant, fontFeatures: _tabular)),
                if (weekDelta != null) ...[
                  const SizedBox(height: PwSpace.sm),
                  _DeltaChip(deltaG: weekDelta),
                ],
                if (shown.length > 1) ...[
                  const SizedBox(height: PwSpace.lg),
                  _WeightChart(points: shown, goalKg: profile == null ? null : profile.goalWeightG / 1000),
                ],
                const SizedBox(height: PwSpace.md),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonal(onPressed: () => _openLogSheet(today, current), child: const Text('Log weight')),
                ),
              ]),
            ),
          const SizedBox(height: PwSpace.lg),
          if (minor)
            const _InfoBanner("You're under 18, so PlateWise doesn't project goal dates. Talk to a doctor before changing how you eat."),
          if (scale != null && log != null)
            PwCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _GoalRow(icon: Icons.monitor_weight_outlined, text: _scaleText(scale)),
                const SizedBox(height: PwSpace.md),
                _GoalRow(icon: Icons.restaurant_outlined, text: _logText(log)),
                if (scale is NeedMoreData) ...[
                  const SizedBox(height: PwSpace.md),
                  Text('$weighIns of 5 weigh-ins', style: text.labelMedium?.copyWith(color: s.onSurfaceVariant)),
                  const SizedBox(height: PwSpace.xs),
                  Row(children: [
                    for (var i = 0; i < 5; i++)
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(right: PwSpace.xs),
                        decoration: BoxDecoration(shape: BoxShape.circle, color: i < weighIns ? s.primary : s.primaryContainer),
                      ),
                  ]),
                ],
              ]),
            ),
          if (disagree) ...[
            const SizedBox(height: PwSpace.md),
            _InfoBanner(log.days < scale.days
                ? 'Your log suggests faster than the scale; portions may be underestimated.'
                : 'Your scale is moving faster than your log suggests; some of it may be water weight.'),
          ],
          if (profile?.targetDate != null && weights.isNotEmpty) ...[
            const SizedBox(height: PwSpace.md),
            Builder(builder: (_) {
              final w = projectedWeightG(weights, profile!.targetDate!);
              return _InfoBanner('On ${_fmt.format(DateTime.parse(profile.targetDate!))}: about ${fmtKg(w)}, '
                  'BMI ${bmi(w, profile.heightCm).toStringAsFixed(1)}');
            }),
          ],
          const SizedBox(height: PwSpace.lg),
          PwCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Calories', style: text.titleLarge),
              if (kcalAvg != null)
                Text('Average ${NumberFormat.decimalPattern().format(kcalAvg)} kcal',
                    style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant, fontFeatures: _tabular)),
              const SizedBox(height: PwSpace.lg),
              _CalorieChart(now: now, kcal: kcal, target: target),
            ]),
          ),
          const SizedBox(height: PwSpace.lg),
          PwCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Protein', style: text.titleLarge),
              Text('7-day average', style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
              const SizedBox(height: PwSpace.sm),
              if (proteinAvg == null)
                Text('No meals logged this week', style: text.bodyMedium)
              else ...[
                Text('$proteinAvg g', style: text.displayMedium?.copyWith(fontFeatures: _tabular)),
                const SizedBox(height: PwSpace.sm),
                MacroBar(label: 'Protein', grams: proteinAvg, target: proteinTarget, color: pwMacroColors(s.brightness).protein),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _DeltaChip extends StatelessWidget {
  const _DeltaChip({required this.deltaG});
  final int deltaG;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final kg = (deltaG / 1000).abs().toStringAsFixed(1);
    final sign = deltaG < 0 ? '−' : '+';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: PwSpace.md, vertical: PwSpace.xs),
      decoration: BoxDecoration(color: s.primaryContainer, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(deltaG < 0 ? Icons.arrow_downward : Icons.arrow_upward, size: 16, color: s.onPrimaryContainer),
        const SizedBox(width: PwSpace.xs),
        Flexible(
          child: Text('$sign$kg this week',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: s.onPrimaryContainer, fontFeatures: _tabular)),
        ),
      ]),
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: s.primary),
      const SizedBox(width: PwSpace.md),
      Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontFeatures: _tabular))),
    ]);
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(PwSpace.md),
      decoration: BoxDecoration(color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(PwRadius.md)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline, color: pwMacroColors(s.brightness).fat),
        const SizedBox(width: PwSpace.md),
        Expanded(child: Text(message, style: Theme.of(context).textTheme.bodyMedium)),
      ]),
    );
  }
}

class _WeightChart extends StatelessWidget {
  const _WeightChart({required this.points, required this.goalKg});
  final List<(String, double)> points;
  final double? goalKg;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final label = Theme.of(context).textTheme.labelMedium?.copyWith(color: s.onSurfaceVariant, fontFeatures: _tabular);
    final ys = [for (final p in points) p.$2 / 1000, ?goalKg];
    final lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    final pad = math.max((hi - lo) * 0.15, 0.5);
    final first = DateTime.parse(points.first.$1);
    final lastIdx = points.length - 1;
    return Semantics(
      label: 'Weight trend, ${points.length} days, from ${(points.first.$2 / 1000).toStringAsFixed(1)} to '
          '${(points.last.$2 / 1000).toStringAsFixed(1)} kilograms',
      child: ExcludeSemantics(
        child: SizedBox(
          height: 180,
          child: LineChart(LineChartData(
            minY: lo - pad,
            maxY: hi + pad,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: (hi - lo + 2 * pad) / 2,
              getDrawingHorizontalLine: (_) => FlLine(color: s.outlineVariant, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              bottomTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  getTitlesWidget: (v, meta) => (v == meta.min || v == meta.max)
                      ? const SizedBox.shrink()
                      : Text(v.toStringAsFixed(0), style: label),
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipItems: (spots) => [
                  for (final t in spots)
                    LineTooltipItem(
                      '${DateFormat('d MMM').format(first.add(Duration(days: t.x.toInt())))}\n${t.y.toStringAsFixed(1)} kg',
                      Theme.of(context).textTheme.labelMedium!.copyWith(color: s.onPrimary),
                    ),
                ],
              ),
            ),
            extraLinesData: goalKg == null
                ? null
                : ExtraLinesData(horizontalLines: [
                    HorizontalLine(
                      y: goalKg!,
                      color: s.outline,
                      strokeWidth: 1.5,
                      dashArray: [6, 4],
                      label: HorizontalLineLabel(show: true, alignment: Alignment.topRight, labelResolver: (_) => 'Goal', style: label),
                    ),
                  ]),
            lineBarsData: [
              LineChartBarData(
                spots: [for (var i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i].$2 / 1000)],
                isCurved: true,
                color: s.primary,
                barWidth: 2.5,
                dotData: FlDotData(
                  show: true,
                  checkToShowDot: (spot, _) => spot.x == lastIdx,
                  getDotPainter: (_, _, _, _) =>
                      FlDotCirclePainter(radius: 5, color: s.primary, strokeWidth: 3, strokeColor: s.primaryContainer),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [s.primary.withValues(alpha: 0.18), s.primary.withValues(alpha: 0)],
                  ),
                ),
              ),
            ],
          )),
        ),
      ),
    );
  }
}

class _CalorieChart extends StatelessWidget {
  const _CalorieChart({required this.now, required this.kcal, required this.target});
  final DateTime now;
  final Map<String, int> kcal;
  final int? target;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final label = Theme.of(context).textTheme.labelMedium?.copyWith(color: s.onSurfaceVariant);
    final days = [for (var i = 13; i >= 0; i--) now.subtract(Duration(days: i))];
    return Semantics(
      label: 'Calories for the last 14 days${target == null ? '' : ', target $target kilocalories'}',
      child: ExcludeSemantics(
        child: SizedBox(
          height: 180,
          child: BarChart(BarChartData(
            minY: 0,
            // An explicit range: with every bar at 0, fl_chart has no scale to work from.
            maxY: ([target ?? 0, ...kcal.values, 500].reduce((a, b) => a > b ? a : b) * 1.15),
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: false),
            barTouchData: BarTouchData(enabled: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  getTitlesWidget: (v, _) =>
                      Text(DateFormat('E').format(days[v.toInt()]).substring(0, 1), style: label),
                ),
              ),
            ),
            extraLinesData: target == null
                ? null
                : ExtraLinesData(horizontalLines: [
                    HorizontalLine(
                      y: target!.toDouble(),
                      color: s.outline,
                      strokeWidth: 1.5,
                      dashArray: [4, 4],
                      label: HorizontalLineLabel(
                          show: true,
                          alignment: Alignment.topLeft,
                          labelResolver: (_) => 'Target ${NumberFormat.decimalPattern().format(target)}',
                          style: label),
                    ),
                  ]),
            barGroups: [
              for (var i = 0; i < days.length; i++)
                BarChartGroupData(x: i, barRods: [
                  () {
                    final v = kcal[ymd(days[i])] ?? 0;
                    return BarChartRodData(
                      toY: v.toDouble(),
                      width: 12,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      color: i == days.length - 1
                          ? s.primary
                          : (target != null && v > target!)
                              ? s.secondary
                              : s.primaryContainer,
                    );
                  }(),
                ]),
            ],
          )),
        ),
      ),
    );
  }
}

class _LogWeightSheet extends StatefulWidget {
  const _LogWeightSheet({this.initialG});
  final int? initialG;

  @override
  State<_LogWeightSheet> createState() => _LogWeightSheetState();
}

class _LogWeightSheetState extends State<_LogWeightSheet> {
  late final TextEditingController _c;
  bool _lb = false;

  @override
  void initState() {
    super.initState();
    _c = TextEditingController(text: widget.initialG == null ? '' : (widget.initialG! / 1000).toStringAsFixed(1));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _setUnit(bool lb) {
    final v = double.tryParse(_c.text.trim());
    if (v != null) _c.text = (lb ? v * 2.2046226 : v / 2.2046226).toStringAsFixed(1);
    setState(() => _lb = lb);
  }

  int? get _grams {
    final v = double.tryParse(_c.text.trim());
    if (v == null) return null;
    final g = _lb ? gramsFromLb(v) : (v * 1000).round();
    return g < 20000 || g > 400000 ? null : g;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(PwSpace.gutter, 0, PwSpace.gutter, PwSpace.xl + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Log weight', style: text.titleLarge),
        const SizedBox(height: PwSpace.lg),
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: false, label: Text('kg')), ButtonSegment(value: true, label: Text('lb'))],
          selected: {_lb},
          onSelectionChanged: (v) => _setUnit(v.first),
        ),
        const SizedBox(height: PwSpace.lg),
        TextField(
          key: const Key('weighIn'),
          controller: _c,
          autofocus: true,
          textAlign: TextAlign.center,
          style: text.displayMedium?.copyWith(fontFeatures: _tabular),
          decoration: InputDecoration(suffixText: _lb ? 'lb' : 'kg'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: PwSpace.lg),
        SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: _grams == null ? null : () => Navigator.pop(context, _grams), child: const Text('Save')),
        ),
      ]),
    );
  }
}
