import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import '../providers.dart';
import 'home.dart';
import 'kit/tokens.dart';
import 'intro_pages.dart';
import 'onboarding/onboarding_screen.dart';

class PlateWiseApp extends StatelessWidget {
  const PlateWiseApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'PlateWise',
        theme: pwTheme(Brightness.light),
        darkTheme: pwTheme(Brightness.dark),
        builder: kIsWeb ? (context, child) => WebFrame(child: child!) : null,
        home: TvcOnboardingGate(pages: introPages, child: _Gate()),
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

class _SignIn extends ConsumerWidget {
  const _SignIn();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PwSpace.gutter),
          child: Column(children: [
            const Spacer(flex: 3),
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: s.primaryContainer, borderRadius: BorderRadius.circular(PwRadius.lg)),
              child: Icon(Icons.restaurant, size: 48, color: s.onPrimaryContainer),
            ),
            const SizedBox(height: PwSpace.xl),
            FittedBox(fit: BoxFit.scaleDown, child: Text('PlateWise', maxLines: 1, softWrap: false, style: text.displaySmall)),
            const SizedBox(height: PwSpace.sm),
            Text('Snap your plate, know your calories.',
                textAlign: TextAlign.center, style: text.bodyLarge?.copyWith(color: s.onSurfaceVariant)),
            const Spacer(flex: 4),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(shape: const StadiumBorder()),
                onPressed: () => ref.read(authActionsProvider).signInWithGoogle(),
                icon: const Icon(Icons.account_circle_outlined),
                label: const Text('Continue with Google'),
              ),
            ),
            const SizedBox(height: PwSpace.md),
            Text('Your meals stay on your account. Photos are read by AI and not stored.',
                textAlign: TextAlign.center, style: text.labelMedium?.copyWith(color: s.onSurfaceVariant)),
            const SizedBox(height: PwSpace.xl),
          ]),
        ),
      ),
    );
  }
}
