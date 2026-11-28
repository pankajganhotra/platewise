import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';

import '../domain/food.dart';
import 'model.dart';
import 'prompt.dart';

class MealReadError implements Exception {
  MealReadError(this.reason);
  final String reason;
  @override
  String toString() => 'MealReadError: $reason';
}

abstract class MealReader {
  Future<List<FoodItem>> fromImage(Uint8List jpeg);
  Future<List<FoodItem>> fromText(String text);
}

/// Model reply → items. Anything malformed or implausible throws [MealReadError] so nothing is saved.
List<FoodItem> parseMealJson(String raw) {
  final Object? doc;
  try {
    doc = jsonDecode(raw);
  } on FormatException {
    throw MealReadError('not JSON');
  }
  final items = doc is Map ? doc['items'] : null;
  if (items is! List || items.isEmpty) throw MealReadError('no items');
  return [
    for (final i in items) _item(i),
  ];
}

FoodItem _item(Object? i) {
  if (i is! Map) throw MealReadError('item is not an object');
  int n(String k) {
    final v = i[k];
    if (v is! num || v.isNaN || v < 0) throw MealReadError('bad $k');
    return v.round();
  }

  final name = i['name'];
  if (name is! String || name.trim().isEmpty) throw MealReadError('missing name');
  final item = FoodItem(
    name: name.trim(),
    portionText: (i['portion_text'] as Object?)?.toString() ?? '',
    grams: n('grams'),
    kcal: n('kcal'),
    proteinG: n('protein_g'),
    carbsG: n('carbs_g'),
    fatG: n('fat_g'),
    confidence: (i['confidence'] is num) ? (i['confidence'] as num).toDouble().clamp(0, 1).toDouble() : null,
  );
  if (item.kcal <= 0 || item.kcal > 3000) throw MealReadError('kcal out of range: ${item.kcal}');
  if (item.grams <= 0 || item.grams > 2000) throw MealReadError('grams out of range: ${item.grams}');
  return item;
}

class GeminiMealReader implements MealReader {
  GeminiMealReader([GenerativeModel? model])
      : _model = model ??
            FirebaseAI.googleAI().generativeModel(
              model: kGeminiModel,
              systemInstruction: Content.system(kMealPrompt),
              generationConfig: GenerationConfig(responseMimeType: 'application/json', responseSchema: kMealSchema),
            );

  final GenerativeModel _model;

  Future<List<FoodItem>> _ask(List<Part> parts) async {
    final res = await _model.generateContent([Content.multi(parts)]);
    final text = res.text;
    if (text == null) throw MealReadError('empty reply');
    return parseMealJson(text);
  }

  @override
  Future<List<FoodItem>> fromImage(Uint8List jpeg) =>
      _ask([const TextPart('Read the food on this plate.'), InlineDataPart('image/jpeg', jpeg)]);

  @override
  Future<List<FoodItem>> fromText(String text) => _ask([TextPart('Read this meal: $text')]);
}
