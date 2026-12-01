import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/engine/adaptive_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/diagnostics/diagnostics_screen.dart';
import 'features/home/home_screen.dart';
import 'features/profiles/profiles_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/setup_wizard/free_setup_screen.dart';

class SkynetAppShell extends StatefulWidget {
  const SkynetAppShell({super.key});

  @override
  State<SkynetAppShell> createState() => _SkynetAppShellState();
}

class _SkynetAppShellState extends State<SkynetAppShell> {
  int _index = 0;

  static const _destinations = [
    _NavItem('Shield', Icons.shield_outlined, Icons.shield_rounded),
    _NavItem('Routes', Icons.hub_outlined, Icons.hub_rounded),
    _NavItem('Probe', Icons.radar_outlined, Icons.radar_rounded),
    _NavItem('Free Setup', Icons.rocket_launch_outlined, Icons.rocket_launch_rounded),
    _NavItem('Settings', Icons.tune_outlined, Icons.tune_rounded),
  ];

  void _goToTab(int next) {
    if (next == _index) return;
    setState(() => _index = next);
  }

  Widget _buildPage() {
    switch (_index) {
      case 0:
        return HomeScreen(onNavigateTab: _goToTab);
      case 1:
        return const ProfilesScreen();
      case 2:
        return const DiagnosticsScreen();
      case 3:
        return FreeSetupScreen(onProfileCreated: () => _goToTab(0));
      case 4:
      default:
        return const SettingsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 820;
    final ctrl = context.watch<AdaptiveController>();

    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.015),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey(_index),
        child: _buildPage(),
      ),
    );

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            // Desktop Obsidian Navigation Rail (Windows / Linux)
            Container(
              width: 214,
              decoration: const BoxDecoration(
                color: SkynetTheme.bgSurface,
                border: Border(
                  right: BorderSide(color: SkynetTheme.borderSubtle),
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: ctrl.isConnected
                                    ? SkynetTheme.emerald
                                    : (ctrl.lastError != null
                                        ? SkynetTheme.crimson
                                        : SkynetTheme.cyan),
                                boxShadow: [
                                  BoxShadow(
                                    color: (ctrl.isConnected
                                            ? SkynetTheme.emerald
                                            : SkynetTheme.cyan)
                                        .withValues(alpha: 0.6),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'SKYNET',
                              style: SkynetTheme.display(
                                size: 17,
                                weight: FontWeight.w700,
                                letterSpacing: 1.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      ...List.generate(_destinations.length, (i) {
                        final item = _destinations[i];
                        final active = _index == i;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: () => _goToTab(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? SkynetTheme.cyan.withValues(alpha: 0.12)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: active
                                      ? SkynetTheme.cyan.withValues(alpha: 0.45)
                                      : Colors.transparent,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    active ? item.activeIcon : item.icon,
                                    size: 20,
                                    color: active
                                        ? SkynetTheme.cyan
                                        : SkynetTheme.textMuted,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    item.label,
                                    style: SkynetTheme.display(
                                      size: 14,
                                      weight: active
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: active
                                          ? SkynetTheme.textPrimary
                                          : SkynetTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: SkynetTheme.bgCard,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: SkynetTheme.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ctrl.isConnected ? 'TUNNEL LOCKED' : 'ENGINE READY',
                              style: SkynetTheme.mono(
                                size: 10,
                                weight: FontWeight.w700,
                                color: ctrl.isConnected
                                    ? SkynetTheme.emerald
                                    : SkynetTheme.cyan,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Local Mixed Proxy\n127.0.0.1:${ctrl.settings.mixedPort}',
                              style: SkynetTheme.mono(
                                size: 11,
                                color: SkynetTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(child: SafeArea(child: body)),
          ],
        ),
      );
    }

    // Mobile / Android Obsidian Floating Pill Bottom Bar
    return Scaffold(
      body: SafeArea(child: body),
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: SkynetTheme.bgSurface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: SkynetTheme.borderGlow),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(_destinations.length, (i) {
              final item = _destinations[i];
              final active = _index == i;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _goToTab(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: active
                          ? SkynetTheme.cyan.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          active ? item.activeIcon : item.icon,
                          size: 21,
                          color: active
                              ? SkynetTheme.cyan
                              : SkynetTheme.textMuted,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          style: SkynetTheme.display(
                            size: 10.5,
                            weight: active ? FontWeight.w700 : FontWeight.w500,
                            color: active
                                ? SkynetTheme.cyan
                                : SkynetTheme.textMuted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const _NavItem(this.label, this.icon, this.activeIcon);
}
