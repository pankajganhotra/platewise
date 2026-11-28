import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import 'ai/meal_reader.dart';
import 'data/repo.dart';
import 'domain/body.dart';
import 'domain/food.dart';

final dbProvider = Provider<FirebaseFirestore>((_) => FirebaseFirestore.instance);
final repoProvider = Provider((ref) => PlateWiseRepo(ref.watch(dbProvider)));
final readerProvider = Provider<MealReader>((_) => GeminiMealReader());
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

final authUserProvider = StreamProvider<User?>((_) => FirebaseAuth.instance.authStateChanges());
final uidProvider = Provider<String?>((ref) => ref.watch(authUserProvider).value?.uid);

/// Camera (true) or gallery (false) → raw image bytes, null when cancelled.
final photoPickerProvider = Provider<Future<Uint8List?> Function(bool camera)>((_) => (camera) async {
      final f = await ImagePicker().pickImage(source: camera ? ImageSource.camera : ImageSource.gallery);
      return f?.readAsBytes();
    });

String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

final userDocProvider = StreamProvider<Map<String, dynamic>?>((ref) {
  final uid = ref.watch(uidProvider);
  return uid == null ? Stream.value(null) : ref.watch(repoProvider).user(uid);
});

final profileProvider = StreamProvider<Profile?>((ref) {
  final uid = ref.watch(uidProvider);
  return uid == null ? Stream.value(null) : ref.watch(repoProvider).profile(uid);
});

final dayProvider = StreamProvider.family<List<MealEntry>, String>((ref, date) {
  final uid = ref.watch(uidProvider);
  return uid == null ? Stream.value(const []) : ref.watch(repoProvider).day(uid, date);
});

final weightsProvider = StreamProvider<Map<String, int>>((ref) {
  final uid = ref.watch(uidProvider);
  return uid == null ? Stream.value(const {}) : ref.watch(repoProvider).weights(uid);
});

final recentsProvider = StreamProvider<List<MealEntry>>((ref) {
  final uid = ref.watch(uidProvider);
  return uid == null ? Stream.value(const []) : ref.watch(repoProvider).recents(uid);
});

final favouritesProvider = StreamProvider<List<MealEntry>>((ref) {
  final uid = ref.watch(uidProvider);
  return uid == null ? Stream.value(const []) : ref.watch(repoProvider).favourites(uid);
});

final rangeProvider = StreamProvider.family<List<MealEntry>, (String, String)>((ref, r) {
  final uid = ref.watch(uidProvider);
  return uid == null ? Stream.value(const []) : ref.watch(repoProvider).range(uid, r.$1, r.$2);
});

abstract class AuthActions {
  Future<void> signOut();

  /// Deletes the Auth user, signing in again with Google first if Firebase asks for a recent login.
  Future<void> deleteUser();
}

class FirebaseAuthActions implements AuthActions {
  @override
  Future<void> signOut() => FirebaseAuth.instance.signOut();

  @override
  Future<void> deleteUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') rethrow;
      await user.reauthenticateWithProvider(GoogleAuthProvider());
      await user.delete();
    }
  }
}

final authActionsProvider = Provider<AuthActions>((_) => FirebaseAuthActions());
