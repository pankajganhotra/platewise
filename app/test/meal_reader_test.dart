import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:platewise/ai/image_prep.dart';
import 'package:platewise/ai/meal_reader.dart';

String fx(String name) => File('test/fixtures/$name.json').readAsStringSync();

void main() {
  test('a good plate parses into 4 items, roti first', () {
    final items = parseMealJson(fx('plate_ok'));
    expect(items, hasLength(4));
    expect(items.first.name, 'roti');
    expect(items.first.kcal, 240);
    expect(items[2].confidence, 0.4);
  });

  test('non-JSON, empty and absurd replies are rejected', () {
    for (final f in ['not_json', 'empty', 'absurd']) {
      expect(() => parseMealJson(fx(f)), throwsA(isA<MealReadError>()), reason: f);
    }
  });

  test('negative or oversized grams are rejected', () {
    expect(() => parseMealJson('{"items":[{"name":"dal","portion_text":"1 bowl","grams":-5,"kcal":100,"protein_g":1,"carbs_g":1,"fat_g":1}]}'),
        throwsA(isA<MealReadError>()));
    expect(() => parseMealJson('{"items":[{"name":"dal","portion_text":"1 bowl","grams":2500,"kcal":100,"protein_g":1,"carbs_g":1,"fat_g":1}]}'),
        throwsA(isA<MealReadError>()));
  });

  test('4000×3000 JPEG with GPS EXIF → 1024 long edge, no EXIF', () async {
    final src = img.Image(width: 4000, height: 3000);
    src.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
    src.exif.gpsIfd['GPSLatitude'] = img.IfdValueRational.list([img.Rational(28, 1), img.Rational(36, 1), img.Rational(0, 1)]);
    final raw = img.encodeJpg(src);
    expect(img.decodeJpgExif(raw)?.gpsIfd.isEmpty, isFalse, reason: 'fixture must carry GPS');

    final out = await prepareImage(raw);
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, 1024);
    expect(decoded.height, 768);
    final exif = img.decodeJpgExif(out);
    expect(exif == null || exif.isEmpty, isTrue);
  });
}
