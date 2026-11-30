import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/domain/body.dart';
import 'package:platewise/ui/onboarding/onboarding_screen.dart';

Future<void> next(WidgetTester t) async {
  await t.tap(find.text('Continue'));
  await t.pumpAndSettle();
}

/// Walks steps 1-5 (goal, about you, body, activity, pace) to the plan.
Future<void> fill(WidgetTester t, {String height = '175', String weight = '80', String goal = '75', bool toPlan = true}) async {
  await next(t); // goal
  await t.enterText(find.byKey(const Key('birthYear')), '1996');
  await next(t); // about you
  await t.enterText(find.byKey(const Key('height')), height);
  await t.enterText(find.byKey(const Key('weight')), weight);
  await t.enterText(find.byKey(const Key('goal')), goal);
  await next(t); // body
  if (!toPlan) return;
  await next(t); // activity
  await next(t); // pace
}

void main() {
  Profile? done;
  Widget app() => MaterialApp(home: OnboardingScreen(today: '2026-12-01', onDone: (p) => done = p));

  testWidgets('height 0 cannot continue', (t) async {
    await t.pumpWidget(app());
    await fill(t, height: '0', toPlan: false);
    expect(find.text('Enter your height, weight and goal weight.'), findsOneWidget);
    expect(find.text('Your body'), findsOneWidget);
    expect(find.byKey(const Key('result')), findsNothing);
  });

  testWidgets('goal below BMI 18.5 cannot continue', (t) async {
    await t.pumpWidget(app());
    await fill(t, goal: '54.8', toPlan: false);
    expect(find.textContaining('BMI 18.5'), findsOneWidget);
    expect(find.byKey(const Key('result')), findsNothing);
  });

  testWidgets('result shows BMI, band, kcal target and goal date', (t) async {
    await t.pumpWidget(app());
    await fill(t);
    expect(find.byKey(const Key('result')), findsOneWidget);
    expect(find.text('BMI 26.1'), findsOneWidget);
    expect(find.text('Obese'), findsOneWidget);
    expect(find.bySemanticsLabel('2161 kcal a day'), findsOneWidget);
    expect(find.textContaining('9 Feb 2027'), findsOneWidget);
    await t.tap(find.text('Start tracking'));
    expect(done!.heightCm, 175);
    expect(done!.weightG, 80000);
    expect(done!.goalWeightG, 75000);
  });

  testWidgets('a goal on the wrong side of the weight is caught', (t) async {
    await t.pumpWidget(app());
    await fill(t, goal: '85', toPlan: false);
    expect(find.text('Your goal weight should be below your weight.'), findsOneWidget);
  });

  testWidgets('birth year is checked on its own step', (t) async {
    await t.pumpWidget(app());
    await next(t);
    await next(t);
    expect(find.text('Enter the year you were born.'), findsOneWidget);
    expect(find.text('About you'), findsWidgets);
  });

  testWidgets('live BMI chip and back keep the answers', (t) async {
    await t.pumpWidget(app());
    await fill(t, toPlan: false);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('Your body'), findsOneWidget);
    expect(find.text('175'), findsOneWidget);
    expect(find.byKey(const Key('bmiChip')), findsOneWidget);
  });

  testWidgets('ft/in and lb store cm and grams', (t) async {
    await t.pumpWidget(app());
    await next(t);
    await t.enterText(find.byKey(const Key('birthYear')), '1996');
    await next(t);
    await t.tap(find.text('ft / lb'));
    await t.pump();
    await t.enterText(find.byKey(const Key('heightFt')), '5');
    await t.enterText(find.byKey(const Key('heightIn')), '9');
    await t.enterText(find.byKey(const Key('weight')), '176.4');
    await t.enterText(find.byKey(const Key('goal')), '165.3');
    expect(find.byKey(const Key('bmiChip')), findsOneWidget);
    await next(t);
    await next(t);
    await next(t);
    await t.tap(find.text('Start tracking'));
    expect(done!.heightCm, 175);
    expect(done!.weightG, inInclusiveRange(80000, 80020));
  });
}
