import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/engine/adaptive_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';
import 'features/profiles/profiles_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/setup_wizard/free_setup_screen.dart';
import 'features/speed/speed_screen.dart';

class SkynetAppShell extends StatefulWidget {
  const SkynetAppShell({super.key});

  @override
  State<SkynetAppShell> createState() => _SkynetAppShellState();
}

class _SkynetAppShellState extends State<SkynetAppShell> {
  String _activeTabId = 'shield';

  static const _tabs = [
    _NavItem('shield', 'Shield', Icons.shield_outlined, Icons.shield_rounded),
    _NavItem('speed', 'Speed', Icons.speed_outlined, Icons.speed_rounded),
    _NavItem('passes', 'Passes', Icons.vpn_key_outlined, Icons.vpn_key_rounded),
    _NavItem('host', 'Self-Host', Icons.dns_outlined, Icons.dns_rounded),
    _NavItem('settings', 'Settings', Icons.tune_outlined, Icons.tune_rounded),
  ];

  void _goToId(String id) {
    if (id == _activeTabId) return;
    setState(() => _activeTabId = id);
  }

  Widget _buildPage() {
    switch (_activeTabId) {
      case 'shield':
        return HomeScreen(
          onOpenSelfHost: () => _goToId('host'),
          onOpenSpeedAndCheck: () => _goToId('speed'),
        );
      case 'speed':
        return const SpeedScreen();
      case 'passes':
        return const ProfilesScreen();
      case 'host':
        return FreeSetupScreen(onProfileCreated: () => _goToId('shield'));
      case 'settings':
      default:
        return const SettingsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 840;
    final ctrl = context.watch<AdaptiveController>();

    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: KeyedSubtree(
        key: ValueKey('$_activeTabId-${ctrl.settings.themePreset.name}'),
        child: _buildPage(),
      ),
    );

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            Container(
              width: 224,
              decoration: BoxDecoration(
                color: SkynetTheme.bgSurface,
                border: Border(
                  right: BorderSide(color: SkynetTheme.borderSubtle),
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 26,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: ctrl.isConnected
                                    ? SkynetTheme.cyan
                                    : SkynetTheme.crimson,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Skynet',
                              style: SkynetTheme.display(
                                size: 18,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                      ..._tabs.map((item) {
                        final active = _activeTabId == item.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _goToId(item.id),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? SkynetTheme.cyan.withValues(alpha: 0.12)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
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
                                  const SizedBox(width: 13),
                                  Text(
                                    item.label,
                                    style: SkynetTheme.display(
                                      size: 14.5,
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
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          ctrl.isConnected ? 'Protected' : 'Unprotected',
                          style: SkynetTheme.mono(
                            size: 11.5,
                            color: ctrl.isConnected
                                ? SkynetTheme.cyan
                                : SkynetTheme.textMuted,
                          ),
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

    return Scaffold(
      body: SafeArea(child: body),
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: SkynetTheme.bgSurface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: SkynetTheme.borderSubtle),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: _tabs.map((item) {
              final active = _activeTabId == item.id;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _goToId(item.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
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
                        const SizedBox(height: 4),
                        Text(
                          item.label,
                          style: SkynetTheme.display(
                            size: 11,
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
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final String id;
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const _NavItem(this.id, this.label, this.icon, this.activeIcon);
}
