import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

/// "Fresh Plate" colour roles (design system v1). App-local until tvc_core ships TvcPalette (TVCA-62).
/// "Steel thali" palettes (TVC-206). Ground, raised, ink, muted, hairline and one methi accent.
const _light = TvcPalette(
  brightness: Brightness.light,
  primary: Color(0xFF1D6B47),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFDCEBE2),
  onPrimaryContainer: Color(0xFF15201A),
  secondary: Color(0xFFB35619),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFFFE6D3),
  onSecondaryContainer: Color(0xFF4A230A),
  surface: Color(0xFFEEF0EE),
  surfaceContainerLow: Color(0xFFFFFFFF),
  surfaceContainerHigh: Color(0xFFD5DAD6),
  onSurface: Color(0xFF15201A),
  onSurfaceVariant: Color(0xFF55605A),
  outline: Color(0xFF9AA39E),
  outlineVariant: Color(0xFFD5DAD6),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  positive: Color(0xFF1D6B47),
  info: Color(0xFF2563A8),
);

const _dark = TvcPalette(
  brightness: Brightness.dark,
  primary: Color(0xFF74D3A6),
  onPrimary: Color(0xFF06281A),
  primaryContainer: Color(0xFF15352A),
  onPrimaryContainer: Color(0xFFE8ECE9),
  secondary: Color(0xFFFFB784),
  onSecondary: Color(0xFF3A1B05),
  secondaryContainer: Color(0xFF5A2E0F),
  onSecondaryContainer: Color(0xFFFFE6D3),
  surface: Color(0xFF0E1210),
  surfaceContainerLow: Color(0xFF181D1A),
  surfaceContainerHigh: Color(0xFF2A322E),
  onSurface: Color(0xFFE8ECE9),
  onSurfaceVariant: Color(0xFFA3ADA7),
  outline: Color(0xFF5B625E),
  outlineVariant: Color(0xFF2A322E),
  error: Color(0xFFF2B8B5),
  onError: Color(0xFF601410),
  positive: Color(0xFF74D3A6),
  info: Color(0xFF8DB8F0),
);

ColorScheme pwScheme(Brightness b) => (b == Brightness.dark ? _dark : _light).colorScheme;

/// Steel gradient stops for the plate and katoris (light, dark).
List<Color> pwSteel(Brightness b) => b == Brightness.dark
    ? const [Color(0xFF5B625E), Color(0xFF343A37), Color(0xFF232826)]
    : const [Color(0xFFF7F8F7), Color(0xFFC5CCC8), Color(0xFF9AA39E)];

/// Macro colours (protein, carbs, fat). Always shown with a label and grams, never colour alone.
({Color protein, Color carbs, Color fat}) pwMacroColors(Brightness b) => b == Brightness.dark
    ? (protein: const Color(0xFFFFB784), carbs: const Color(0xFFF2C265), fat: const Color(0xFF8DB8F0))
    : (protein: const Color(0xFFC2410C), carbs: const Color(0xFFB7791F), fat: const Color(0xFF2563A8));

/// Spacing (4pt grid) and radii.
abstract final class PwSpace {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, gutter = 20.0;
}

abstract final class PwRadius {
  static const sm = 10.0, md = 16.0, lg = 24.0, xl = 32.0;
}

ThemeData pwTheme(Brightness b) {
  final base = tvcTheme(b == Brightness.dark ? _dark : _light, displayFamily: pwDisplay);
  // Body copy >= 16px (the tvc_core default is 14 for bodyMedium).
  return base.copyWith(textTheme: base.textTheme.copyWith(bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 16)));
}

const pwDisplay = 'Fraunces';

/// Fraunces display style: wght 560, opsz 96, SOFT 60, WONK 0, tabular lining figures.
TextStyle pwDisplayStyle(BuildContext context, double size, {double? height}) =>
    (Theme.of(context).textTheme.titleLarge ?? const TextStyle()).copyWith(
      fontSize: size,
      height: height ?? 1.1,
      fontWeight: FontWeight.w600,
      color: Theme.of(context).colorScheme.onSurface,
      fontVariations: const [FontVariation('wght', 560), FontVariation('opsz', 96), FontVariation('SOFT', 60), FontVariation('WONK', 0)],
      fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()],
    );
