import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

/// The steel thali art (own drawing, TVC-206) as the focal point of each intro page.
Widget _plate() => Builder(builder: (context) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return Semantics(
        image: true,
        label: 'A steel thali',
        child: Image.asset(dark ? 'assets/art/thali-dark.png' : 'assets/art/thali-light.png', height: 280, cacheHeight: 560, excludeFromSemantics: true),
      );
    });

final introPages = [
  TvcOnboardingPage(
    icon: Icons.restaurant_outlined,
    illustration: _plate(),
    title: 'Calorie tracking that knows Indian food',
    body: 'Log dal, roti, sabzi and thali meals. PlateWise adds up calories and protein and builds a plan around your body.',
  ),
  TvcOnboardingPage(
    icon: Icons.photo_camera_outlined,
    illustration: _plate(),
    title: 'Snap your plate, or type it',
    body: 'Take a photo and get the dishes, portions and calories in seconds. Or just type "2 aloo paratha with curd". Fix anything with a tap.',
  ),
  TvcOnboardingPage(
    icon: Icons.lock_outline,
    illustration: _plate(),
    title: 'Private by design',
    body: 'Sign in with Google next. No ads, no analytics. Delete your account and your log any time from Settings.',
  ),
];
