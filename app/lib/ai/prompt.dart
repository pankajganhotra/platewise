import 'package:firebase_ai/firebase_ai.dart';

const kMealPrompt = '''
You read meals for a calorie tracker used in India. Identify each food on the plate or in the description.
For each item give:
- name: the common dish name (roti, dal tadka, jeera rice, paneer butter masala, curd).
- portion_text: the amount in English household units: piece, bowl, plate, glass, cup or tbsp (for example "2 pieces", "1 bowl", "1/2 plate").
- grams: estimated weight of that portion.
- kcal, protein_g, carbs_g, fat_g: for that portion, as cooked.
- confidence: 0 to 1, how sure you are of the dish and portion.
When frying, tadka, butter or a visible oil layer is likely, add a separate item named "Cooking oil/ghee" with your best estimate of the added fat, and do not count that fat again in the dishes.
Use typical Indian home-cooking recipes. If the image or text has no food, return an empty items list.
meal_guess: breakfast, lunch, snacks or dinner.
''';

final kMealSchema = Schema.object(properties: {
  'items': Schema.array(
    items: Schema.object(
      properties: {
        'name': Schema.string(),
        'portion_text': Schema.string(),
        'grams': Schema.integer(),
        'kcal': Schema.integer(),
        'protein_g': Schema.integer(),
        'carbs_g': Schema.integer(),
        'fat_g': Schema.integer(),
        'confidence': Schema.number(),
      },
      optionalProperties: ['confidence'],
    ),
  ),
  'meal_guess': Schema.enumString(enumValues: ['breakfast', 'lunch', 'snacks', 'dinner']),
}, optionalProperties: ['meal_guess']);
