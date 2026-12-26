import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import '../../providers.dart';
import '../onboarding/onboarding_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDeleteAccount(context, appName: 'PlateWise', what: 'profile, food log, weights and favourites');
    if (!ok) return;
    // Read everything first: deleting the profile swaps the screen, which unmounts this widget.
    final repo = ref.read(repoProvider);
    final uid = ref.read(uidProvider)!;
    final auth = ref.read(authActionsProvider);
    await repo.deleteAccount(uid);
    await auth.deleteUser();
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(children: [
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: const Text('Edit profile'),
          subtitle: const Text('Weight, goal, activity and pace'),
          enabled: profile != null,
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (ctx) => OnboardingScreen(
              initial: profile,
              today: ymd(ref.read(clockProvider)()),
              onDone: (p) async {
                await ref.read(repoProvider).saveProfile(ref.read(uidProvider)!, p);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          )),
        ),
        const ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('About estimates'),
          subtitle: Text('Photo and text logs are read by Google Gemini and are estimates. PlateWise is not medical advice.'),
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Sign out'),
          onTap: () => ref.read(authActionsProvider).signOut(),
        ),
        ListTile(
          leading: const Icon(Icons.delete_forever_outlined),
          title: const Text('Delete account'),
          onTap: () => _delete(context, ref),
        ),
      ]),
    );
  }
}
