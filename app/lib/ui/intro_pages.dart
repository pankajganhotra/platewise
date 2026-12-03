import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

/// Primary-filled disc with an onPrimary glyph: the focal point of each intro page.
Widget _disc(IconData icon) => Builder(builder: (context) {
      final s = Theme.of(context).colorScheme;
      return Container(
        width: 160,
        height: 160,
        decoration: BoxDecoration(color: s.primary, shape: BoxShape.circle),
        child: Icon(icon, size: 80, color: s.onPrimary),
      );
    });

final introPages = [
  TvcOnboardingPage(
    icon: Icons.restaurant_outlined,
    illustration: _disc(Icons.restaurant_outlined),
    title: 'Calorie tracking that knows Indian food',
    body: 'Log dal, roti, sabzi and thali meals. PlateWise adds up calories and protein and builds a plan around your body.',
  ),
  TvcOnboardingPage(
    icon: Icons.photo_camera_outlined,
    illustration: _disc(Icons.photo_camera_outlined),
    title: 'Snap your plate, or type it',
    body: 'Take a photo and get the dishes, portions and calories in seconds. Or just type "2 aloo paratha with curd". Fix anything with a tap.',
  ),
  TvcOnboardingPage(
    icon: Icons.lock_outline,
    illustration: _disc(Icons.lock_outline),
    title: 'Private by design',
    body: 'Sign in with Google next. No ads, no analytics. Delete your account and your log any time from Settings.',
  ),
];
