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

    await t.enterText(find.byKey(const Key('manualName')), 'Masala chai');
    await t.enterText(find.byKey(const Key('manualKcal')), '90');
    await t.ensureVisible(find.text('Add by hand'));
    await t.tap(find.text('Add by hand'));
    await settleReal(t);
    final docs = (await db.collection('users/u1/entries').get()).docs;
    expect(docs, hasLength(1));
    expect(docs.single['source'], 'manual');
    expect(docs.single['date'], '2026-12-01');
    expect(docs.single['meal'], 'lunch');
    expect(docs.single['totals']['kcal'], 90);
  });
}
