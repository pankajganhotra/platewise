import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../ai/image_prep.dart';
import '../../ai/meal_reader.dart';
import '../../data/repo.dart';
import '../../domain/food.dart';
import '../../providers.dart';

const kOffline = 'Photo logging needs a connection. Add it by hand below, or log it later.';
const kUnreadable = "Couldn't read that plate, add it by hand.";
const kQuotaUsed = '40 photo logs used today, add by hand.';
const _meals = ['breakfast', 'lunch', 'snacks', 'dinner'];
const _factors = {'½×': 0.5, '1×': 1.0, '1.5×': 1.5, '2×': 2.0};

String _cap(String s) => s[0].toUpperCase() + s.substring(1);

/// Photo, text, recent or manual logging. Read items go to a review list first; nothing is saved until Save.
class LogScreen extends ConsumerStatefulWidget {
  const LogScreen({super.key});

  @override
  ConsumerState<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends ConsumerState<LogScreen> {
  final _text = TextEditingController();
  final _manualName = TextEditingController();
  final _manualKcal = TextEditingController();
  String? _message;
  bool _busy = false;

  // Review: originals, the chosen portion factor per item, and where they came from.
  List<FoodItem>? _base;
  List<double> _factor = [];
  String _source = 'photo';
  String? _meal;

  @override
  void dispose() {
    _text.dispose();
    _manualName.dispose();
    _manualKcal.dispose();
    super.dispose();
  }

  DateTime get _now => ref.read(clockProvider)();
  String get _uid => ref.read(uidProvider)!;

  List<FoodItem> get _items => [for (var i = 0; i < (_base?.length ?? 0); i++) scaleItem(_base![i], _factor[i])];

  bool _quotaUsed(Map<String, dynamic>? user) =>
      user?['aiDay'] == ymd(_now) && ((user?['aiCount'] as num?) ?? 0) >= kAiCallsPerDay;

  Future<bool> _consent() async {
    if (ref.read(userDocProvider).value?['aiConsentAt'] != null) return true;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Before your first photo', style: Theme.of(c).textTheme.titleLarge),
          const SizedBox(height: 12),
          const Text('PlateWise sends the photo or description to Google Gemini to read the food. The photo is shrunk '
              'and its location data removed on your phone first, and PlateWise does not keep it. On Gemini\'s free '
              'tier Google may use what is sent to improve its models. You can always add food by hand instead.'),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('I agree')),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Not now')),
        ]),
      ),
    );
    if (ok != true) return false;
    await ref.read(repoProvider).setAiConsent(_uid);
    return true;
  }

  Future<void> _read(Future<List<FoodItem>> Function(MealReader r) ask, String source) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      // The quota transaction needs the server, so a timeout here means we're offline.
      final ok = await ref.read(repoProvider).takeAiCall(_uid, ymd(_now)).timeout(const Duration(seconds: 10));
      if (!ok) {
        setState(() => _message = kQuotaUsed);
        return;
      }
      final items = await ask(ref.read(readerProvider));
      if (!mounted) return;
      setState(() {
        _base = items;
        _factor = List.filled(items.length, 1.0);
        _source = source;
        _meal = mealForTime(_now);
      });
    } on MealReadError {
      setState(() => _message = kUnreadable);
    } on SocketException {
      setState(() => _message = kOffline);
    } on TimeoutException {
      setState(() => _message = kOffline);
    } catch (e) {
      // firebase_ai wraps network failures (http ClientException around a SocketException).
      final offline = RegExp('SocketException|ClientException|Failed host lookup|Network', caseSensitive: false).hasMatch('$e');
      setState(() => _message = offline ? kOffline : kUnreadable);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _photo(bool camera) async {
    if (!await _consent()) return;
    final raw = await ref.read(photoPickerProvider)(camera);
    if (raw == null) return;
    await _read((r) async => r.fromImage(await prepareImage(raw)), 'photo');
  }

  Future<void> _describe() async {
    final text = _text.text.trim();
    if (text.isEmpty || !await _consent()) return;
    await _read((r) => r.fromText(text), 'text');
  }

  Future<void> _add(List<FoodItem> items, String source, {String? meal}) async {
    final now = _now;
    ref.read(repoProvider).addEntry(
          _uid,
          MealEntry(
              id: '', date: ymd(now), meal: meal ?? mealForTime(now), source: source, items: items, createdAtMs: now.millisecondsSinceEpoch),
        );
    if (mounted) setState(() => _message = 'Saved.');
  }

  Future<void> _saveReview() async {
    final items = _items;
    if (items.isEmpty) return;
    await _add(items, _source, meal: _meal);
    _discard();
  }

  void _discard() => setState(() {
        _base = null;
        _factor = [];
      });

  Future<void> _manual() async {
    final name = _manualName.text.trim();
    final kcal = int.tryParse(_manualKcal.text.trim()) ?? 0;
    if (name.isEmpty || kcal <= 0 || kcal > 5000) {
      setState(() => _message = 'Enter a name and calories.');
      return;
    }
    final item = FoodItem(name: name, portionText: '', grams: 0, kcal: kcal, proteinG: 0, carbsG: 0, fatG: 0);
    _manualName.clear();
    _manualKcal.clear();
    if (_base != null) {
      // While reviewing, a hand-added item joins the list instead of saving on its own.
      setState(() {
        _base = [..._base!, item];
        _factor = [..._factor, 1.0];
      });
      return;
    }
    await _add([item], 'manual');
  }

  Future<void> _rename(int i) async {
    final name = await showDialog<String>(context: context, builder: (_) => _RenameDialog(_base![i].name));
    if (name != null && name.isNotEmpty) setState(() => _base![i].name = name);
  }

  Widget _review(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = _items;
    final total = items.fold(0, (s, i) => s + i.kcal);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < items.length; i++)
        Container(
          key: (items[i].confidence ?? 1) < 0.5 ? Key('low-$i') : null,
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: (items[i].confidence ?? 1) < 0.5 ? scheme.tertiaryContainer : scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: InkWell(
                  onTap: () => _rename(i),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(items[i].name, style: Theme.of(context).textTheme.titleMedium),
                    Text([
                      if (items[i].portionText.isNotEmpty) items[i].portionText,
                      '${items[i].kcal} kcal',
                      '${items[i].proteinG} g protein',
                      if ((items[i].confidence ?? 1) < 0.5) 'not sure, check this',
                    ].join(' · ')),
                  ]),
                ),
              ),
              IconButton(key: Key('delete-$i'), tooltip: 'Remove', icon: const Icon(Icons.close), onPressed: () => setState(() {
                    _base = [..._base!]..removeAt(i);
                    _factor = [..._factor]..removeAt(i);
                  })),
            ]),
            Wrap(spacing: 6, children: [
              for (final f in _factors.entries)
                ChoiceChip(
                  label: Text(f.key),
                  selected: _factor[i] == f.value,
                  onSelected: (_) => setState(() => _factor[i] = f.value),
                ),
            ]),
          ]),
        ),
      Text('Total $total kcal', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        initialValue: _meal,
        decoration: const InputDecoration(labelText: 'Meal'),
        items: [for (final m in _meals) DropdownMenuItem(value: m, child: Text(_cap(m)))],
        onChanged: (m) => setState(() => _meal = m),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: OutlinedButton(key: const Key('discard'), onPressed: _discard, child: const Text('Discard'))),
        const SizedBox(width: 12),
        Expanded(child: FilledButton(onPressed: items.isEmpty ? null : _saveReview, child: const Text('Save'))),
      ]),
    ]);
  }

  Widget _again(MealEntry e, Set<String> favIds) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(e.items.map((i) => i.name).join(', ')),
        subtitle: Text('${e.totals.kcal} kcal'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            tooltip: favIds.contains(e.id) ? 'Remove from favourites' : 'Add to favourites',
            icon: Icon(favIds.contains(e.id) ? Icons.star : Icons.star_border),
            onPressed: () => ref.read(repoProvider).toggleFavourite(_uid, e),
          ),
          TextButton(
            onPressed: () => _add([for (final i in e.items) FoodItem.fromMap(i.toMap())], 'recent'),
            child: const Text('Add again'),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userDocProvider).value;
    final quotaUsed = _quotaUsed(user);
    final canAsk = !_busy && !quotaUsed;
    final favs = ref.watch(favouritesProvider).value ?? const [];
    final favIds = {for (final f in favs) f.id};
    final seen = <String>{};
    final recents = [
      for (final e in ref.watch(recentsProvider).value ?? const <MealEntry>[])
        if (seen.add(e.items.map((i) => i.name).join('|'))) e
    ];
    final message = quotaUsed ? kQuotaUsed : _message;
    return Scaffold(
      appBar: AppBar(title: const Text('Log a meal')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                  onPressed: canAsk ? () => _photo(true) : null, icon: const Icon(Icons.photo_camera), label: const Text('Take photo')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                  onPressed: canAsk ? () => _photo(false) : null, icon: const Icon(Icons.photo), label: const Text('From gallery')),
            ),
          ]),
          const SizedBox(height: 16),
          TextField(
            key: const Key('describe'),
            controller: _text,
            decoration: const InputDecoration(labelText: 'Or describe it, e.g. 2 aloo paratha with curd'),
            onChanged: (_) => setState(() {}),
          ),
          TextButton(onPressed: canAsk && _text.text.trim().isNotEmpty ? _describe : null, child: const Text('Read description')),
          if (_busy) const LinearProgressIndicator(),
          if (message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(message)),
          if (_base != null) ...[const SizedBox(height: 8), _review(context)],
          const Divider(height: 32),
          Text('Manual entry', style: Theme.of(context).textTheme.titleMedium),
          TextField(key: const Key('manualName'), controller: _manualName, decoration: const InputDecoration(labelText: 'Food')),
          TextField(
              key: const Key('manualKcal'),
              controller: _manualKcal,
              decoration: const InputDecoration(labelText: 'kcal'),
              keyboardType: TextInputType.number),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _manual, child: Text(_base == null ? 'Add by hand' : 'Add to this meal')),
          if (favs.isNotEmpty) ...[
            const Divider(height: 32),
            Text('Favourites', style: Theme.of(context).textTheme.titleMedium),
            for (final e in favs) _again(e, favIds),
          ],
          if (recents.isNotEmpty) ...[
            const Divider(height: 32),
            Text('Recent', style: Theme.of(context).textTheme.titleMedium),
            for (final e in recents) _again(e, favIds),
          ],
        ]),
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog(this.name);
  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _c = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(controller: _c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, _c.text.trim()), child: const Text('OK')),
        ],
      );
}
