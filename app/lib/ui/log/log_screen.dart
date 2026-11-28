import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../ai/image_prep.dart';
import '../../ai/meal_reader.dart';
import '../../domain/food.dart';
import '../../providers.dart';

const kOffline = 'Photo logging needs a connection. Add it by hand below, or log it later.';
const kUnreadable = "Couldn't read that plate, add it by hand.";

/// Photo, text or manual logging. Nothing is saved until the person taps Save or Add by hand.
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

  @override
  void dispose() {
    _text.dispose();
    _manualName.dispose();
    _manualKcal.dispose();
    super.dispose();
  }

  Future<void> _read(Future<List<FoodItem>> Function(MealReader r) ask, String source) async {
    final uid = ref.read(uidProvider)!;
    final today = ymd(ref.read(clockProvider)());
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      // The quota transaction needs the server, so a timeout here means we're offline.
      final ok = await ref.read(repoProvider).takeAiCall(uid, today).timeout(const Duration(seconds: 10));
      if (!ok) {
        setState(() => _message = '40 photo logs used today, add by hand.');
        return;
      }
      final items = await ask(ref.read(readerProvider));
      if (!mounted) return;
      await _save(items, source);
    } on MealReadError {
      setState(() => _message = kUnreadable);
    } on SocketException {
      setState(() => _message = kOffline);
    } on TimeoutException {
      setState(() => _message = kOffline);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _photo(bool camera) async {
    final raw = await ref.read(photoPickerProvider)(camera);
    if (raw == null) return;
    await _read((r) async => r.fromImage(await prepareImage(raw)), 'photo');
  }

  Future<void> _save(List<FoodItem> items, String source) async {
    final now = ref.read(clockProvider)();
    await ref.read(repoProvider).addEntry(
          ref.read(uidProvider)!,
          MealEntry(id: '', date: ymd(now), meal: mealForTime(now), source: source, items: items, createdAtMs: now.millisecondsSinceEpoch),
        );
    if (mounted) setState(() => _message = 'Saved.');
  }

  Future<void> _manual() async {
    final name = _manualName.text.trim();
    final kcal = int.tryParse(_manualKcal.text.trim()) ?? 0;
    if (name.isEmpty || kcal <= 0 || kcal > 5000) {
      setState(() => _message = 'Enter a name and calories.');
      return;
    }
    await _save([FoodItem(name: name, portionText: '', grams: 0, kcal: kcal, proteinG: 0, carbsG: 0, fatG: 0)], 'manual');
    _manualName.clear();
    _manualKcal.clear();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Log a meal')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                    onPressed: _busy ? null : () => _photo(true), icon: const Icon(Icons.photo_camera), label: const Text('Take photo')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _photo(false), icon: const Icon(Icons.photo), label: const Text('From gallery')),
              ),
            ]),
            const SizedBox(height: 16),
            TextField(key: const Key('describe'), controller: _text, decoration: const InputDecoration(labelText: 'Or describe it, e.g. 2 aloo paratha with curd')),
            TextButton(
              onPressed: _busy || _text.text.trim().isEmpty ? null : () => _read((r) => r.fromText(_text.text.trim()), 'text'),
              child: const Text('Read description'),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_message!)),
            const Divider(height: 32),
            Text('Manual entry', style: Theme.of(context).textTheme.titleMedium),
            TextField(key: const Key('manualName'), controller: _manualName, decoration: const InputDecoration(labelText: 'Food')),
            TextField(
                key: const Key('manualKcal'),
                controller: _manualKcal,
                decoration: const InputDecoration(labelText: 'kcal'),
                keyboardType: TextInputType.number),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _manual, child: const Text('Add by hand')),
          ]),
        ),
      );
}
