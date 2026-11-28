import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/food.dart';
import '../../providers.dart';

const _meals = ['breakfast', 'lunch', 'snacks', 'dinner'];

/// Calories and protein eaten today against the targets. Over target is plain information, never red.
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
    final text = Theme.of(context).textTheme;
    final neutral = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: Text(DateFormat('EEE d MMM').format(now))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('$eaten kcal eaten', style: text.headlineMedium),
        if (target != null) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: target == 0 ? 0 : (eaten / target).clamp(0, 1).toDouble(), minHeight: 8),
          const SizedBox(height: 8),
          Text(eaten > target ? '${eaten - target} kcal over' : '${target - eaten} kcal left', style: neutral),
          Text('Target $target kcal', style: neutral),
        ],
        const SizedBox(height: 8),
        Text(proteinTarget == null ? 'Protein $protein g' : 'Protein $protein of $proteinTarget g'),
        const Divider(height: 32),
        if (entries.isEmpty) const Text('Nothing logged yet today. Open Log to add a meal.'),
        for (final m in _meals)
          if (entries.any((e) => e.meal == m)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text(m[0].toUpperCase() + m.substring(1), style: text.titleMedium),
            ),
            for (final e in entries.where((e) => e.meal == m))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(e.items.map((i) => i.name).join(', ')),
                subtitle: Text('${e.totals.kcal} kcal · ${e.totals.proteinG} g protein'),
                trailing: IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => ref.read(repoProvider).deleteEntry(ref.read(uidProvider)!, e.id),
                ),
              ),
          ],
      ]),
    );
  }
}
