import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/body.dart';
import '../../domain/units.dart';
import '../kit/tokens.dart';
import '../kit/widgets.dart';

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

enum _Goal { lose, maintain, gain }

const _goalCards = {
  _Goal.lose: (Icons.trending_down, 'Lose weight', 'Eat a little less, steadily'),
  _Goal.maintain: (Icons.balance, 'Stay where I am', 'Track what I eat'),
  _Goal.gain: (Icons.trending_up, 'Gain weight', 'Eat a little more, steadily'),
};
const _paceLabel = {250: '0.25 kg a week', 500: '0.5 kg a week', 750: '0.75 kg a week'};
const _paceHint = {250: 'Gentle', 500: 'Steady', 750: 'Faster'};
const _steps = ['Your goal', 'About you', 'Your body', 'Activity', 'Pace', 'Your plan'];

/// Six one-topic steps: goal, about you, body, activity, pace, then the plan reveal.
/// Sex, age, height, weight, goal and pace in; BMI, daily target and goal date out.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.today, required this.onDone, this.initial});

  /// Prefills the form when editing an existing profile.
  final Profile? initial;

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
  var _step = 0;
  var _goalKind = _Goal.lose;
  var _sex = Sex.male;
  var _activity = Activity.moderate;
  var _rate = 500;
  var _imperial = false;
  String? _targetDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in [_birthYear, _heightCm, _heightFt, _heightIn, _weight, _goal]) {
      c.addListener(() => setState(() {}));
    }
    final p = widget.initial;
    if (p == null) return;
    String kg(int g) => (g / 1000).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    _birthYear.text = '${p.birthYear}';
    _heightCm.text = '${p.heightCm}';
    _weight.text = kg(p.weightG);
    _goal.text = kg(p.goalWeightG);
    _sex = p.sex;
    _activity = p.activity;
    _rate = const [250, 500, 750].contains(p.ratePerWeekG) ? p.ratePerWeekG : 500;
    _targetDate = p.targetDate;
    _goalKind = p.goalWeightG == p.weightG ? _Goal.maintain : (p.goalWeightG > p.weightG ? _Goal.gain : _Goal.lose);
  }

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

  Profile _profile() {
    final weight = _grams(_weight);
    return Profile(
      sex: _sex,
      birthYear: int.tryParse(_birthYear.text.trim()) ?? 0,
      heightCm: _height,
      weightG: weight,
      goalWeightG: _goalKind == _Goal.maintain ? weight : _grams(_goal),
      activity: _activity,
      ratePerWeekG: _rate,
      targetDate: _targetDate,
    );
  }

  /// Error for the current step, or null when it can go on. Same rules as the old single form.
  String? _validate(Profile p) {
    final year = DateTime.parse(widget.today).year;
    switch (_step) {
      case 1:
        return p.birthYear < 1900 || p.birthYear > year ? 'Enter the year you were born.' : null;
      case 2:
        final e = validateGoal(p);
        if (e != null) return e;
        if (_goalKind == _Goal.lose && p.goalWeightG >= p.weightG) return 'Your goal weight should be below your weight.';
        if (_goalKind == _Goal.gain && p.goalWeightG <= p.weightG) return 'Your goal weight should be above your weight.';
        return null;
      case 4:
        if (_targetDate == null) return null;
        return DateTime.parse(_targetDate!).difference(DateTime.parse(widget.today)).inDays <= 0
            ? 'Pick a target date after today.'
            : null;
    }
    return null;
  }

  /// A target date sets the pace; planTargets caps it if that pace is unsafe.
  Profile _finalProfile() {
    final p = _profile();
    if (_targetDate != null) {
      final days = DateTime.parse(_targetDate!).difference(DateTime.parse(widget.today)).inDays;
      if (days > 0) p.ratePerWeekG = ((p.goalWeightG - p.weightG).abs() * 7 / days).ceil();
    }
    return p;
  }

  void _next() {
    final error = _validate(_profile());
    setState(() {
      _error = error;
      if (error == null) _step++;
    });
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _error = null;
      _step--;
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

  Widget _num(String key, TextEditingController c, String label, {bool big = false}) => TextField(
        key: Key(key),
        controller: c,
        style: big ? Theme.of(context).textTheme.headlineMedium : null,
        decoration: InputDecoration(labelText: label, filled: true, border: _fieldBorder(context)),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      );

  Widget _unitToggle() => SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('cm / kg')),
          ButtonSegment(value: true, label: Text('ft / lb')),
        ],
        selected: {_imperial},
        onSelectionChanged: (s) => setState(() => _imperial = s.first),
      );

  List<Widget> _stepBody(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final w = _imperial ? 'lb' : 'kg';
    switch (_step) {
      case 0:
        return [
          for (final g in _Goal.values)
            Padding(
              padding: const EdgeInsets.only(bottom: PwSpace.md),
              child: _OptionCard(
                key: Key('goal_${g.name}'),
                icon: _goalCards[g]!.$1,
                title: _goalCards[g]!.$2,
                subtitle: _goalCards[g]!.$3,
                selected: _goalKind == g,
                onTap: () => setState(() => _goalKind = g),
              ),
            ),
        ];
      case 1:
        return [
          Row(children: [
            for (final x in Sex.values)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: x == Sex.male ? PwSpace.md : 0),
                  child: _OptionCard(
                    key: Key('sex_${x.name}'),
                    icon: x == Sex.male ? Icons.male : Icons.female,
                    title: x == Sex.male ? 'Male' : 'Female',
                    selected: _sex == x,
                    onTap: () => setState(() => _sex = x),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: PwSpace.xl),
          _num('birthYear', _birthYear, 'Year of birth', big: true),
        ];
      case 2:
        final p = _profile();
        final b = p.heightCm > 0 && p.weightG > 0 ? bmi(p.weightG, p.heightCm) : null;
        return [
          Center(child: _unitToggle()),
          const SizedBox(height: PwSpace.lg),
          if (_imperial)
            Row(children: [
              Expanded(child: _num('heightFt', _heightFt, 'Height, ft')),
              const SizedBox(width: PwSpace.md),
              Expanded(child: _num('heightIn', _heightIn, 'in')),
            ])
          else
            _num('height', _heightCm, 'Height, cm'),
          const SizedBox(height: PwSpace.md),
          _num('weight', _weight, 'Current weight, $w'),
          if (_goalKind != _Goal.maintain) ...[
            const SizedBox(height: PwSpace.md),
            _num('goal', _goal, 'Goal weight, $w'),
          ],
          if (b != null)
            Padding(
              padding: const EdgeInsets.only(top: PwSpace.lg),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Chip(
                  key: const Key('bmiChip'),
                  avatar: const Icon(Icons.monitor_weight_outlined, size: 18),
                  label: Text('BMI ${b.toStringAsFixed(1)} · ${_bandLabel[bmiBand(b)]}'),
                  backgroundColor: s.primaryContainer,
                  side: BorderSide.none,
                ),
              ),
            ),
        ];
      case 3:
        return [
          for (final a in Activity.values)
            Padding(
              padding: const EdgeInsets.only(bottom: PwSpace.md),
              child: _OptionCard(
                key: Key('activity_${a.name}'),
                title: _activityLabel[a]!,
                selected: _activity == a,
                onTap: () => setState(() => _activity = a),
              ),
            ),
        ];
      default:
        final limited = planTargets(_finalProfile(), DateTime.parse(widget.today).year)?.limited ?? false;
        return [
          if (_goalKind == _Goal.maintain)
            Text('You are keeping your weight, so there is no pace to set.', style: text.bodyLarge)
          else ...[
            for (final r in const [250, 500, 750])
              Padding(
                padding: const EdgeInsets.only(bottom: PwSpace.md),
                child: _OptionCard(
                  key: Key('pace_$r'),
                  title: _paceLabel[r]!,
                  subtitle: _paceHint[r],
                  selected: _targetDate == null && _rate == r,
                  onTap: () => setState(() {
                    _rate = r;
                    _targetDate = null;
                  }),
                ),
              ),
            _OptionCard(
              key: const Key('paceDate'),
              icon: Icons.event,
              title: _targetDate == null ? 'Pick a target date' : 'Target date: ${_dateFmt.format(DateTime.parse(_targetDate!))}',
              subtitle: 'Optional. The date sets the pace.',
              selected: _targetDate != null,
              onTap: _pickDate,
            ),
            if (limited)
              const Padding(
                padding: EdgeInsets.only(top: PwSpace.lg),
                child: _InfoBanner('That pace would go below a safe intake or lose more than 1% of your weight a week, '
                    'so your plan will be slower.'),
              ),
          ],
        ];
    }
  }

  static const _help = [
    'We use this to set a pace that suits you.',
    'Used for your daily calorie estimate. Stays on your account.',
    'Used to work out your daily calories and BMI.',
    'Pick what fits an average week.',
    'You can change this any time in Settings.',
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    final reveal = _step == _steps.length - 1;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _back),
        title: Semantics(label: 'Step ${_step + 1} of ${_steps.length}', child: const SizedBox.shrink()),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            key: const Key('stepProgress'),
            value: (_step + 1) / _steps.length,
            backgroundColor: s.primaryContainer,
            color: s.primary,
            minHeight: 4,
          ),
        ),
      ),
      body: reveal
          ? _Plan(key: const Key('result'), profile: _finalProfile(), today: widget.today, onDone: widget.onDone)
          : SafeArea(
              child: Column(children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(PwSpace.gutter, PwSpace.lg, PwSpace.gutter, PwSpace.lg),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Semantics(header: true, child: Text(_steps[_step], style: text.headlineMedium)),
                      const SizedBox(height: PwSpace.sm),
                      Text(_help[_step], style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
                      const SizedBox(height: PwSpace.xl),
                      ..._stepBody(context),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: PwSpace.lg),
                          child: Text(_error!, key: const Key('stepError'), style: text.bodyMedium?.copyWith(color: s.error)),
                        ),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(PwSpace.gutter, PwSpace.sm, PwSpace.gutter, PwSpace.lg),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(shape: const StadiumBorder()),
                      onPressed: _next,
                      child: const Text('Continue'),
                    ),
                  ),
                ),
              ]),
            ),
    );
  }
}

InputBorder _fieldBorder(BuildContext context) =>
    OutlineInputBorder(borderRadius: BorderRadius.circular(PwRadius.sm), borderSide: BorderSide.none);

class _OptionCard extends StatelessWidget {
  const _OptionCard({super.key, required this.title, this.subtitle, this.icon, required this.selected, required this.onTap});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: subtitle == null ? title : '$title. $subtitle',
      child: ExcludeSemantics(
        child: Material(
          color: selected ? s.primaryContainer : s.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PwRadius.md),
            side: BorderSide(color: selected ? s.primary : s.outlineVariant, width: selected ? 2 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(PwRadius.md),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(PwSpace.lg),
              child: Row(children: [
                if (icon != null) ...[Icon(icon, color: selected ? s.onPrimaryContainer : s.onSurfaceVariant), const SizedBox(width: PwSpace.lg)],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: text.titleMedium?.copyWith(color: selected ? s.onPrimaryContainer : s.onSurface)),
                    if (subtitle != null)
                      Text(subtitle!, style: text.bodyMedium?.copyWith(color: selected ? s.onPrimaryContainer : s.onSurfaceVariant)),
                  ]),
                ),
                if (selected) Icon(Icons.check_circle, color: s.primary),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(PwSpace.lg),
      decoration: BoxDecoration(color: s.secondaryContainer, borderRadius: BorderRadius.circular(PwRadius.md)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline, color: s.onSecondaryContainer),
        const SizedBox(width: PwSpace.md),
        Expanded(child: Text(message, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: s.onSecondaryContainer))),
      ]),
    );
  }
}

/// Step 6: the plan reveal.
class _Plan extends StatelessWidget {
  const _Plan({super.key, required this.profile, required this.today, required this.onDone});
  final Profile profile;
  final String today;
  final void Function(Profile) onDone;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final s = Theme.of(context).colorScheme;
    final b = bmi(p.weightG, p.heightCm);
    final targets = planTargets(p, DateTime.parse(today).year);
    final text = Theme.of(context).textTheme;
    final diff = (p.goalWeightG - p.weightG).abs();
    String? goalDate;
    if (targets != null && diff > 0 && targets.ratePerWeekG > 0) {
      final days = (diff / targets.ratePerWeekG * 7).ceil();
      goalDate = _dateFmt.format(DateTime.parse(today).add(Duration(days: days)));
    }
    final animate = !MediaQuery.disableAnimationsOf(context);
    return SafeArea(
      child: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(PwSpace.gutter, PwSpace.lg, PwSpace.gutter, PwSpace.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(header: true, child: Text('Your plan', style: text.headlineMedium)),
              const SizedBox(height: PwSpace.lg),
              PwCard(
                child: targets == null
                    ? const Text('You are under 18, so PlateWise won\'t set a calorie target. You can still log meals and weight. '
                        'Talk to a doctor before changing how you eat.')
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text('Daily target', style: text.labelMedium?.copyWith(color: s.onSurfaceVariant)),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: animate ? 0 : targets.kcal.toDouble(), end: targets.kcal.toDouble()),
                          duration: animate ? const Duration(milliseconds: 600) : Duration.zero,
                          curve: Curves.easeOutCubic,
                          builder: (_, v, _) => Semantics(
                            label: '${targets.kcal} kcal a day',
                            child: ExcludeSemantics(
                              child: Text.rich(TextSpan(children: [
                                TextSpan(text: '${v.round()}', style: text.displayMedium?.copyWith(fontWeight: FontWeight.w800)),
                                TextSpan(text: ' kcal a day', style: text.titleMedium),
                              ])),
                            ),
                          ),
                        ),
                        const SizedBox(height: PwSpace.lg),
                        MacroBar(label: 'Protein', grams: targets.proteinG, target: targets.proteinG, color: pwMacroColors(s.brightness).protein),
                        if (goalDate != null) ...[
                          const SizedBox(height: PwSpace.lg),
                          Text('Goal ${fmtKg(p.goalWeightG)} by $goalDate', style: text.bodyLarge),
                        ],
                      ]),
              ),
              if (targets != null && targets.limited)
                Padding(
                  padding: const EdgeInsets.only(top: PwSpace.lg),
                  child: _InfoBanner(
                    'That pace would go below a safe intake or lose more than 1% of your weight a week, '
                    'so the plan is slower. Earliest safe date: '
                    '${_dateFmt.format(DateTime.parse(earliestSafeDate(p, today)))}.',
                  ),
                ),
              const SizedBox(height: PwSpace.lg),
              PwCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('BMI ${b.toStringAsFixed(1)}', style: text.titleLarge),
                  Text(_bandLabel[bmiBand(b)]!, style: text.titleMedium),
                  const SizedBox(height: PwSpace.xs),
                  Text('Asian cut-offs: 18.5–22.9 is the normal range.', style: text.bodySmall),
                ]),
              ),
              const SizedBox(height: PwSpace.lg),
              Text('Estimates only. PlateWise is not medical advice.', style: text.bodySmall?.copyWith(color: s.onSurfaceVariant)),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(PwSpace.gutter, PwSpace.sm, PwSpace.gutter, PwSpace.lg),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(shape: const StadiumBorder()),
              onPressed: () => onDone(p),
              child: const Text('Start tracking'),
            ),
          ),
        ),
      ]),
    );
  }
}
