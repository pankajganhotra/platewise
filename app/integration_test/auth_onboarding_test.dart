import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/emulator.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpEmulators);
  setUp(() async {
    await resetEmulators();
    EmulatorGoogle.googleAccount = 'owner';
  });

  testWidgets('first launch shows the three intro pages, then sign-in', (t) async {
    await pumpApp(t, introSeen: false);
    await waitFor(t, find.text('Calorie tracking that knows Indian food'));
    await tapText(t, 'Next');
    await waitFor(t, find.text('Snap your plate, or type it'));
    await tapText(t, 'Next');
    await waitFor(t, find.text('Private by design'));
    await tapText(t, 'Get started');
    await waitFor(t, find.text('Continue with Google'));
    expect(find.text('Snap your plate, know your calories.'), findsOneWidget);
  });

  testWidgets('Skip on the intro goes straight to sign-in', (t) async {
    await pumpApp(t, introSeen: false);
    await waitFor(t, find.text('Skip'));
    await tapText(t, 'Skip');
    await waitFor(t, find.text('Continue with Google'));
  });

  testWidgets('a new account goes through onboarding to the Today screen', (t) async {
    await pumpApp(t);
    await tapText(t, 'Continue with Google');

    await waitFor(t, find.text('Your goal'));
    await tapText(t, 'Lose weight');
    await tapText(t, 'Continue');

    await waitFor(t, find.text('About you'));
    await tapText(t, 'Female');
    await t.enterText(find.widgetWithText(TextField, 'Year of birth'), '1995');
    await tapText(t, 'Continue');

    await waitFor(t, find.text('Your body'));
    await t.enterText(find.widgetWithText(TextField, 'Height, cm'), '165');
    await t.enterText(find.widgetWithText(TextField, 'Current weight, kg'), '70');
    await t.enterText(find.widgetWithText(TextField, 'Goal weight, kg'), '65');
    await tapText(t, 'Continue');

    await waitFor(t, find.text('Mostly sitting'));
    await tapContaining(t, 'Moderate exercise');
    await tapText(t, 'Continue');

    await waitFor(t, find.text('0.5 kg a week'));
    await tapText(t, '0.5 kg a week');
    await tapText(t, 'Continue');

    await waitFor(t, find.text('Daily target'));
    await tapText(t, 'Start tracking');
    await waitFor(t, find.text('Meals'));
    expect(find.textContaining('kilocalories'), findsWidgets);
  });

  testWidgets('onboarding rejects an implausible birth year', (t) async {
    await pumpApp(t);
    await tapText(t, 'Continue with Google');
    await waitFor(t, find.text('Your goal'));
    await tapText(t, 'Lose weight');
    await tapText(t, 'Continue');

    await waitFor(t, find.text('About you'));
    await t.enterText(find.widgetWithText(TextField, 'Year of birth'), '1800');
    await tapText(t, 'Continue');
    await waitFor(t, find.text('Enter the year you were born.'));
    expect(find.text('About you'), findsOneWidget);
  });
}
