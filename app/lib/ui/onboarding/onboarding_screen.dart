import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/body.dart';
import '../../domain/units.dart';

const _bandLabel = {'under': 'Underweight', 'normal': 'Normal', 'overweight': 'Overweight', 'obese': 'Obese'};
const _activityLabel = {
  Activity.sedentary: 'Mostly sitting',
  Activity.light: 'Light exercise 1–3 days a week',
  Activity.moderate: 'Moderate exercise 3–5 days a week',
  Activity.active: 'Hard exercise 6–7 days a week',
  Activity.veryActive: 'Physical job or training twice a day',
};
final _dateFmt = DateFormat('d MMM yyyy');

String _ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// Sex, age, height, weight, goal and pace in; BMI, daily target and goal date out.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.today, required this.onDone});

  /// Local date as yyyy-mm-dd.
  final String today;
  final void Function(Profile) onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _birthYear = TextEditingController();
  final _heightCm = TextEditingController();
  final _heightFt = TextEditingController();
  final _heightIn = TextEditingController();
  final _weight = TextEditingController();
  final _goal = TextEditingController();
  var _sex = Sex.male;
  var _activity = Activity.moderate;
  var _rate = 500;
  var _imperial = false;
  String? _targetDate;
  String? _error;
  Profile? _result;

  @override
  void dispose() {
    for (final c in [_birthYear, _heightCm, _heightFt, _heightIn, _weight, _goal]) {
      c.dispose();
    }
    super.dispose();
  }

  int _grams(TextEditingController c) {
    final v = double.tryParse(c.text.trim()) ?? 0;
    return _imperial ? gramsFromLb(v) : (v * 1000).round();
  }

  int get _height => _imperial
      ? cmFromFtIn(int.tryParse(_heightFt.text.trim()) ?? 0, int.tryParse(_heightIn.text.trim()) ?? 0)
      : int.tryParse(_heightCm.text.trim()) ?? 0;

  void _continue() {
    final year = DateTime.parse(widget.today).year;
    final birthYear = int.tryParse(_birthYear.text.trim()) ?? 0;
    final p = Profile(
      sex: _sex,
      birthYear: birthYear,
      heightCm: _height,
      weightG: _grams(_weight),
      goalWeightG: _grams(_goal),
      activity: _activity,
      ratePerWeekG: _rate,
      targetDate: _targetDate,
    );
    var error = birthYear < 1900 || birthYear > year ? 'Enter the year you were born.' : validateGoal(p);
    if (error == null && _targetDate != null) {
      // A target date sets the pace; planTargets caps it if that pace is unsafe.
      final days = DateTime.parse(_targetDate!).difference(DateTime.parse(widget.today)).inDays;
      if (days <= 0) {
        error = 'Pick a target date after today.';
      } else {
        p.ratePerWeekG = ((p.goalWeightG - p.weightG).abs() * 7 / days).ceil();
      }
    }
    setState(() {
      _error = error;
      _result = error == null ? p : null;
    });
  }

  Future<void> _pickDate() async {
    final today = DateTime.parse(widget.today);
    final d = await showDatePicker(
      context: context,
      initialDate: today.add(const Duration(days: 90)),
      firstDate: today.add(const Duration(days: 1)),
      lastDate: today.add(const Duration(days: 365 * 3)),
    );
    if (d != null) setState(() => _targetDate = _ymd(d));
  }

  Widget _num(String key, TextEditingController c, String label) => TextField(
        key: Key(key),
        controller: c,
        decoration: InputDecoration(labelText: label),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      );

  @override
  Widget build(BuildContext context) {
    final w = _imperial ? 'lb' : 'kg';
    return Scaffold(
      appBar: AppBar(title: Text(_result == null ? 'About you' : 'Your plan')),
      body: _result != null
          ? _Result(key: const Key('result'), profile: _result!, today: widget.today, onDone: widget.onDone,
              onBack: () => setState(() => _result = null))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SegmentedButton<Sex>(
                  segments: const [
                    ButtonSegment(value: Sex.male, label: Text('Male')),
                    ButtonSegment(value: Sex.female, label: Text('Female')),
                  ],
                  selected: {_sex},
                  onSelectionChanged: (s) => setState(() => _sex = s.first),
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('cm / kg')),
                    ButtonSegment(value: true, label: Text('ft / lb')),
                  ],
                  selected: {_imperial},
                  onSelectionChanged: (s) => setState(() => _imperial = s.first),
                ),
                _num('birthYear', _birthYear, 'Year of birth'),
                if (_imperial)
                  Row(children: [
                    Expanded(child: _num('heightFt', _heightFt, 'Height, ft')),
                    const SizedBox(width: 12),
                    Expanded(child: _num('heightIn', _heightIn, 'in')),
                  ])
                else
                  _num('height', _heightCm, 'Height, cm'),
                _num('weight', _weight, 'Current weight, $w'),
                _num('goal', _goal, 'Goal weight, $w'),
                const SizedBox(height: 12),
                DropdownButtonFormField<Activity>(
                  initialValue: _activity,
                  decoration: const InputDecoration(labelText: 'Activity'),
                  items: [
                    for (final a in Activity.values) DropdownMenuItem(value: a, child: Text(_activityLabel[a]!)),
                  ],
                  onChanged: (a) => setState(() => _activity = a!),
                ),
                const SizedBox(height: 12),
                Text('Pace', style: Theme.of(context).textTheme.labelLarge),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 250, label: Text('0.25 kg/wk')),
                    ButtonSegment(value: 500, label: Text('0.5 kg/wk')),
                    ButtonSegment(value: 750, label: Text('0.75 kg/wk')),
                  ],
                  selected: {_rate},
                  onSelectionChanged: (s) => setState(() {
                    _rate = s.first;
                    _targetDate = null;
                  }),
                ),
                TextButton(
                  onPressed: _pickDate,
                  child: Text(_targetDate == null
                      ? 'Or pick a target date (optional)'
                      : 'Target date: ${_dateFmt.format(DateTime.parse(_targetDate!))}'),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                FilledButton(onPressed: _continue, child: const Text('Continue')),
              ]),
            ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({super.key, required this.profile, required this.today, required this.onDone, required this.onBack});
  final Profile profile;
  final String today;
  final void Function(Profile) onDone;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final b = bmi(p.weightG, p.heightCm);
    final targets = planTargets(p, DateTime.parse(today).year);
    final text = Theme.of(context).textTheme;
    final diff = (p.goalWeightG - p.weightG).abs();
    String? goalDate;
    if (targets != null && diff > 0 && targets.ratePerWeekG > 0) {
      final days = (diff / targets.ratePerWeekG * 7).ceil();
      goalDate = _dateFmt.format(DateTime.parse(today).add(Duration(days: days)));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('BMI ${b.toStringAsFixed(1)}', style: text.headlineMedium),
        Text(_bandLabel[bmiBand(b)]!, style: text.titleMedium),
        const SizedBox(height: 4),
        Text('Asian cut-offs: 18.5–22.9 is the normal range.', style: text.bodySmall),
        const Divider(height: 32),
        if (targets == null)
          const Text('You are under 18, so PlateWise won\'t set a calorie target. You can still log meals and weight. '
              'Talk to a doctor before changing how you eat.')
        else ...[
          Text('${targets.kcal} kcal a day', style: text.headlineSmall),
          Text('Protein: ${targets.proteinG} g a day'),
          const SizedBox(height: 12),
          if (goalDate != null) Text('Goal ${fmtKg(p.goalWeightG)} by $goalDate'),
          if (targets.limited)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'That pace would go below a safe intake or lose more than 1% of your weight a week, '
                'so the plan is slower. Earliest safe date: '
                '${_dateFmt.format(DateTime.parse(earliestSafeDate(p, today)))}.',
              ),
            ),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: () => onDone(p), child: const Text('Start logging')),
        TextButton(onPressed: onBack, child: const Text('Change answers')),
      ]),
    );
  }
}
