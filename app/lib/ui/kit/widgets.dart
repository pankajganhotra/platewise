import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

const _tabular = [FontFeature.tabularFigures()];

/// Rounded card: 1px outline border, soft shadow in light, tone steps only in dark.
class PwCard extends StatelessWidget {
  const PwCard({super.key, required this.child, this.radius = PwRadius.lg, this.padding = const EdgeInsets.all(PwSpace.lg)});
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: s.surfaceContainerLow,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: s.outlineVariant),
        boxShadow: s.brightness == Brightness.dark
            ? null
            : const [BoxShadow(color: Color(0x0F171A18), blurRadius: 12, offset: Offset(0, 2))],
      ),
      child: child,
    );
  }
}

/// Calorie ring. Over target the ring stays full in the accent colour (never red).
class CalorieRing extends StatelessWidget {
  const CalorieRing({super.key, required this.eaten, required this.target, this.size = 200});
  final int eaten;
  final int target;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final over = target > 0 && eaten > target;
    final number = over ? eaten - target : math.max(target - eaten, 0);
    final fraction = target <= 0 ? 0.0 : (eaten / target).clamp(0.0, 1.0);
    final big = (text.displayLarge ?? const TextStyle()).copyWith(
        fontSize: 48, fontWeight: FontWeight.w800, color: s.onSurface, fontFeatures: _tabular, height: 52 / 48);
    final animate = !MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: animate ? 0 : fraction, end: fraction),
        duration: animate ? const Duration(milliseconds: 420) : Duration.zero,
        curve: Curves.easeInOutCubicEmphasized,
        builder: (context, v, _) => SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _RingPainter(v, over ? s.secondary : s.primary, s.primaryContainer),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(over ? 'Over' : 'Remaining', style: text.labelMedium?.copyWith(color: s.onSurfaceVariant)),
                FittedBox(fit: BoxFit.scaleDown, child: Text('$number', style: big)),
                Text(over ? 'kcal over' : 'kcal', style: text.labelMedium?.copyWith(color: s.onSurfaceVariant)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.color, this.track);
  final double fraction;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arc, 0, math.pi * 2, false, paint..color = track);
    if (fraction > 0) canvas.drawArc(arc, -math.pi / 2, math.pi * 2 * fraction, false, paint..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.fraction != fraction || o.color != color || o.track != track;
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
          Text(label, style: text.labelMedium?.copyWith(color: s.onSurfaceVariant)),
          Text(value, style: text.labelLarge?.copyWith(fontFeatures: _tabular, color: s.onSurface)),
          const SizedBox(height: PwSpace.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Stack(children: [
              Container(height: 8, color: s.surfaceContainerHigh),
              FractionallySizedBox(widthFactor: fraction, child: Container(height: 8, color: color)),
            ]),
          ),
        ]),
      ),
    );
  }
}
