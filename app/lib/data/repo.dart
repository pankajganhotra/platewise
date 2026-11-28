import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/body.dart';
import '../domain/food.dart';

const kAiCallsPerDay = 40;

/// Everything lives under users/{uid}; firestore.rules lets only the owner read or write it.
class PlateWiseRepo {
  PlateWiseRepo(this.db);
  final FirebaseFirestore db;

  DocumentReference<Map<String, dynamic>> _user(String uid) => db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> _entries(String uid) => _user(uid).collection('entries');
  CollectionReference<Map<String, dynamic>> _weights(String uid) => _user(uid).collection('weights');
  CollectionReference<Map<String, dynamic>> _favs(String uid) => _user(uid).collection('favourites');

  List<MealEntry> _list(QuerySnapshot<Map<String, dynamic>> s) => [for (final d in s.docs) MealEntry.fromMap(d.id, d.data())];

  Stream<Map<String, dynamic>?> user(String uid) => _user(uid).snapshots().map((s) => s.data());

  Stream<Profile?> profile(String uid) => user(uid).map((d) {
        final p = d?['profile'];
        return p == null ? null : Profile.fromMap(Map<String, Object?>.from(p as Map));
      });

  Map<String, Object?> _targets(Profile p) {
    final t = planTargets(p, DateTime.now().year);
    return t == null
        ? {'kcal': null, 'proteinG': null, 'ratePerWeekG': null, 'limited': false}
        : {'kcal': t.kcal, 'proteinG': t.proteinG, 'ratePerWeekG': t.ratePerWeekG, 'limited': t.limited};
  }

  Future<void> saveProfile(String uid, Profile p) =>
      _user(uid).set({'profile': p.toMap(), 'targets': _targets(p)}, SetOptions(merge: true));

  Stream<List<MealEntry>> day(String uid, String date) =>
      _entries(uid).where('date', isEqualTo: date).orderBy('createdAt').snapshots().map(_list);

  /// Returns at once: the write lands in the offline cache now and syncs when there is a connection.
  /// (Awaiting set() would wait for the server, so Save would hang offline and invite a duplicate tap.)
  String addEntry(String uid, MealEntry e) {
    final ref = _entries(uid).doc();
    e.id = ref.id;
    unawaited(ref.set(e.toMap()));
    return ref.id;
  }

  Future<void> updateEntry(String uid, MealEntry e) => _entries(uid).doc(e.id).set(e.toMap());

  Future<void> deleteEntry(String uid, String id) => _entries(uid).doc(id).delete();

  /// Entries dated [from]..[to], both inclusive.
  Stream<List<MealEntry>> range(String uid, String from, String to) => _entries(uid)
      .where('date', isGreaterThanOrEqualTo: from)
      .where('date', isLessThanOrEqualTo: to)
      .snapshots()
      .map(_list);

  /// Calories per local date, both ends inclusive.
  Stream<Map<String, int>> kcalByDay(String uid, String from, String to) => _entries(uid)
      .where('date', isGreaterThanOrEqualTo: from)
      .where('date', isLessThanOrEqualTo: to)
      .snapshots()
      .map((s) {
        final out = <String, int>{};
        for (final d in s.docs) {
          final date = d['date'] as String;
          out[date] = (out[date] ?? 0) + ((d['totals'] as Map)['kcal'] as num).toInt();
        }
        return out;
      });

  Stream<Map<String, int>> weights(String uid) =>
      _weights(uid).snapshots().map((s) => {for (final d in s.docs) d.id: (d['grams'] as num).toInt()});

  /// Logs a weigh-in; a change of 2 kg or more from the profile weight updates it and recomputes targets.
  Future<void> setWeight(String uid, String date, int grams) async {
    await _weights(uid).doc(date).set({'grams': grams});
    final p = await profile(uid).first;
    if (p != null && (grams - p.weightG).abs() >= 2000) {
      p.weightG = grams;
      await saveProfile(uid, p);
    }
  }

  Stream<List<MealEntry>> recents(String uid, {int limit = 15}) =>
      _entries(uid).orderBy('createdAt', descending: true).limit(limit).snapshots().map(_list);

  Stream<List<MealEntry>> favourites(String uid) => _favs(uid).snapshots().map(_list);

  Future<void> toggleFavourite(String uid, MealEntry e) async {
    final ref = _favs(uid).doc(e.id);
    if ((await ref.get()).exists) {
      await ref.delete();
    } else {
      await ref.set(e.toMap());
    }
  }

  /// One AI call from today's quota; false once [kAiCallsPerDay] are used. A quota guard, not security.
  Future<bool> takeAiCall(String uid, String today) => db.runTransaction((tx) async {
        final snap = await tx.get(_user(uid));
        final d = snap.data() ?? {};
        final used = d['aiDay'] == today ? (d['aiCount'] as num? ?? 0).toInt() : 0;
        if (used >= kAiCallsPerDay) return false;
        final quota = {'aiDay': today, 'aiCount': used + 1};
        // update() never touches other fields; set() is only for a user doc that doesn't exist yet.
        snap.exists ? tx.update(_user(uid), quota) : tx.set(_user(uid), quota);
        return true;
      });

  Future<void> setAiConsent(String uid) =>
      _user(uid).set({'aiConsentAt': DateTime.now().millisecondsSinceEpoch}, SetOptions(merge: true));

  /// Deletes every document under users/{uid}. The Auth user is deleted by the caller.
  Future<void> deleteAccount(String uid) async {
    for (final c in [_entries(uid), _weights(uid), _favs(uid)]) {
      while (true) {
        final page = await c.limit(400).get();
        if (page.docs.isEmpty) break;
        final batch = db.batch();
        for (final d in page.docs) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
    }
    await _user(uid).delete();
  }
}
