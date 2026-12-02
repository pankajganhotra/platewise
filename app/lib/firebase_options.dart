// Public Firebase client config (web). Safe to commit; access is enforced by Auth and Firestore rules.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  /// Web only. On Android, Firebase reads android/app/google-services.json, so this returns null there.
  static FirebaseOptions? get currentPlatform => kIsWeb ? web : null;

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBaiySGA8QLRcZtjaZlp8EKVLg7jezffMw',
    appId: '1:643509056316:web:c2ecd5c18be9aa1e592439',
    messagingSenderId: '643509056316',
    projectId: 'tvc-platewise',
    authDomain: 'tvc-platewise.firebaseapp.com',
    storageBucket: 'tvc-platewise.firebasestorage.app',
  );
}
