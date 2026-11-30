import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/food.dart';
import '../../providers.dart';
import '../kit/tokens.dart';
import '../kit/widgets.dart';

const _meals = ['breakfast', 'lunch', 'snacks', 'dinner'];
const _mealIcons = {
  'breakfast': Icons.free_breakfast_outlined,
  'lunch': Icons.lunch_dining_outlined,
  'snacks': Icons.cookie_outlined,
  'dinner': Icons.dinner_dining_outlined,
};

String _cap(String m) => m[0].toUpperCase() + m.substring(1);
final _n = NumberFormat.decimalPattern();

/// Calories and macros eaten today against the targets. Over target is plain information, never red.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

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

    final heroLabel = target == null
        ? '$eaten kilocalories eaten'
        : eaten > target
            ? '$eaten of $target kilocalories, ${eaten - target} kcal over'
            : '$eaten of $target kilocalories, ${target - eaten} remaining';

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(PwSpace.gutter, PwSpace.lg, PwSpace.gutter, PwSpace.xl), children: [
          Semantics(header: true, child: Text(DateFormat('EEEE, d MMM').format(now), style: text.headlineMedium)),
          const SizedBox(height: PwSpace.lg),
          PwCard(
            radius: PwRadius.xl,
            padding: const EdgeInsets.all(PwSpace.gutter),
            child: Column(children: [
              Semantics(
                container: true,
                label: heroLabel,
                child: ExcludeSemantics(
                  child: Column(children: [
                    if (target != null) ...[
                      CalorieRing(eaten: eaten, target: target),
                      const SizedBox(height: PwSpace.md),
                      Text('${_n.format(eaten)} eaten · target ${_n.format(target)}', style: muted),
                    ] else ...[
                      Text('Eaten', style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
                      Text(_n.format(eaten), style: text.displayLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text('kcal', style: muted),
                    ],
                  ]),
                ),
              ),
              const SizedBox(height: PwSpace.xl),
              Row(children: [
                Expanded(child: MacroBar(label: 'Protein', grams: protein, target: proteinTarget, color: macro.protein)),
                const SizedBox(width: PwSpace.sm),
                Expanded(child: MacroBar(label: 'Carbs', grams: carbs, color: macro.carbs)),
                const SizedBox(width: PwSpace.sm),
                Expanded(child: MacroBar(label: 'Fat', grams: fat, color: macro.fat)),
              ]),
            ]),
          ),
          const SizedBox(height: PwSpace.xl),
          Semantics(header: true, child: Text('Meals', style: text.titleLarge)),
          const SizedBox(height: PwSpace.sm),
          if (entries.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: PwSpace.sm),
              child: Text('Nothing logged yet today. Open Log to add a meal.', style: muted),
            ),
          ],
          for (final m in _meals) ...[
            _MealCard(meal: m, entries: [for (final e in entries) if (e.meal == m) e]),
            const SizedBox(height: PwSpace.md),
          ],
        ]),
      ),
    );
  }
}

class _MealCard extends ConsumerWidget {
  const _MealCard({required this.meal, required this.entries});
  final String meal;
  final List<MealEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final name = _cap(meal);
    if (entries.isEmpty) {
      return PwCard(
        padding: const EdgeInsets.symmetric(horizontal: PwSpace.lg, vertical: PwSpace.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(children: [
            Icon(Icons.add, color: s.onSurfaceVariant),
            const SizedBox(width: PwSpace.md),
            Expanded(child: Text('Add ${meal.toLowerCase()}', style: text.titleMedium?.copyWith(color: s.onSurfaceVariant))),
          ]),
        ),
      );
    }
    final subtotal = entries.fold(0, (a, e) => a + e.totals.kcal);
    return PwCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: s.primaryContainer, shape: BoxShape.circle),
            child: Icon(_mealIcons[meal], color: s.onPrimaryContainer, size: 22),
          ),
          const SizedBox(width: PwSpace.md),
          Expanded(child: Semantics(header: true, child: Text(name, style: text.titleMedium))),
          Text('$subtotal kcal',
              style: text.titleMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
        const SizedBox(height: PwSpace.sm),
        for (final e in entries) _FoodRow(entry: e),
      ]),
    );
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
                    Text(entry.items.map((i) => i.name).join(', '), style: text.bodyLarge),
                    Text('${entry.totals.proteinG} g protein',
                        style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant, fontFeatures: tabular)),
                  ]),
                ),
                const SizedBox(width: PwSpace.md),
                Text('${entry.totals.kcal} kcal', style: text.bodyMedium?.copyWith(fontFeatures: tabular)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
