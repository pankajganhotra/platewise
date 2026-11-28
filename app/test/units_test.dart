import 'package:flutter_test/flutter_test.dart';
import 'package:platewise/domain/units.dart';

void main() {
  test('5 ft 9 in → 175 cm', () => expect(cmFromFtIn(5, 9), 175));
  test('154.3 lb → about 70 kg in grams', () {
    expect(gramsFromLb(154.3), inInclusiveRange(69980, 70000));
  });
  test('fmtKg', () => expect(fmtKg(72450), '72.5 kg'));
}
