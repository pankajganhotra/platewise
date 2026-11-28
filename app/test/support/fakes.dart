import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:image/image.dart' as img;
import 'package:platewise/ai/meal_reader.dart';
import 'package:platewise/domain/food.dart';
import 'package:platewise/providers.dart';

class FakeReader implements MealReader {
  FakeReader({this.items = const [], this.error});
  final List<FoodItem> items;
  final Object? error;
  int calls = 0;

  Future<List<FoodItem>> _go() async {
    calls++;
    if (error != null) throw error!;
    return [for (final i in items) FoodItem.fromMap(i.toMap())];
  }

  @override
  Future<List<FoodItem>> fromImage(Uint8List jpeg) => _go();
  @override
  Future<List<FoodItem>> fromText(String text) => _go();
}

final tinyJpeg = Uint8List.fromList(img.encodeJpg(img.Image(width: 8, height: 8)));

List<Override> overrides(FakeFirebaseFirestore db, MealReader reader, {String today = '2026-12-01'}) => [
      dbProvider.overrideWithValue(db),
      uidProvider.overrideWithValue('u1'),
      readerProvider.overrideWithValue(reader),
      clockProvider.overrideWithValue(() => DateTime.parse('${today}T13:00:00')),
      photoPickerProvider.overrideWithValue((_) async => tinyJpeg),
    ];

/// Lets real async work (image isolate, fake Firestore) finish, then rebuilds.
Future<void> settleReal(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    // Advance the fake clock too, so sheets, dialogs and route transitions finish animating.
    await t.pump(const Duration(milliseconds: 100));
  }
}
