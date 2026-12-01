import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/ui/kit/tokens.dart';
import 'package:platewise/ui/onboarding/onboarding_screen.dart';

// Regenerate with: flutter test --update-goldens test/stepper_golden_test.dart
void main() {
  for (final (name, dark, scale) in [('light', false, 1.0), ('dark', true, 1.0), ('light_200', false, 2.0)]) {
    testWidgets('Stepper golden $name', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.5;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: pwTheme(dark ? Brightness.dark : Brightness.light),
        builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
        home: OnboardingScreen(today: '2026-12-01', onDone: (_) {}),
      ));
      await t.pumpAndSettle();
      Future<void> shot(String step) => expectLater(find.byType(OnboardingScreen), matchesGoldenFile('goldens/stepper_${step}_$name.png'));
      await shot('1_goal');
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('birthYear')), '1996');
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('height')), '175');
      await t.enterText(find.byKey(const Key('weight')), '80');
      await t.enterText(find.byKey(const Key('goal')), '75');
      await t.pumpAndSettle();
      await shot('3_body');
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('Continue'));
        await t.pumpAndSettle();
      }
      await shot('6_plan');
    });
  }
}
