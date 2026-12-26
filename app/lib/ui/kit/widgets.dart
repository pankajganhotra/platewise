
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

const _tabular = [FontFeature.tabularFigures()];

/// Plain padded group (TVC-206: no boxes). Pass [wash] for the one methi-wash insight panel per screen.
class PwCard extends StatelessWidget {
  const PwCard({super.key, required this.child, this.radius = 28, this.padding = EdgeInsets.zero, this.wash = false});
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool wash;

  @override
  Widget build(BuildContext context) {
    if (!wash) return Padding(padding: padding, child: child);
    return Container(
      padding: const EdgeInsets.all(PwSpace.xl),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(radius)),
      child: child,
    );
  }
}

/// Hairline between list groups.
class PwDivider extends StatelessWidget {
  const PwDivider({super.key});
  @override
  Widget build(BuildContext context) => Divider(height: 1, thickness: 1, color: Theme.of(context).colorScheme.outlineVariant);
}

/// Capsule button (radius 999). [primary] fills methi; otherwise a raised capsule.
class PwCapsule extends StatelessWidget {
  const PwCapsule({super.key, required this.label, required this.onPressed, this.icon, this.primary = true, this.height = 56, this.dashed = false});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary, dashed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final shape = const StadiumBorder();
    final pad = const EdgeInsets.symmetric(horizontal: PwSpace.xl, vertical: PwSpace.md);
    final label = Text(this.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600));
    final iconW = icon == null ? null : Icon(icon);
    if (primary) {
      final style = FilledButton.styleFrom(shape: shape, padding: pad, minimumSize: Size(48, height));
      return iconW == null
          ? FilledButton(style: style, onPressed: onPressed, child: label)
          : FilledButton.icon(style: style, onPressed: onPressed, icon: iconW, label: label);
    }
    final style = OutlinedButton.styleFrom(
      shape: shape,
      padding: pad,
      minimumSize: Size(48, height),
      backgroundColor: dashed ? null : s.surfaceContainerLow,
      side: BorderSide(color: dashed ? s.outline : s.outlineVariant),
    );
    return iconW == null
        ? OutlinedButton(style: style, onPressed: onPressed, child: label)
        : OutlinedButton.icon(style: style, onPressed: onPressed, icon: iconW, label: label);
  }
}

/// Label left, "29 / 91 g" right, 8px bar. No [target] → just the grams, no bar fill.
class MacroBar extends StatelessWidget {
  const MacroBar({super.key, required this.label, required this.grams, this.target, required this.color});
  final String label;
  final int grams;
  final int? target;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final value = target == null ? '$grams g' : '$grams / $target g';
    final fraction = target == null || target == 0 ? 0.0 : (grams / target!).clamp(0.0, 1.0);
    return Semantics(
      container: true,
      label: target == null ? '$label $grams grams' : '$label $grams of $target grams',
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
          Text(value, style: text.titleMedium?.copyWith(fontSize: 18, fontFeatures: _tabular, color: s.onSurface)),
          const SizedBox(height: PwSpace.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Stack(children: [
              Container(height: 6, color: s.surfaceContainerHigh),
              FractionallySizedBox(widthFactor: fraction, child: Container(height: 6, color: color)),
            ]),
          ),
        ]),
      ),
    );
  }
}
