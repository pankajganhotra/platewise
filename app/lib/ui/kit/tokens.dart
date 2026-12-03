import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

/// "Fresh Plate" colour roles (design system v1). App-local until tvc_core ships TvcPalette (TVCA-62).
const _light = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF1F6B4A),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFD7F0E2),
  onPrimaryContainer: Color(0xFF0A2E1D),
  secondary: Color(0xFFB85C1E),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFFFE6D3),
  onSecondaryContainer: Color(0xFF3A1A04),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  surface: Color(0xFFFAF8F3),
  onSurface: Color(0xFF171A18),
  onSurfaceVariant: Color(0xFF59615C),
  outline: Color(0xFFC9CFCA),
  outlineVariant: Color(0xFFE3E6E1),
  surfaceContainerLow: Color(0xFFFFFFFF),
  surfaceContainerHigh: Color(0xFFF0EDE5),
);

const _dark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF6FD3A3),
  onPrimary: Color(0xFF00391F),
  primaryContainer: Color(0xFF124D33),
  onPrimaryContainer: Color(0xFFD7F0E2),
  secondary: Color(0xFFFFB784),
  onSecondary: Color(0xFF3A1A04),
  secondaryContainer: Color(0xFF5A2E0F),
  onSecondaryContainer: Color(0xFFFFE6D3),
  error: Color(0xFFF2B8B5),
  onError: Color(0xFF601410),
  surface: Color(0xFF101412),
  onSurface: Color(0xFFE7EBE8),
  onSurfaceVariant: Color(0xFFA9B3AD),
  outline: Color(0xFF3B4540),
  outlineVariant: Color(0xFF2A322E),
  surfaceContainerLow: Color(0xFF181D1A),
  surfaceContainerHigh: Color(0xFF222925),
);

ColorScheme pwScheme(Brightness b) => b == Brightness.dark ? _dark : _light;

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
  final base = tvcTheme(pwScheme(b).primary, brightness: b);
  final s = pwScheme(b);
  final text = base.textTheme.apply(fontFamily: 'PlusJakartaSans');
  return base.copyWith(
    colorScheme: s,
    textTheme: text.copyWith(bodyMedium: text.bodyMedium?.copyWith(fontSize: 16)),
    scaffoldBackgroundColor: s.surface,
    appBarTheme: base.appBarTheme.copyWith(backgroundColor: s.surface, surfaceTintColor: Colors.transparent),
  );
}
