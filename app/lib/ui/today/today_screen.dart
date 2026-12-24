import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/food.dart';
import '../../providers.dart';
import '../kit/tokens.dart';
import '../kit/thali.dart';
import '../kit/widgets.dart';

const _meals = ['breakfast', 'lunch', 'dinner', 'snacks'];

String _cap(String m) => m[0].toUpperCase() + m.substring(1);
final _n = NumberFormat.decimalPattern();

String _greeting(DateTime t) => t.hour < 12 ? 'Good morning' : t.hour < 17 ? 'Good afternoon' : 'Good evening';

/// Calories and macros eaten today against the targets. Over target is plain information, never red.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key, this.onAdd});

  /// Opens Log for [meal].
  final void Function(String meal)? onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final today = ymd(now);
    final entries = ref.watch(dayProvider(today)).value ?? const <MealEntry>[];
    final targets = ref.watch(userDocProvider).value?['targets'] as Map?;
    final target = (targets?['kcal'] as num?)?.toInt();
    final proteinTarget = (targets?['proteinG'] as num?)?.toInt();
    final eaten = entries.fold(0, (s, e) => s + e.totals.kcal);
    final protein = entries.fold(0, (s, e) => s + e.totals.proteinG);
    final carbs = entries.fold(0, (s, e) => s + e.totals.carbsG);
    final fat = entries.fold(0, (s, e) => s + e.totals.fatG);
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;
    final macro = pwMacroColors(theme.brightness);
    final muted = text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    final big = MediaQuery.textScalerOf(context).scale(16) >= 24; // 150%+ text: stack instead of squeezing

    final logged = [for (final m in _meals) if (entries.any((e) => e.meal == m)) m];
    final left = target == null ? null : (target - eaten).abs();
    final heroLabel = target == null
        ? '${_n.format(eaten)} kilocalories eaten'
        : eaten > target
            ? '${_n.format(left)} kcal over ${_n.format(target)}.'
            : '${_n.format(left)} kcal left of ${_n.format(target)}.';
    final loggedLabel = logged.isEmpty ? ' Nothing logged yet.' : ' ${logged.map(_cap).join(' and ')} logged.';
    final numStyle = pwDisplayStyle(context, 64, height: 1);
    final caption = target == null
        ? 'kcal eaten'
        : eaten > target
            ? 'kcal over'
            : 'kcal left of ${_n.format(target)}';
    final centre = [
      FittedBox(fit: BoxFit.scaleDown, child: Text(_n.format(target == null ? eaten : left), style: numStyle)),
      Text(caption, textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: scheme.onSurface)),
    ];
    final plate = big ? 280.0 : 350.0;
    final next = _meals.firstWhere((m) => !logged.contains(m), orElse: () => 'snacks');

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(PwSpace.gutter, PwSpace.lg, PwSpace.gutter, 120), children: [
          Text(DateFormat('EEEE, d MMM').format(now), style: muted),
          Semantics(header: true, child: Text(_greeting(now), style: pwDisplayStyle(context, 34))),
          const SizedBox(height: PwSpace.md),
          Semantics(
            container: true,
            label: heroLabel + loggedLabel,
            child: ExcludeSemantics(
              child: Column(children: [
                Center(
                  child: ThaliHero(
                    size: plate,
                    progress: target == null || target == 0 ? 0 : eaten / target,
                    slots: [for (final m in _meals) logged.contains(m) ? thaliMealFood[m] : null],
                    child: big ? null : Center(child: Padding(padding: const EdgeInsets.only(top: 56), child: Column(mainAxisSize: MainAxisSize.min, children: centre))),
                  ),
                ),
                if (big) ...[const SizedBox(height: PwSpace.md), ...centre],
              ]),
            ),
          ),
          const SizedBox(height: PwSpace.xl),
          if (big) ...[
            MacroBar(label: 'Protein', grams: protein, target: proteinTarget, color: macro.protein),
            const SizedBox(height: PwSpace.lg),
            MacroBar(label: 'Carbs', grams: carbs, color: macro.carbs),
            const SizedBox(height: PwSpace.lg),
            MacroBar(label: 'Fat', grams: fat, color: macro.fat),
          ] else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: MacroBar(label: 'Protein', grams: protein, target: proteinTarget, color: macro.protein)),
              const SizedBox(width: PwSpace.lg),
              Expanded(child: MacroBar(label: 'Carbs', grams: carbs, color: macro.carbs)),
              const SizedBox(width: PwSpace.lg),
              Expanded(child: MacroBar(label: 'Fat', grams: fat, color: macro.fat)),
            ]),
          const SizedBox(height: PwSpace.xl),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: PwSpace.lg),
              child: Text('Nothing logged yet today. Add a meal to fill your plate.', style: muted),
            ),
          for (final m in _meals)
            if (logged.contains(m)) ...[
              _Meal(meal: m, entries: [for (final e in entries) if (e.meal == m) e]),
              const PwDivider(),
              const SizedBox(height: PwSpace.lg),
            ],
          PwCapsule(
            label: '+ Add $next',
            primary: false,
            dashed: true,
            height: 52,
            onPressed: onAdd == null ? null : () => onAdd!(next),
          ),
        ]),
      ),
    );
  }
}

class _Meal extends StatelessWidget {
  const _Meal({required this.meal, required this.entries});
  final String meal;
  final List<MealEntry> entries;

  @override
  Widget build(BuildContext context) {
    final subtotal = entries.fold(0, (a, e) => a + e.totals.kcal);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Semantics(header: true, child: Text(_cap(meal), style: pwDisplayStyle(context, 22)))),
        const SizedBox(width: PwSpace.md),
        Text('$subtotal kcal', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
      ]),
      for (final e in entries) _FoodRow(entry: e),
    ]);
  }
}

/// Swipe left to delete, with an Undo snackbar. Long-press offers Delete for assistive tech.
class _FoodRow extends ConsumerWidget {
  const _FoodRow({required this.entry});
  final MealEntry entry;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(repoProvider);
    final uid = ref.read(uidProvider)!;
    final messenger = ScaffoldMessenger.of(context);
    await repo.deleteEntry(uid, entry.id);
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text('Removed from ${_cap(entry.meal)}'),
        action: SnackBarAction(label: 'Undo', onPressed: () => repo.addEntry(uid, entry)),
      ));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final tabular = const [FontFeature.tabularFigures()];
    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _delete(context, ref),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: PwSpace.lg),
        color: s.secondaryContainer,
        child: Icon(Icons.delete_outline, color: s.onSecondaryContainer),
      ),
      child: Semantics(
        customSemanticsActions: {const CustomSemanticsAction(label: 'Delete'): () => _delete(context, ref)},
        child: InkWell(
          onLongPress: () => showModalBottomSheet<void>(
            context: context,
            builder: (c) => SafeArea(
              child: ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete'),
                onTap: () {
                  Navigator.pop(c);
                  _delete(context, ref);
                },
              ),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: PwSpace.sm),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(entry.items.map((i) => i.name).join(', '), style: text.bodyLarge?.copyWith(fontSize: 16)),
                    Text('${entry.totals.proteinG} g protein',
                        style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant, fontFeatures: tabular)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
