import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/ui/kit/tokens.dart';

double _lum(Color c) {
  double f(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double ratio(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  for (final b in Brightness.values) {
    test('text pairs meet 4.5:1 (${b.name})', () {
      final s = pwScheme(b);
      final pairs = {
        'onSurface/surface': (s.onSurface, s.surface),
        'onSurface/card': (s.onSurface, s.surfaceContainerLow),
        'onSurfaceVariant/surface': (s.onSurfaceVariant, s.surface),
        'onSurfaceVariant/card': (s.onSurfaceVariant, s.surfaceContainerLow),
        'onPrimary/primary': (s.onPrimary, s.primary),
        'onPrimaryContainer/primaryContainer': (s.onPrimaryContainer, s.primaryContainer),
        'onSecondaryContainer/secondaryContainer': (s.onSecondaryContainer, s.secondaryContainer),
        'secondary/card': (s.secondary, s.surfaceContainerLow),
        'onSurface/wash': (s.onSurface, s.primaryContainer),
        'primary/surface': (s.primary, s.surface),
      };
      pairs.forEach((name, p) => expect(ratio(p.$1, p.$2), greaterThanOrEqualTo(4.5), reason: name));
    });

    test('graphics meet 3:1 (${b.name})', () {
      final s = pwScheme(b);
      final m = pwMacroColors(b);
      for (final (name, c) in [('primary', s.primary), ('secondary', s.secondary), ('protein', m.protein), ('carbs', m.carbs), ('fat', m.fat)]) {
        expect(ratio(c, s.surfaceContainerLow), greaterThanOrEqualTo(3), reason: '$name on card');
      }
    });
  }
}
