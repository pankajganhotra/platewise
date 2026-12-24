import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

class _Food {
  const _Food(this.base, this.deep, this.bits);
  final Color base, deep;
  final List<Color> bits;
}

const _foods = {
  'dal': _Food(Color(0xFFE3A62A), Color(0xFFB97A12), [Color(0xFF7A3A10), Color(0xFF3F6B21), Color(0xFFF4D27A)]),
  'sabzi': _Food(Color(0xFF7C8F2A), Color(0xFF56661A), [Color(0xFFE0B33E), Color(0xFFA8432A), Color(0xFFC7D37A)]),
  'raita': _Food(Color(0xFFF2EEE4), Color(0xFFD9D2C1), [Color(0xFF5E8A3A), Color(0xFFC9B98F), Color(0xFFE8DCC4)]),
  'chole': _Food(Color(0xFF9B5A24), Color(0xFF6E3B12), [Color(0xFFD9A35E), Color(0xFF3F6B21), Color(0xFFC8804A)]),
  'kheer': _Food(Color(0xFFF1E2C2), Color(0xFFD8C08E), [Color(0xFFC49A3A), Color(0xFF8DA35A), Color(0xFFF7EEDA)]),
};

/// Food shown in each meal's katori once it is logged.
const thaliMealFood = {'breakfast': 'kheer', 'lunch': 'dal', 'dinner': 'sabzi', 'snacks': 'chole'};

/// Steel thali seen from above (TVC-206). The rim arc is [progress] (0..1, eaten / target); [slots] are
/// the katoris along the top arc (a food key, or null for a bare katori). Seeded RNG keeps goldens stable.
class ThaliPainter extends CustomPainter {
  ThaliPainter({required this.brightness, required this.accent, this.progress, this.slots = const []});
  final Brightness brightness;
  final Color accent;
  final double? progress;
  final List<String?> slots;

  int _seed = 11;
  double _rnd() => (_seed = (_seed * 16807) % 2147483647) / 2147483647;

  @override
  void paint(Canvas canvas, Size size) {
    _seed = 11;
    final dark = brightness == Brightness.dark;
    final steel = pwSteel(brightness);
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 8;
    final shadow = Paint()
      ..color = Color(dark ? 0x99000000 : 0x40143028)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(c + const Offset(6, 12), r, shadow);
    final plate = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(center: const Alignment(-.24, -.36), radius: .8, colors: steel, stops: const [0, .75, 1]).createShader(plate));
    canvas.drawCircle(
        c,
        r - 3,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..shader = LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [const Color(0xE6FFFFFF), const Color(0x00FFFFFF), const Color(0x2E000000)],
                  stops: const [0, .5, 1])
              .createShader(plate));
    canvas.drawCircle(c, r - 16, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = const Color(0x1A000000));
    canvas.drawCircle(c, r - 17.5, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Color(dark ? 0x22FFFFFF : 0x80FFFFFF));
    final p = progress;
    if (p != null) {
      final arc = Rect.fromCircle(center: c, radius: r - 8);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(arc, 0, math.pi * 2, false, line..color = accent.withValues(alpha: .18));
      if (p > 0) canvas.drawArc(arc, -math.pi / 2, math.pi * 2 * p.clamp(0.0, 1.0), false, line..color = accent);
    }
    final k = r * .2;
    for (var i = 0; i < slots.length; i++) {
      final a = (-160 + i * (140 / math.max(slots.length - 1, 1))) * math.pi / 180;
      _bowl(canvas, c + Offset(math.cos(a), math.sin(a)) * (r * .62), k, slots[i], steel);
    }
  }

  void _bowl(Canvas canvas, Offset c, double r, String? food, List<Color> steel) {
    canvas.drawCircle(c + const Offset(3, 5), r + 1, Paint()..color = Color(brightness == Brightness.dark ? 0x99000000 : 0x40143028)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    final box = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r, Paint()..shader = RadialGradient(center: const Alignment(-.3, -.4), radius: .9, colors: [steel[0], steel[2]]).createShader(box));
    canvas.drawCircle(c, r - 1, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = const Color(0x8CFFFFFF));
    canvas.drawCircle(
        c,
        r * .8,
        Paint()..shader = RadialGradient(center: const Alignment(.2, .3), radius: .8, colors: [steel[0], steel[1]]).createShader(Rect.fromCircle(center: c, radius: r * .8)));
    final f = _foods[food];
    if (f == null) {
      _dashRing(canvas, c, r * .62, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = steel[2]);
      return;
    }
    canvas.drawCircle(c, r * .74, Paint()..color = f.base);
    canvas.drawCircle(c - Offset(r * .12, r * .12), r * .5, Paint()..color = f.deep.withValues(alpha: .35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    for (var i = 0; i < 14; i++) {
      final a = _rnd() * 6.283, d = _rnd() * r * .6;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * d, 1 + _rnd() * 2.2, Paint()..color = f.bits[i % 3]);
    }
    canvas.save();
    canvas.translate(c.dx - r * .25, c.dy - r * .3);
    canvas.rotate(-math.pi / 6);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * .44, height: r * .2), Paint()..color = const Color(0x59FFFFFF));
    canvas.restore();
  }

  void _dashRing(Canvas canvas, Offset c, double r, Paint paint) {
    const dash = 3.0, gap = 5.0;
    final n = (2 * math.pi * r / (dash + gap)).floor();
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, dash / r, false, paint);
    }
  }

  @override
  bool shouldRepaint(ThaliPainter o) =>
      o.progress != progress || o.brightness != brightness || o.accent != accent || o.slots.join() != slots.join();
}

/// The thali with the arc growing over 900 ms (the screen's one motion moment). No motion when
/// the platform asks for reduced animation.
class ThaliHero extends StatelessWidget {
  const ThaliHero({super.key, required this.size, required this.progress, required this.slots, this.child});
  final double size;
  final double progress;
  final List<String?> slots;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final animate = !MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: animate ? 0 : progress, end: progress),
      duration: animate ? const Duration(milliseconds: 900) : Duration.zero,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: ThaliPainter(brightness: s.brightness, accent: s.primary, progress: v, slots: slots),
          child: child,
        ),
      ),
    );
  }
}
