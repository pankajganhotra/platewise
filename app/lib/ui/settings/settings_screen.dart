import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers.dart';
import '../onboarding/onboarding_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => const _DeleteDialog());
    if (ok != true) return;
    await ref.read(repoProvider).deleteAccount(ref.read(uidProvider)!);
    final auth = ref.read(authActionsProvider);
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

/// Owns its controller so the closing animation never builds a disposed one.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog();

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Delete account?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('This deletes your profile, food log, weights and favourites, and your PlateWise account. '
              'It cannot be undone. Type DELETE to confirm.'),
          TextField(key: const Key('confirmDelete'), controller: _c, onChanged: (_) => setState(() {})),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: _c.text == 'DELETE' ? () => Navigator.pop(context, true) : null, child: const Text('Delete')),
        ],
      );
}
