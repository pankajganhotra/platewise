import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/domain/body.dart';
import 'package:platewise/ui/onboarding/onboarding_screen.dart';

Future<void> fill(WidgetTester t, {String height = '175', String weight = '80', String goal = '75'}) async {
  await t.enterText(find.byKey(const Key('birthYear')), '1996');
  await t.enterText(find.byKey(const Key('height')), height);
  await t.enterText(find.byKey(const Key('weight')), weight);
  await t.enterText(find.byKey(const Key('goal')), goal);
  await t.ensureVisible(find.text('Continue'));
  await t.tap(find.text('Continue'));
  await t.pumpAndSettle();
}

void main() {
  Profile? done;
  Widget app() => MaterialApp(home: OnboardingScreen(today: '2026-12-01', onDone: (p) => done = p));

  testWidgets('height 0 cannot continue', (t) async {
    await t.pumpWidget(app());
    await fill(t, height: '0');
    expect(find.text('Enter your height, weight and goal weight.'), findsOneWidget);
    expect(find.byKey(const Key('result')), findsNothing);
  });

  testWidgets('goal below BMI 18.5 cannot continue', (t) async {
    await t.pumpWidget(app());
    await fill(t, goal: '54.8');
    expect(find.textContaining('BMI 18.5'), findsOneWidget);
    expect(find.byKey(const Key('result')), findsNothing);
  });

  testWidgets('result shows BMI, band, kcal target and goal date', (t) async {
    await t.pumpWidget(app());
    await fill(t);
    expect(find.byKey(const Key('result')), findsOneWidget);
    expect(find.text('BMI 26.1'), findsOneWidget);
    expect(find.text('Obese'), findsOneWidget);
    expect(find.text('2161 kcal a day'), findsOneWidget);
    expect(find.textContaining('9 Feb 2027'), findsOneWidget);
    await t.ensureVisible(find.text('Start logging'));
    await t.tap(find.text('Start logging'));
    expect(done!.heightCm, 175);
    expect(done!.weightG, 80000);
    expect(done!.goalWeightG, 75000);
  });

  testWidgets('ft/in and lb store cm and grams', (t) async {
    await t.pumpWidget(app());
    await t.tap(find.text('ft / lb'));
    await t.pump();
    await t.enterText(find.byKey(const Key('birthYear')), '1996');
    await t.enterText(find.byKey(const Key('heightFt')), '5');
    await t.enterText(find.byKey(const Key('heightIn')), '9');
    await t.enterText(find.byKey(const Key('weight')), '176.4');
    await t.enterText(find.byKey(const Key('goal')), '165.3');
    await t.ensureVisible(find.text('Continue'));
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Start logging'));
    await t.tap(find.text('Start logging'));
    expect(done!.heightCm, 175);
    expect(done!.weightG, inInclusiveRange(80000, 80020));
  });
}
