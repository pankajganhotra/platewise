import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../ai/image_prep.dart';
import '../../ai/meal_reader.dart';
import '../../data/repo.dart';
import '../../domain/food.dart';
import '../../providers.dart';
import '../kit/tokens.dart';
import '../kit/widgets.dart';

const kOffline = 'Photo logging needs a connection. Add it by hand, or log it later.';
const kUnreadable = "Couldn't read that plate, add it by hand.";
const kQuotaUsed = '40 photo logs used today, add by hand.';
const _meals = ['breakfast', 'lunch', 'snacks', 'dinner'];
const _factors = {'½×': 0.5, '1×': 1.0, '1.5×': 1.5, '2×': 2.0};

String _cap(String s) => s[0].toUpperCase() + s.substring(1);

/// Photo, text, recent or manual logging. Read items go to a review list first; nothing is saved until Save.
class LogScreen extends ConsumerStatefulWidget {
  const LogScreen({super.key, this.meal});

  /// Pre-selected meal (from Today's "Add" button); defaults to the meal for the time of day.
  final String? meal;

  @override
  ConsumerState<LogScreen> createState() => _LogScreenState();
}

enum _Tab { recent, frequent, custom }

class _LogScreenState extends ConsumerState<LogScreen> {
  final _text = TextEditingController();
  String? _message;
  bool _busy = false;
  int _token = 0; // bumped by Cancel so a late reader result is ignored
  _Tab _tab = _Tab.recent;
  late String _meal;
  Uint8List? _thumb; // in memory only, never stored

  // Review: originals, the chosen portion factor per item, and where they came from.
  List<FoodItem>? _base;
  List<double> _factor = [];
  String _source = 'photo';

  @override
  void initState() {
    super.initState();
    _meal = widget.meal ?? mealForTime(ref.read(clockProvider)());
  }

  @override
  void dispose() {
    _text.dispose();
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
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(PwSpace.xl, 0, PwSpace.xl, PwSpace.xl),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Before your first photo', style: Theme.of(c).textTheme.titleLarge),
            const SizedBox(height: PwSpace.md),
            const _Bullet(Icons.send_outlined, 'PlateWise sends the photo or description to Google Gemini to read the food.'),
            const _Bullet(Icons.lock_outline, 'The photo is shrunk and its location data removed on your phone first. PlateWise does not keep it.'),
            const _Bullet(Icons.info_outline, "On Gemini's free tier Google may use what is sent to improve its models. You can always add food by hand instead."),
            const SizedBox(height: PwSpace.lg),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('I agree')),
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Not now')),
          ]),
        ),
      ),
    );
    if (ok != true) return false;
    await ref.read(repoProvider).setAiConsent(_uid);
    return true;
  }

  Future<void> _read(Future<List<FoodItem>> Function(MealReader r) ask, String source) async {
    final token = ++_token;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      // The quota transaction needs the server, so a timeout here means we're offline.
      final ok = await ref.read(repoProvider).takeAiCall(_uid, ymd(_now)).timeout(const Duration(seconds: 10));
      if (!ok) {
        if (token == _token) setState(() => _message = kQuotaUsed);
        return;
      }
      final items = await ask(ref.read(readerProvider));
      if (!mounted || token != _token) return;
      setState(() {
        _base = items;
        _factor = List.filled(items.length, 1.0);
        _source = source;
      });
    } on MealReadError {
      if (token == _token) setState(() => _message = kUnreadable);
    } on TimeoutException {
      if (token == _token) setState(() => _message = kOffline);
    } catch (e) {
      // firebase_ai wraps network failures (http ClientException around a SocketException).
      final offline = RegExp('SocketException|ClientException|Failed host lookup|Network', caseSensitive: false).hasMatch('$e');
      if (token == _token) setState(() => _message = offline ? kOffline : kUnreadable);
    } finally {
      if (mounted && token == _token) setState(() => _busy = false);
    }
  }

  void _cancel() => setState(() {
        _token++;
        _busy = false;
        _thumb = null;
      });

  Future<void> _photo(bool camera) async {
    if (!await _consent()) return;
    final raw = await ref.read(photoPickerProvider)(camera);
    if (raw == null) return;
    setState(() => _thumb = raw);
    await _read((r) async => r.fromImage(await prepareImage(raw)), 'photo');
    if (mounted && _base == null) setState(() => _thumb = null);
  }

  Future<void> _describe() async {
    final text = _text.text.trim();
    if (text.isEmpty || !await _consent()) return;
    await _read((r) => r.fromText(text), 'text');
  }

  String _add(List<FoodItem> items, String source) {
    final now = _now;
    return ref.read(repoProvider).addEntry(
          _uid,
          MealEntry(id: '', date: ymd(now), meal: _meal, source: source, items: items, createdAtMs: now.millisecondsSinceEpoch),
        );
  }

  /// One-tap add (recent / frequent / manual) with an Undo snackbar.
  void _quickAdd(List<FoodItem> items, String source) {
    final id = _add(items, source);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text('Added to ${_cap(_meal)}'),
        action: SnackBarAction(label: 'Undo', onPressed: () => ref.read(repoProvider).deleteEntry(_uid, id)),
      ));
  }

  Future<void> _saveReview() async {
    final items = _items;
    if (items.isEmpty) return;
    _add(items, _source);
    HapticFeedback.lightImpact();
    _discard();
    Navigator.of(context).maybePop();
  }

  void _discard() => setState(() {
        _base = null;
        _factor = [];
        _thumb = null;
      });

  Future<void> _manualSheet() async {
    final item = await showModalBottomSheet<FoodItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ManualSheet(),
    );
    if (item == null || !mounted) return;
    if (_base != null) {
      // While reviewing, a hand-added item joins the list instead of saving on its own.
      setState(() {
        _base = [..._base!, item];
        _factor = [..._factor, 1.0];
      });
      return;
    }
    _quickAdd([item], 'manual');
  }

  Future<void> _portionSheet(MealEntry e) async {
    final items = await showModalBottomSheet<List<FoodItem>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PortionSheet(entry: e, mealLabel: _cap(_meal)),
    );
    if (items != null && mounted) _quickAdd(items, 'recent');
  }

  Future<void> _rename(int i) async {
    final name = await showDialog<String>(context: context, builder: (_) => _RenameDialog(_base![i].name));
    if (name != null && name.isNotEmpty) setState(() => _base![i].name = name);
  }

  Widget _mealChips() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final m in _meals)
            Padding(
              padding: const EdgeInsets.only(right: PwSpace.sm),
              child: ChoiceChip(label: Text(_cap(m)), selected: _meal == m, onSelected: (_) => setState(() => _meal = m)),
            ),
        ]),
      );

  Widget _captureBlock(bool canAsk) {
    final s = Theme.of(context).colorScheme;
    final dark = s.brightness == Brightness.dark;
    final corner = BorderSide(color: s.primary, width: 3);
    Widget c(Alignment a, Border border, BorderRadius r) => Align(
        alignment: a,
        child: Container(width: 36, height: 36, decoration: BoxDecoration(border: border, borderRadius: r)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
        image: true,
        label: 'A steel thali',
        child: SizedBox(
          height: 320,
          child: Stack(alignment: Alignment.center, children: [
            Image.asset(dark ? 'assets/art/thali-dark.png' : 'assets/art/thali-light.png', width: 300, height: 300, cacheWidth: 600, excludeFromSemantics: true),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Stack(children: [
              c(Alignment.topLeft, Border(left: corner, top: corner), const BorderRadius.only(topLeft: Radius.circular(14))),
              c(Alignment.topRight, Border(right: corner, top: corner), const BorderRadius.only(topRight: Radius.circular(14))),
              c(Alignment.bottomLeft, Border(left: corner, bottom: corner), const BorderRadius.only(bottomLeft: Radius.circular(14))),
              c(Alignment.bottomRight, Border(right: corner, bottom: corner), const BorderRadius.only(bottomRight: Radius.circular(14))),
            ])),
          ]),
        ),
      ),
      const SizedBox(height: PwSpace.md),
      PwCapsule(label: 'Take photo', icon: Icons.photo_camera_outlined, onPressed: canAsk ? () => _photo(true) : null),
      const SizedBox(height: PwSpace.sm),
      PwCapsule(label: 'Choose from gallery', icon: Icons.photo_library_outlined, primary: false, onPressed: canAsk ? () => _photo(false) : null),
      const SizedBox(height: PwSpace.md),
      Text('Photos are read by AI and not stored.',
          textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
    ]);
  }

  Widget _searchField(bool canAsk) {
    final hasText = _text.text.trim().isNotEmpty;
    return TextField(
      key: const Key('describe'),
      controller: _text,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        filled: true,
        hintText: 'Search or describe, e.g. 2 aloo paratha with curd',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: hasText && canAsk
            ? IconButton(tooltip: 'Read description', icon: const Icon(Icons.auto_awesome), onPressed: _describe)
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
        fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
      ),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) {
        if (canAsk && _text.text.trim().contains(' ')) _describe();
      },
    );
  }

  Widget _banner(String message) {
    final s = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(PwSpace.lg),
      decoration: BoxDecoration(color: s.secondaryContainer, borderRadius: BorderRadius.circular(PwRadius.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, color: s.onSecondaryContainer),
          const SizedBox(width: PwSpace.md),
          Expanded(child: Text(message, style: TextStyle(color: s.onSecondaryContainer))),
        ]),
        const SizedBox(height: PwSpace.sm),
        Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _manualSheet, child: const Text('Add by hand'))),
      ]),
    );
  }

  Widget _busyCard() {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_thumb != null) _Thumb(_thumb!, shimmer: true) else const LinearProgressIndicator(),
      const SizedBox(height: PwSpace.md),
      Text('Reading your plate…', textAlign: TextAlign.center, style: text.titleMedium),
      TextButton(onPressed: _cancel, child: const Text('Cancel')),
    ]);
  }

  Widget _review() {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final items = _items;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_thumb != null) ...[_Thumb(_thumb!), const SizedBox(height: PwSpace.md)],
      for (var i = 0; i < items.length; i++) ...[
        Container(
          key: (items[i].confidence ?? 1) < 0.5 ? Key('low-$i') : null,
          padding: const EdgeInsets.fromLTRB(PwSpace.lg, PwSpace.sm, PwSpace.xs, PwSpace.md),
          decoration: BoxDecoration(
            color: (items[i].confidence ?? 1) < 0.5 ? s.secondaryContainer : s.surfaceContainerLow,
            borderRadius: BorderRadius.circular(PwRadius.md),
            border: Border.all(color: s.outlineVariant),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: InkWell(
                  onTap: () => _rename(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: PwSpace.sm),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(items[i].name, style: text.titleMedium),
                      Text([
                        if (items[i].portionText.isNotEmpty) items[i].portionText,
                        '${items[i].kcal} kcal',
                        '${items[i].proteinG} g protein',
                      ].join(' · '), style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
                      if ((items[i].confidence ?? 1) < 0.5)
                        Padding(
                          padding: const EdgeInsets.only(top: PwSpace.xs),
                          child: Row(children: [
                            Icon(Icons.info_outline, size: 16, color: s.onSecondaryContainer),
                            const SizedBox(width: PwSpace.xs),
                            Flexible(child: Text('Not sure, check this', style: text.labelMedium?.copyWith(color: s.onSecondaryContainer))),
                          ]),
                        ),
                    ]),
                  ),
                ),
              ),
              IconButton(
                  key: Key('delete-$i'),
                  tooltip: 'Remove',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                        _base = [..._base!]..removeAt(i);
                        _factor = [..._factor]..removeAt(i);
                      })),
            ]),
            Wrap(spacing: PwSpace.sm, children: [
              for (final f in _factors.entries)
                ChoiceChip(
                  label: Text(f.key),
                  selected: _factor[i] == f.value,
                  onSelected: (_) => setState(() => _factor[i] = f.value),
                ),
            ]),
          ]),
        ),
        const SizedBox(height: PwSpace.sm),
      ],
      Row(children: [
        Expanded(child: TextButton.icon(onPressed: _manualSheet, icon: const Icon(Icons.add), label: const Text('Add by hand'))),
        TextButton(key: const Key('discard'), onPressed: _discard, child: const Text('Discard')),
      ]),
    ]);
  }

  Widget _reviewBar() {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final items = _items;
    final kcal = items.fold(0, (a, i) => a + i.kcal);
    final protein = items.fold(0, (a, i) => a + i.proteinG);
    return Material(
      color: s.surfaceContainerLow,
      elevation: 3,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PwSpace.gutter, vertical: PwSpace.md),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('Total $kcal kcal', style: text.titleMedium),
                Text('$protein g protein', style: text.labelMedium?.copyWith(color: s.onSurfaceVariant)),
              ]),
            ),
            const SizedBox(width: PwSpace.md),
            Flexible(child: FilledButton(onPressed: items.isEmpty ? null : _saveReview, child: Text('Save to ${_cap(_meal)}', textAlign: TextAlign.center))),
          ]),
        ),
      ),
    );
  }

  String _names(MealEntry e) => e.items.map((i) => i.name).join(', ');

  Widget _row(MealEntry e, Set<String> favIds) {
    final s = Theme.of(context).colorScheme;
    final fav = favIds.contains(e.id);
    final portion = e.items.length == 1 && e.items.first.portionText.isNotEmpty ? '${e.items.first.portionText} · ' : '';
    return ListTile(
      contentPadding: const EdgeInsets.only(left: PwSpace.xs),
      minVerticalPadding: PwSpace.sm,
      title: Text(_names(e)),
      subtitle: Text('$portion${e.totals.kcal} kcal'),
      onTap: () => _portionSheet(e),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          tooltip: fav ? 'Remove from favourites' : 'Add to favourites',
          icon: Icon(fav ? Icons.star : Icons.star_border, color: fav ? s.secondary : s.onSurfaceVariant),
          onPressed: () => ref.read(repoProvider).toggleFavourite(_uid, e),
        ),
        IconButton.filledTonal(
          tooltip: 'Add 1×',
          icon: const Icon(Icons.add),
          onPressed: () => _quickAdd([for (final i in e.items) FoodItem.fromMap(i.toMap())], 'recent'),
        ),
      ]),
    );
  }

  List<MealEntry> _listFor(List<MealEntry> recents, List<MealEntry> favs) {
    final q = _text.text.trim().toLowerCase();
    bool match(MealEntry e) => q.isEmpty || _names(e).toLowerCase().contains(q);
    final byName = <String, List<MealEntry>>{};
    for (final e in recents) {
      byName.putIfAbsent(_names(e), () => []).add(e);
    }
    final unique = [for (final g in byName.values) g.first];
    final out = switch (_tab) {
      _Tab.recent => unique,
      _Tab.frequent => [
          ...favs,
          ...(byName.values.where((g) => g.length > 1).toList()..sort((a, b) => b.length.compareTo(a.length))).map((g) => g.first),
        ],
      _Tab.custom => [for (final e in unique) if (e.source == 'manual') e],
    };
    final seen = <String>{};
    return [for (final e in out) if (match(e) && seen.add(_names(e))) e];
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final user = ref.watch(userDocProvider).value;
    final quotaUsed = _quotaUsed(user);
    final canAsk = !_busy && !quotaUsed;
    final favs = ref.watch(favouritesProvider).value ?? const <MealEntry>[];
    final favIds = {for (final f in favs) f.id};
    final recents = ref.watch(recentsProvider).value ?? const <MealEntry>[];
    final message = quotaUsed ? kQuotaUsed : _message;
    final reviewing = _base != null;
    final rows = _listFor(recents, favs);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).maybePop()),
        title: const Text('Add food'),
      ),
      bottomNavigationBar: reviewing ? _reviewBar() : null,
      body: ListView(
        scrollCacheExtent: const ScrollCacheExtent.pixels(2000),
        padding: const EdgeInsets.fromLTRB(PwSpace.gutter, PwSpace.sm, PwSpace.gutter, PwSpace.xl),
        children: [
          if (!reviewing && !_busy) ...[
            Semantics(header: true, child: Text("What's on your plate?", style: pwDisplayStyle(context, 34))),
            const SizedBox(height: PwSpace.md),
          ],
          _mealChips(),
          const SizedBox(height: PwSpace.lg),
          if (_busy)
            _busyCard()
          else if (reviewing)
            _review()
          else ...[
            if (message != null) ...[_banner(message), const SizedBox(height: PwSpace.lg)],
            _captureBlock(canAsk),
            const SizedBox(height: PwSpace.lg),
            _searchField(canAsk),
            const SizedBox(height: PwSpace.md),
            Wrap(spacing: PwSpace.sm, children: [
              for (final (t, label) in [(_Tab.recent, 'Recent'), (_Tab.frequent, 'Frequent'), (_Tab.custom, 'Custom')])
                ChoiceChip(label: Text(label), selected: _tab == t, onSelected: (_) => setState(() => _tab = t)),
            ]),
            if (_tab == _Tab.custom)
              ListTile(
                contentPadding: const EdgeInsets.only(left: PwSpace.xs),
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Add by hand'),
                subtitle: const Text('Name, calories, protein'),
                onTap: _manualSheet,
              ),
            for (final e in rows) _row(e, favIds),
            if (rows.isEmpty && _tab != _Tab.custom)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: PwSpace.xl),
                child: Text(_tab == _Tab.recent ? 'Meals you log will show up here.' : 'Meals you log often will show up here.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ),
          ],
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: PwSpace.md),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: PwSpace.md),
          Expanded(child: Text(text)),
        ]),
      );
}

/// 16:9 rounded photo, optionally with a soft pulsing overlay while the plate is being read.
class _Thumb extends StatefulWidget {
  const _Thumb(this.bytes, {this.shimmer = false});
  final Uint8List bytes;
  final bool shimmer;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.shimmer && !MediaQuery.disableAnimationsOf(context)) {
      _c.repeat(reverse: true);
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Semantics(
      image: true,
      label: 'Your photo',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PwRadius.lg),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(fit: StackFit.expand, children: [
            Image.memory(widget.bytes, fit: BoxFit.cover, cacheWidth: 800, gaplessPlayback: true),
            if (widget.shimmer)
              AnimatedBuilder(
                animation: _c,
                builder: (_, _) => ColoredBox(color: s.surface.withValues(alpha: 0.15 + 0.35 * _c.value)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Portion stepper: − 1 + in half-portion steps, with live kcal and protein.
class _PortionSheet extends StatefulWidget {
  const _PortionSheet({required this.entry, required this.mealLabel});
  final MealEntry entry;
  final String mealLabel;

  @override
  State<_PortionSheet> createState() => _PortionSheetState();
}

class _PortionSheetState extends State<_PortionSheet> {
  var _f = 1.0;

  List<FoodItem> get _items => [for (final i in widget.entry.items) scaleItem(FoodItem.fromMap(i.toMap()), _f)];

  String get _label => _f == _f.roundToDouble() ? '${_f.round()}' : '$_f';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    final items = _items;
    final kcal = items.fold(0, (a, i) => a + i.kcal);
    final protein = items.fold(0, (a, i) => a + i.proteinG);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(PwSpace.xl, 0, PwSpace.xl, PwSpace.xl + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.entry.items.map((i) => i.name).join(', '), style: text.titleLarge),
          const SizedBox(height: PwSpace.lg),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton.filledTonal(
                tooltip: 'Less', icon: const Icon(Icons.remove), onPressed: _f > 0.5 ? () => setState(() => _f -= 0.5) : null),
            SizedBox(width: 96, child: Text('$_label×', textAlign: TextAlign.center, style: text.headlineMedium)),
            IconButton.filledTonal(
                tooltip: 'More', icon: const Icon(Icons.add), onPressed: _f < 5 ? () => setState(() => _f += 0.5) : null),
          ]),
          const SizedBox(height: PwSpace.md),
          Text('$kcal kcal · $protein g protein',
              textAlign: TextAlign.center, style: text.titleMedium?.copyWith(color: s.onSurfaceVariant)),
          const SizedBox(height: PwSpace.lg),
          FilledButton(onPressed: () => Navigator.pop(context, items), child: Text('Add to ${widget.mealLabel}')),
        ]),
      ),
    );
  }
}

class _ManualSheet extends StatefulWidget {
  const _ManualSheet();

  @override
  State<_ManualSheet> createState() => _ManualSheetState();
}

class _ManualSheetState extends State<_ManualSheet> {
  final _name = TextEditingController();
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  String? _nameError, _kcalError, _proteinError;
  final _nameFocus = FocusNode(), _kcalFocus = FocusNode(), _proteinFocus = FocusNode();

  @override
  void dispose() {
    _nameFocus.dispose();
    _kcalFocus.dispose();
    _proteinFocus.dispose();
    _name.dispose();
    _kcal.dispose();
    _protein.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final kcal = int.tryParse(_kcal.text.trim()) ?? 0;
    final proteinText = _protein.text.trim();
    final protein = int.tryParse(proteinText) ?? 0;
    final nameE = name.isEmpty ? 'Enter what you ate, like Dal and rice' : null;
    final kcalE = _kcal.text.trim().isEmpty
        ? 'Enter the calories, like 250'
        : (kcal <= 0 || kcal > 5000 ? 'Calories must be between 1 and 5000' : null);
    final proteinE = proteinText.isNotEmpty && int.tryParse(proteinText) == null ? 'Enter whole grams, like 12' : null;
    if (nameE != null || kcalE != null || proteinE != null) {
      setState(() {
        _nameError = nameE;
        _kcalError = kcalE;
        _proteinError = proteinE;
      });
      (nameE != null ? _nameFocus : kcalE != null ? _kcalFocus : _proteinFocus).requestFocus();
      return;
    }
    Navigator.pop(context, FoodItem(name: name, portionText: '', grams: 0, kcal: kcal, proteinG: protein, carbsG: 0, fatG: 0));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(PwSpace.xl, 0, PwSpace.xl, PwSpace.xl + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Add by hand', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: PwSpace.md),
            TextField(
                key: const Key('manualName'),
                controller: _name,
                focusNode: _nameFocus,
                onChanged: (_) => setState(() => _nameError = null),
                decoration: InputDecoration(labelText: 'Food', errorText: _nameError)),
            const SizedBox(height: PwSpace.sm),
            TextField(
                key: const Key('manualKcal'),
                controller: _kcal,
                focusNode: _kcalFocus,
                onChanged: (_) => setState(() => _kcalError = null),
                decoration: InputDecoration(labelText: 'kcal', errorText: _kcalError),
                keyboardType: TextInputType.number),
            const SizedBox(height: PwSpace.sm),
            TextField(
                key: const Key('manualProtein'),
                controller: _protein,
                focusNode: _proteinFocus,
                onChanged: (_) => setState(() => _proteinError = null),
                decoration: InputDecoration(labelText: 'Protein (g), optional', errorText: _proteinError),
                keyboardType: TextInputType.number),
            const SizedBox(height: PwSpace.lg),
            FilledButton(onPressed: _submit, child: const Text('Add')),
          ]),
        ),
      );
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
