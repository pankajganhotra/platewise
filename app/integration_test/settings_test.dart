import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/data/repo.dart';
import 'package:platewise/domain/food.dart';
import 'package:platewise/providers.dart';

import 'support/emulator.dart';

Future<void> seedUserData(String uid) async {
  final repo = PlateWiseRepo(FirebaseFirestore.instance);
  final today = ymd(DateTime.now());
  final entry = MealEntry(
    id: 'e2e-entry',
    date: today,
    meal: 'lunch',
    source: 'manual',
    items: samplePlate(),
    createdAtMs: DateTime.now().millisecondsSinceEpoch,
  );
  await repo.updateEntry(uid, entry);
  await repo.toggleFavourite(uid, entry);
  await repo.setWeight(uid, today, 70000);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpEmulators);
  setUp(() async {
    await resetEmulators();
    EmulatorGoogle.googleAccount = 'owner';
  });

  testWidgets('settings lists edit profile, the estimates note, sign out and delete account', (t) async {
    await pumpSignedIn(t);
    await goTab(t, 'Settings');

    await waitFor(t, find.text('Edit profile'));
    expect(find.text('About estimates'), findsOneWidget);
    expect(find.textContaining('PlateWise is not medical advice.'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('Delete account'), findsOneWidget);
  });

  testWidgets('sign out returns to the Google sign-in screen', (t) async {
    await pumpSignedIn(t);
    await goTab(t, 'Settings');
    await tapText(t, 'Sign out');
    await waitFor(t, find.text('Continue with Google'));
  });

  testWidgets('signing back in after sign out restores the same profile', (t) async {
    await pumpSignedIn(t);
    await goTab(t, 'Settings');
    await tapText(t, 'Sign out');
    await waitFor(t, find.text('Continue with Google'));

    await tapText(t, 'Continue with Google');
    await waitFor(t, find.text('Meals'));
    expect(find.textContaining('kilocalories'), findsWidgets);
  });

  testWidgets('edit profile opens the onboarding flow with the saved profile', (t) async {
    await pumpSignedIn(t);
    await goTab(t, 'Settings');
    await tapText(t, 'Edit profile');
    await waitFor(t, find.text('Your goal'));
  });

  testWidgets('delete account stays disabled until DELETE is typed, and Cancel keeps the account', (t) async {
    await pumpSignedIn(t);
    await goTab(t, 'Settings');
    await tapText(t, 'Delete account');
    await waitFor(t, find.text('Delete account?'));

    await t.enterText(find.byKey(const Key('confirmDelete')), 'delete');
    await t.pump();
    final confirm = t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Delete'));
    expect(confirm.onPressed, isNull);

    await tapText(t, 'Cancel');
    await waitGone(t, find.text('Delete account?'));
    expect(find.text('Sign out'), findsOneWidget);

    await goTab(t, 'Today');
    await waitFor(t, find.text('Meals'));
  });

  testWidgets('delete account removes the Firestore user data and returns to sign-in', (t) async {
    final uid = await seedSignedInUser();
    await seedUserData(uid);
    await pumpApp(t);
    await waitFor(t, find.text('Meals'));
    expect(await adminDocExists('users/$uid'), isTrue);

    await goTab(t, 'Settings');
    await tapText(t, 'Delete account');
    await waitFor(t, find.text('Delete account?'));
    await t.enterText(find.byKey(const Key('confirmDelete')), 'DELETE');
    await t.pump();
    await tapText(t, 'Delete');

    await waitFor(t, find.text('Continue with Google'));
    await eventually(() async => !await adminDocExists('users/$uid'), 'users/$uid deleted');
    await eventually(() async => await adminCount('users/$uid/entries') == 0, 'entries deleted');
    await eventually(() async => await adminCount('users/$uid/weights') == 0, 'weights deleted');
    await eventually(() async => await adminCount('users/$uid/favourites') == 0, 'favourites deleted');
    await eventually(() async => !await accountExists(uid), 'auth account deleted');
  });
}
