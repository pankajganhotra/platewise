import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:platewise/ai/meal_reader.dart';
import 'package:platewise/data/repo.dart';
import 'package:platewise/domain/body.dart';
import 'package:platewise/domain/food.dart';
import 'package:platewise/firebase_options.dart';
import 'package:platewise/providers.dart';
import 'package:platewise/ui/app.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tvc_core/tvc_core.dart';

/// Ports from firebase.e2e.json. The project is a demo-* id, so nothing here can reach production.
const _firestorePort = 8085;
const _authPort = 9099;
const _onboardingSeenKey = 'tvc_onboarding_seen_v1';

/// Emulator Auth accepts an unsigned Google ID token, so "Continue with Google" signs in as [googleAccount].
/// Everything after the credential is the real Firebase Auth path.
class EmulatorGoogle implements AuthActions {
  static String googleAccount = 'owner';

  @override
  Future<void> signInWithGoogle() => signInAs(googleAccount);

  @override
  Future<void> signOut() => FirebaseAuth.instance.signOut();

  @override
  Future<void> deleteUser() async => FirebaseAuth.instance.currentUser?.delete();
}

/// Stands in for Gemini. Returns [plate] for every photo or description, or throws [failure] when set.
class FakeMealReader implements MealReader {
  static int calls = 0;
  static Object? failure;

  static void reset() {
    calls = 0;
    failure = null;
  }

  Future<List<FoodItem>> _answer() async {
    calls++;
    if (failure != null) throw failure!;
    return samplePlate();
  }

  @override
  Future<List<FoodItem>> fromImage(Uint8List jpeg) => _answer();

  @override
  Future<List<FoodItem>> fromText(String text) => _answer();
}

/// Two items: Dal (confident) and Roti (low confidence, so the review marks it "Not sure").
List<FoodItem> samplePlate() => [
      FoodItem(name: 'Dal', portionText: '1 bowl', grams: 180, kcal: 210, proteinG: 12, carbsG: 30, fatG: 6, confidence: 0.9),
      FoodItem(name: 'Roti', portionText: '2 pieces', grams: 60, kcal: 180, proteinG: 5, carbsG: 35, fatG: 3, confidence: 0.3),
    ];

/// Calories of [samplePlate] added up: the review shows "Total 390 kcal".
const plateKcal = 390;

final plateJpeg = Uint8List.fromList(img.encodeJpg(img.Image(width: 64, height: 64)));

Profile testProfile() => Profile(
      sex: Sex.female,
      birthYear: 1990,
      heightCm: 165,
      weightG: 70000,
      goalWeightG: 65000,
      activity: Activity.light,
      ratePerWeekG: 250,
    );

String _b64(Map<String, Object> json) => base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');

Future<String> signInAs(String account) async {
  final idToken = '${_b64({'alg': 'none', 'typ': 'JWT'})}.${_b64({
        'sub': account,
        'email': '$account@example.test',
        'email_verified': true,
        'name': account,
      })}.';
  final cred = await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
  return cred.user!.uid;
}

/// Project id of the default Firebase app.
String get projectId => Firebase.app().options.projectId;

var _emulatorsWired = false;

/// Points Firestore and Auth at the local emulators. Safe to call once per test process.
Future<void> setUpEmulators() async {
  if (_emulatorsWired) return;
  _emulatorsWired = true;
  if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', _firestorePort);
  await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', _authPort);
}

/// Wipes every emulator document and account so each test starts empty.
Future<void> resetEmulators() async {
  await FirebaseAuth.instance.signOut();
  final client = http.Client();
  try {
    final fs = await client.delete(Uri.parse(
        'http://127.0.0.1:$_firestorePort/emulator/v1/projects/$projectId/databases/(default)/documents'));
    final auth = await client.delete(Uri.parse('http://127.0.0.1:$_authPort/emulator/v1/projects/$projectId/accounts'));
    if (fs.statusCode != 200 || auth.statusCode != 200) {
      throw StateError('emulator reset failed: firestore ${fs.statusCode}, auth ${auth.statusCode}');
    }
  } finally {
    client.close();
  }
  FakeMealReader.reset();
}

/// Signs in as [account] and writes a profile the way onboarding does, so a test can start on the home screen.
/// [aiConsent] false leaves the Log screen's "Before your first photo" sheet to appear.
Future<String> seedSignedInUser({String account = 'owner', bool aiConsent = true}) async {
  final uid = await signInAs(account);
  final repo = PlateWiseRepo(FirebaseFirestore.instance);
  await repo.saveProfile(uid, testProfile());
  if (aiConsent) await repo.setAiConsent(uid);
  return uid;
}

/// Reads a document as the emulator admin (security rules bypassed). False when it does not exist.
Future<bool> adminDocExists(String path) async {
  final client = http.Client();
  try {
    final res = await client.get(
      Uri.parse('http://127.0.0.1:$_firestorePort/v1/projects/$projectId/databases/(default)/documents/$path'),
      headers: {'Authorization': 'Bearer owner'},
    );
    return res.statusCode == 200;
  } finally {
    client.close();
  }
}

/// Number of documents directly under a collection, read as the emulator admin.
Future<int> adminCount(String collectionPath) async {
  final client = http.Client();
  try {
    final res = await client.get(
      Uri.parse('http://127.0.0.1:$_firestorePort/v1/projects/$projectId/databases/(default)/documents/$collectionPath'),
      headers: {'Authorization': 'Bearer owner'},
    );
    if (res.statusCode != 200) throw StateError('admin list $collectionPath: ${res.statusCode}');
    final docs = (jsonDecode(res.body) as Map<String, dynamic>)['documents'] as List? ?? const [];
    return docs.length;
  } finally {
    client.close();
  }
}

Future<bool> accountExists(String uid) async {
  final client = http.Client();
  try {
    final res = await client.get(Uri.parse('http://127.0.0.1:$_authPort/emulator/v1/projects/$projectId/accounts'));
    final users = (jsonDecode(res.body) as Map<String, dynamic>)['users'] as List? ?? const [];
    return users.any((u) => (u as Map<String, dynamic>)['localId'] == uid);
  } finally {
    client.close();
  }
}

void phoneViewport(WidgetTester t) {
  t.view.physicalSize = const Size(824, 1830);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
}

List<Override> appOverrides() => [
      authActionsProvider.overrideWithValue(EmulatorGoogle()),
      readerProvider.overrideWithValue(FakeMealReader()),
      photoPickerProvider.overrideWithValue((_) async => plateJpeg),
    ];

/// Starts the app at the sign-in gate (or the intro, when [introSeen] is false).
Future<void> pumpApp(WidgetTester t, {bool introSeen = true}) async {
  SharedPreferences.setMockInitialValues({_onboardingSeenKey: introSeen});
  phoneViewport(t);
  await t.pumpWidget(ProviderScope(overrides: appOverrides(), child: const PlateWiseApp()));
  await t.pump();
}

/// Starts the app already signed in with a profile, on the home screen.
Future<void> pumpSignedIn(WidgetTester t, {bool aiConsent = true}) async {
  await seedSignedInUser(aiConsent: aiConsent);
  await pumpApp(t);
  await waitFor(t, find.text('Today'));
}

/// The Today hero's visible caption is "kcal left of N", "kcal over" or (no target) "kcal eaten".
Finder todayEatenText() => find.byWidgetPredicate((w) => w is Text && RegExp(r'^kcal (left of|over|eaten)').hasMatch(w.data ?? ''));

/// Polls the UI until [finder] matches. Emulator round trips happen between frames, so pumpAndSettle is not used.
Future<void> waitFor(WidgetTester t, Finder finder, {String? what, Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (true) {
    await t.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
    if (DateTime.now().isAfter(end)) throw TestFailure('timed out waiting for ${what ?? finder}');
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

Future<void> waitGone(WidgetTester t, Finder finder, {String? what, Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (true) {
    await t.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isEmpty) return;
    if (DateTime.now().isAfter(end)) throw TestFailure('still visible: ${what ?? finder}');
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

/// Lets queued emulator writes and listeners finish, then pumps the frames they cause.
Future<void> idle(WidgetTester t, [Duration d = const Duration(milliseconds: 800)]) async {
  await Future<void>.delayed(d);
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> tapText(WidgetTester t, String text) async {
  await waitFor(t, find.text(text));
  await t.tap(find.text(text).first);
  await idle(t, const Duration(milliseconds: 400));
}

Future<void> tapContaining(WidgetTester t, String text) async {
  await waitFor(t, find.textContaining(text));
  await t.tap(find.textContaining(text).first);
  await idle(t, const Duration(milliseconds: 400));
}

Future<void> goTab(WidgetTester t, String label) async {
  // Floating nav: idle tabs are icon-only, so they are found by tooltip. 'Settings' is the "You" tab.
  await t.tap(find.byTooltip(label == 'Settings' ? 'You' : label));
  await idle(t, const Duration(milliseconds: 400));
}

/// Polls an emulator read until [check] is true. Used for writes that finish after the UI has moved on.
Future<void> eventually(Future<bool> Function() check, String what) async {
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (!await check()) {
    if (DateTime.now().isAfter(end)) throw TestFailure('still false: $what');
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
}
