import 'package:material_ui/material_ui.dart';

import 'kit/tokens.dart';
import 'log/log_screen.dart';
import 'progress/progress_screen.dart';
import 'settings/settings_screen.dart';
import 'today/today_screen.dart';

/// Today · Progress · [camera FAB] · Settings. Log is a full-screen route opened by the FAB.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  var _tab = 0;

  void _openLog() => Navigator.of(context).push(PageRouteBuilder<void>(
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => const LogScreen(),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ));

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Scaffold(
      body: switch (_tab) {
        0 => const TodayScreen(),
        1 => const ProgressScreen(),
        _ => const SettingsScreen(),
      },
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: SizedBox.square(
        dimension: 64,
        child: FloatingActionButton(
          tooltip: 'Add food',
          shape: const CircleBorder(),
          backgroundColor: s.primary,
          foregroundColor: s.onPrimary,
          elevation: 6,
          onPressed: _openLog,
          child: const Icon(Icons.photo_camera, size: 28),
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: PwSpace.sm,
        padding: EdgeInsets.zero,
        height: 72,
        child: Row(children: [
          _Dest(icon: Icons.today_outlined, selectedIcon: Icons.today, label: 'Today', selected: _tab == 0, onTap: () => setState(() => _tab = 0)),
          _Dest(icon: Icons.show_chart, selectedIcon: Icons.show_chart, label: 'Progress', selected: _tab == 1, onTap: () => setState(() => _tab = 1)),
          const SizedBox(width: 72),
          _Dest(icon: Icons.settings_outlined, selectedIcon: Icons.settings, label: 'Settings', selected: _tab == 2, onTap: () => setState(() => _tab = 2)),
        ]),
      ),
    );
  }
}

class _Dest extends StatelessWidget {
  const _Dest({required this.icon, required this.selectedIcon, required this.label, required this.selected, required this.onTap});
  final IconData icon, selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final color = selected ? s.primary : s.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onTap,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: PwSpace.lg, vertical: PwSpace.xs),
                decoration: BoxDecoration(
                    color: selected ? s.primaryContainer : Colors.transparent, borderRadius: BorderRadius.circular(999)),
                child: Icon(selected ? selectedIcon : icon, color: selected ? s.onPrimaryContainer : color),
              ),
              Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
            ]),
          ),
        ),
      ),
    );
  }
}
