import 'package:material_ui/material_ui.dart';

import 'kit/tokens.dart';
import 'log/log_screen.dart';
import 'progress/progress_screen.dart';
import 'settings/settings_screen.dart';
import 'today/today_screen.dart';

/// Floating capsule nav: Today, Log, Progress, You. Log is a full-screen route (it has its own close).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  var _tab = 0;

  void _openLog([String? meal]) => Navigator.of(context).push(PageRouteBuilder<void>(
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => LogScreen(meal: meal),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ));

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Scaffold(
      extendBody: true,
      body: Stack(children: [
        Positioned.fill(
          child: switch (_tab) {
            0 => TodayScreen(onAdd: _openLog),
            1 => const ProgressScreen(),
            _ => const SettingsScreen(),
          },
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Container(
              height: 120,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [s.surface.withValues(alpha: 0), s.surface]),
              ),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 18 + MediaQuery.paddingOf(context).bottom,
          child: Container(
            height: 64,
            padding: const EdgeInsets.all(PwSpace.sm),
            decoration: BoxDecoration(
              color: s.surfaceContainerLow,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: s.outlineVariant),
              boxShadow: const [BoxShadow(color: Color(0x26143028), blurRadius: 24, offset: Offset(0, 8))],
            ),
            child: Row(children: [
              _Dest(icon: Icons.donut_large_outlined, label: 'Today', selected: _tab == 0, onTap: () => setState(() => _tab = 0)),
              _Dest(tooltip: 'Add food', icon: Icons.photo_camera_outlined, label: 'Log', selected: false, onTap: _openLog),
              _Dest(icon: Icons.show_chart, label: 'Progress', selected: _tab == 1, onTap: () => setState(() => _tab = 1)),
              _Dest(icon: Icons.person_outline, label: 'You', selected: _tab == 2, onTap: () => setState(() => _tab = 2)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Dest extends StatelessWidget {
  const _Dest({this.tooltip, required this.icon, required this.label, required this.selected, required this.onTap});
  final String? tooltip;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final color = selected ? s.onPrimary : s.onSurfaceVariant;
    final showLabel = selected && MediaQuery.textScalerOf(context).scale(16) < 24; // idle tabs: icon only (a 16 sp label for all four does not fit 390 dp)
    return Expanded(
      flex: selected ? 3 : 2,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: ExcludeSemantics(
          child: Tooltip(
            message: tooltip ?? label,
            child: Material(
              color: selected ? s.primary : Colors.transparent,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onTap,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, color: color, size: 24),
                      if (showLabel) ...[
                        const SizedBox(width: 6),
                        Text(label, maxLines: 1, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color, fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
