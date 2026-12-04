import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/emulator.dart';

Future<void> openLog(WidgetTester t) async {
  await t.tap(find.byTooltip('Add food'));
  await idle(t, const Duration(milliseconds: 400));
  await waitFor(t, find.text('Take photo'));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpEmulators);
  setUp(() async {
    await resetEmulators();
    EmulatorGoogle.googleAccount = 'owner';
  });

  testWidgets('photo: consent, read the plate, review, and save to the chosen meal', (t) async {
    await pumpSignedIn(t, aiConsent: false);
    await openLog(t);

    await tapText(t, 'Take photo');
    await waitFor(t, find.text('Before your first photo'));
    await tapText(t, 'I agree');

    await waitFor(t, find.text('Roti'));
    expect(find.text('Dal'), findsOneWidget);
    expect(find.text('Not sure, check this'), findsOneWidget);
    expect(find.text('Total 390 kcal'), findsOneWidget);

    await tapText(t, 'Lunch');
    await tapText(t, 'Save to Lunch');
    await waitFor(t, find.text('Added to Lunch'));
    await waitGone(t, find.text('Take photo'));

    await goTab(t, 'Today');
    await waitFor(t, find.text('Meals'));
    await waitFor(t, find.textContaining('Roti'));
  });

  testWidgets('photo: Not now on consent does not read the photo', (t) async {
    await pumpSignedIn(t, aiConsent: false);
    await openLog(t);

    await tapText(t, 'Take photo');
    await waitFor(t, find.text('Before your first photo'));
    await tapText(t, 'Not now');
    await waitGone(t, find.text('Before your first photo'));

    expect(find.text('Roti'), findsNothing);
    expect(find.text('Take photo'), findsOneWidget);
    expect(FakeMealReader.calls, 0);
  });

  testWidgets('photo: an unreadable plate shows the add-by-hand message', (t) async {
    FakeMealReader.failure = const FormatException('not json');
    await pumpSignedIn(t);
    await openLog(t);

    await tapText(t, 'Take photo');
    await waitFor(t, find.text("Couldn't read that plate, add it by hand."));
  });

  testWidgets('search: describing a meal reads it into the review', (t) async {
    await pumpSignedIn(t);
    await openLog(t);

    await t.enterText(find.byKey(const Key('describe')), '2 roti and dal');
    await waitFor(t, find.byTooltip('Read description'));
    await t.tap(find.byTooltip('Read description'));
    await idle(t, const Duration(milliseconds: 400));

    await waitFor(t, find.text('Roti'));
    expect(find.textContaining('Save to'), findsOneWidget);
  });

  testWidgets('review: discard clears the plate without saving', (t) async {
    await pumpSignedIn(t);
    await openLog(t);

    await tapText(t, 'Take photo');
    await waitFor(t, find.text('Roti'));
    await tapText(t, 'Discard');
    await waitGone(t, find.text('Roti'));

    await t.tap(find.byTooltip('Close'));
    await waitGone(t, find.text('Take photo'));
    await goTab(t, 'Today');
    await waitFor(t, find.text('Nothing logged yet today. Open Log to add a meal.'));
  });

  testWidgets('bottom bar moves between Today, Progress and Settings', (t) async {
    await pumpSignedIn(t);

    await goTab(t, 'Progress');
    await waitFor(t, find.text('Progress'));
    await goTab(t, 'Settings');
    await waitFor(t, find.widgetWithText(AppBar, 'Settings'));
    await goTab(t, 'Today');
    await waitFor(t, find.text('Meals'));
    expect(find.textContaining('kilocalories'), findsWidgets);
  });
}
