import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import '../providers.dart';
import 'home.dart';
import 'intro_pages.dart';
import 'onboarding/onboarding_screen.dart';

class PlateWiseApp extends StatelessWidget {
  const PlateWiseApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'PlateWise',
        theme: tvcTheme(const Color(0xFF2E7D5B)),
        darkTheme: tvcTheme(const Color(0xFF2E7D5B), brightness: Brightness.dark),
        home: const TvcOnboardingGate(pages: introPages, child: _Gate()),
      );
}

/// Signed out → sign in; no profile yet → onboarding; otherwise the app.
class _Gate extends ConsumerWidget {
  const _Gate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authUserProvider);
    if (user.isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (user.value == null) return const _SignIn();
    final profile = ref.watch(profileProvider);
    if (profile.isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (profile.value == null) {
      return OnboardingScreen(
        today: ymd(ref.read(clockProvider)()),
        onDone: (p) => ref.read(repoProvider).saveProfile(user.value!.uid, p),
      );
    }
    return const HomeScreen();
  }
}

class _SignIn extends StatelessWidget {
  const _SignIn();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('PlateWise', style: Theme.of(context).textTheme.headlineLarge),
              const SizedBox(height: 8),
              const Text('Snap your plate, know your calories.', textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider()),
                child: const Text('Continue with Google'),
              ),
            ]),
          ),
        ),
      );
}
