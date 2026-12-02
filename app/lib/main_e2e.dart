// Web entry for the end-to-end suite in e2e/. Talks only to the local Auth and Firestore emulators and
// replaces native Google sign-in and Gemini with fixtures. The Android build never imports this file.
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:tvc_core/tvc_core.dart';

import 'ai/meal_reader.dart';
import 'domain/food.dart';
import 'providers.dart';
import 'ui/app.dart';

const _projectId = 'demo-platewise';
const _password = 'e2e-password';

const _plateJson = '''
{"items":[
 {"name":"roti","portion_text":"2 pieces","grams":80,"kcal":240,"protein_g":8,"carbs_g":44,"fat_g":4,"confidence":0.92},
 {"name":"dal tadka","portion_text":"1 bowl","grams":180,"kcal":210,"protein_g":10,"carbs_g":26,"fat_g":7,"confidence":0.85},
 {"name":"aloo gobi","portion_text":"1/2 bowl","grams":100,"kcal":120,"protein_g":3,"carbs_g":14,"fat_g":6,"confidence":0.4},
 {"name":"Cooking oil/ghee","portion_text":"1 tbsp","grams":14,"kcal":120,"protein_g":0,"carbs_g":0,"fat_g":14,"confidence":0.6}
],"meal_guess":"lunch"}
''';

final _photo = Uint8List.fromList(img.encodeJpg(img.Image(width: 8, height: 8)));

class _FixtureReader implements MealReader {
  _FixtureReader(this.mode);
  final String mode;

  Future<List<FoodItem>> _read() async => parseMealJson(mode == 'unreadable' ? 'not json' : _plateJson);

  @override
  Future<List<FoodItem>> fromImage(Uint8List jpeg) => _read();

  @override
  Future<List<FoodItem>> fromText(String text) => _read();
}

/// Email and password on the Auth emulator stand in for Google. The account is created on first use.
class _EmulatorAuthActions implements AuthActions {
  _EmulatorAuthActions(this.user);
  final String user;

  String get _email => '$user@e2e.test';

  @override
  Future<void> signInWithGoogle() async {
    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email, password: _password);
    } on FirebaseAuthException catch (e) {
      if (e.code != 'email-already-in-use') rethrow;
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email, password: _password);
    }
  }

  @override
  Future<void> signOut() => FirebaseAuth.instance.signOut();

  @override
  Future<void> deleteUser() async {
    final current = FirebaseAuth.instance.currentUser;
    if (current != null) await current.delete();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SemanticsBinding.instance.ensureSemantics();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'fake-api-key',
      appId: '1:1234567890:web:e2e',
      messagingSenderId: '1234567890',
      projectId: _projectId,
    ),
  );
  await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
  FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8085);
  final q = Uri.base.queryParameters;
  runApp(ProviderScope(
    overrides: [
      authActionsProvider.overrideWithValue(_EmulatorAuthActions(q['user'] ?? 'e2e')),
      readerProvider.overrideWithValue(_FixtureReader(q['reader'] ?? 'plate')),
      photoPickerProvider.overrideWithValue((_) async => _photo),
    ],
    child: const PlateWiseApp(),
  ));
}
