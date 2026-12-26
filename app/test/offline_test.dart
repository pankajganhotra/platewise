import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/ui/log/log_screen.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('offline: photo says it needs a connection, manual add still saves', (t) async {
    final db = FakeFirebaseFirestore();
    final reader = FakeReader(error: const SocketException('no network'));
    await db.doc('users/u1').set({'aiConsentAt': 1}); // consent was given earlier
    await t.pumpWidget(ProviderScope(overrides: overrides(db, reader), child: const MaterialApp(home: LogScreen())));
    await t.tap(find.text('Take photo'));
    await settleReal(t);
    expect(find.textContaining('Photo logging needs a connection'), findsOneWidget);
    expect((await db.collection('users/u1/entries').get()).docs, isEmpty);

    await t.tap(find.text('Add by hand')); // the error banner's shortcut
    await settleReal(t);
    await t.enterText(find.byKey(const Key('manualName')), 'Masala chai');
    await t.enterText(find.byKey(const Key('manualKcal')), '90');
    await t.tap(find.text('Add'));
    await settleReal(t);
    final docs = (await db.collection('users/u1/entries').get()).docs;
    expect(docs, hasLength(1));
    expect(docs.single['source'], 'manual');
    expect(docs.single['date'], '2026-12-01');
    expect(docs.single['meal'], 'lunch');
    expect(docs.single['totals']['kcal'], 90);
  });

  testWidgets('add by hand: empty and wrong name the mistake beside the field, right saves', (t) async {
    final db = FakeFirebaseFirestore();
    await db.doc('users/u1').set({'aiConsentAt': 1});
    await t.pumpWidget(ProviderScope(overrides: overrides(db, FakeReader(error: const SocketException('no network'))), child: const MaterialApp(home: LogScreen())));
    await t.tap(find.text('Take photo'));
    await settleReal(t);
    await t.tap(find.text('Add by hand'));
    await settleReal(t);
    await t.tap(find.text('Add'));
    await t.pump();
    expect(find.text('Enter what you ate, like Dal and rice'), findsOneWidget);
    expect(find.text('Enter the calories, like 250'), findsOneWidget);
    await t.enterText(find.byKey(const Key('manualName')), 'Chai');
    await t.enterText(find.byKey(const Key('manualKcal')), '9000');
    await t.tap(find.text('Add'));
    await t.pump();
    expect(find.text('Calories must be between 1 and 5000'), findsOneWidget);
    expect(find.text('Enter what you ate, like Dal and rice'), findsNothing);
    await t.enterText(find.byKey(const Key('manualKcal')), '90');
    await t.tap(find.text('Add'));
    await settleReal(t);
    expect((await db.collection('users/u1/entries').get()).docs, hasLength(1));
  });

  testWidgets('a wrapped network error reads as offline; anything else says it could not read', (t) async {
    for (final (err, msg) in [
      (Exception('ClientException with SocketException: Failed host lookup'), 'Photo logging needs a connection'),
      (StateError('boom'), "Couldn't read that"),
    ]) {
      final db = FakeFirebaseFirestore();
      await db.doc('users/u1').set({'aiConsentAt': 1});
      await t.pumpWidget(ProviderScope(overrides: overrides(db, FakeReader(error: err)), child: MaterialApp(key: UniqueKey(), home: const LogScreen())));
      await t.tap(find.text('Take photo'));
      await settleReal(t);
      expect(find.textContaining(msg), findsOneWidget, reason: '$err');
    }
  });
}
