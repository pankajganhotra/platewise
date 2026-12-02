import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import 'firebase_options.dart';
import 'ui/app.dart';

/// Web OAuth client (client_type 3 in google-services.json); Google sign-in needs it for the ID token.
const _webClientId = '643509056316-4uanecrstrqnmtf8ht14qhdt5uk8i7na.apps.googleusercontent.com';

Future<void> main() async {
  await bootstrapFirebase(options: DefaultFirebaseOptions.currentPlatform);
  runApp(ProviderScope(
    overrides: [authActionsProvider.overrideWithValue(FirebaseAuthActions(serverClientId: _webClientId))],
    child: const PlateWiseApp(),
  ));
}
