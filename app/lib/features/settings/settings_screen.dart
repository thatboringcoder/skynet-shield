import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/models/connection_state.dart';
import '../../core/theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _showAdvanced = false;

  static const _dohOptions = {
    'Quad9 (9.9.9.9)': 'https://9.9.9.9/dns-query',
    'Cloudflare (1.1.1.1)': 'https://1.1.1.1/dns-query',
    'AdGuard DNS': 'https://dns.adguard-dns.com/dns-query',
    'Google (8.8.8.8)': 'https://8.8.8.8/dns-query',
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AdaptiveController>();
    final s = ctrl.settings;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Settings',
                style: SkynetTheme.display(size: 26, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Theme, campus app routing, and privacy defaults.',
                style: SkynetTheme.display(
                  size: 14,
                  weight: FontWeight.w400,
                  color: SkynetTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 28),

              // Theme Switcher
              _SectionCard(
                title: 'Theme',
                children: [
                  GridView.count(
                    crossAxisCount:
                        MediaQuery.of(context).size.width >= 600 ? 4 : 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.75,
                    children: SkynetPalette.all.map((palette) {
                      final selected = s.themePreset == palette.id;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => ctrl.setThemePreset(palette.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: palette.bgVoid,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? palette.primary
                                  : palette.borderSubtle,
                              width: selected ? 1.8 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: palette.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: palette.secondary,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (selected)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 16,
                                      color: palette.primary,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                palette.name,
                                style: SkynetTheme.display(
                                  size: 13.5,
                                  weight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Campus Routing
              _SectionCard(
                title: 'Campus Wi-Fi Routing',
                children: [
                  _RadioOption<RoutingMode>(
                    value: RoutingMode.bypassLan,
                    groupValue: s.routingMode,
                    title: 'Recommended (Bypass Local LAN)',
                    subtitle:
                        'Encrypts internet traffic while keeping local campus network printers & intranet reachable.',
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(routingMode: v)),
                  ),
                  const SizedBox(height: 10),
                  _RadioOption<RoutingMode>(
                    value: RoutingMode.splitCampus,
                    groupValue: s.routingMode,
                    title: 'Keep .edu & University Portals Direct',
                    subtitle:
                        'Useful if your attendance or exam site requires your campus IP.',
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(routingMode: v)),
                  ),
                  const SizedBox(height: 10),
                  _RadioOption<RoutingMode>(
                    value: RoutingMode.global,
                    groupValue: s.routingMode,
                    title: 'Tunnel Everything',
                    subtitle: 'Sends 100% of traffic through the VPN.',
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(routingMode: v)),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Behavior & Privacy
              _SectionCard(
                title: 'Reliability & Privacy',
                children: [
                  _ToggleRow(
                    title: 'Auto-switch when blocked',
                    subtitle:
                        'Automatically tries backup routes & TLS fragmentation if a port gets blocked',
                    value: s.autoMutateOnBlock,
                    onChanged: (v) => ctrl.updateSettings(
                      s.copyWith(autoMutateOnBlock: v),
                    ),
                  ),
                  const Divider(height: 24),
                  _ToggleRow(
                    title: 'Wipe session traces on disconnect',
                    subtitle:
                        'Clears temporary configs & logs every time you disconnect',
                    value: ctrl.zeroTraceMode,
                    onChanged: ctrl.setZeroTraceMode,
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Clean Collapsible Advanced Section
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _showAdvanced = !_showAdvanced),
                  icon: Icon(
                    _showAdvanced
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _showAdvanced
                        ? 'Hide advanced options'
                        : 'Advanced network options',
                  ),
                ),
              ),

              if (_showAdvanced) ...[
                const SizedBox(height: 8),
                _SectionCard(
                  title: 'Advanced',
                  children: [
                    _ToggleRow(
                      title: 'Show technical route tags on Home',
                      subtitle:
                          'Displays protocol, port, and uTLS fingerprint details',
                      value: s.operatorMode,
                      onChanged: (v) =>
                          ctrl.updateSettings(s.copyWith(operatorMode: v)),
                    ),
                    const Divider(height: 22),
                    _ToggleRow(
                      title: 'Block STUN / WebRTC leaks',
                      subtitle: 'Prevents browser WebRTC IP discovery',
                      value: s.enableStrictKillSwitch,
                      onChanged: (v) => ctrl.updateSettings(
                        s.copyWith(enableStrictKillSwitch: v),
                      ),
                    ),
                    if (!Platform.isAndroid) ...[
                      const SizedBox(height: 16),
                      _RadioOption<TunnelDriverMode>(
                        value: TunnelDriverMode.systemProxy,
                        groupValue: s.tunnelMode,
                        title: 'System Proxy Mode (No Admin Needed)',
                        subtitle:
                            'Routes browser & app traffic via 127.0.0.1:${s.mixedPort}.',
                        onChanged: (v) =>
                            ctrl.updateSettings(s.copyWith(tunnelMode: v)),
                      ),
                      const SizedBox(height: 10),
                      _RadioOption<TunnelDriverMode>(
                        value: TunnelDriverMode.tunFullDevice,
                        groupValue: s.tunnelMode,
                        title: 'Full-Device TUN Adapter',
                        subtitle:
                            'Captures all OS traffic (requires Admin / sudo).',
                        onChanged: (v) =>
                            ctrl.updateSettings(s.copyWith(tunnelMode: v)),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Encrypted DNS (DoH)',
                      style: SkynetTheme.display(
                        size: 13,
                        weight: FontWeight.w600,
                        color: SkynetTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _dohOptions.entries.map((entry) {
                        final selected = s.dohServer == entry.value;
                        return ChoiceChip(
                          label: Text(entry.key),
                          selected: selected,
                          selectedColor:
                              SkynetTheme.cyan.withValues(alpha: 0.18),
                          backgroundColor: SkynetTheme.bgSurface,
                          side: BorderSide(
                            color: selected
                                ? SkynetTheme.cyan
                                : SkynetTheme.borderSubtle,
                          ),
                          labelStyle: SkynetTheme.mono(
                            size: 11.5,
                            color: selected
                                ? SkynetTheme.cyan
                                : SkynetTheme.textSecondary,
                          ),
                          onSelected: (_) => ctrl.updateSettings(
                            s.copyWith(dohServer: entry.value),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SectionCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: SkynetTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: SkynetTheme.display(
              size: 15,
              weight: FontWeight.w700,
              color: SkynetTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: SkynetTheme.display(size: 14.5, weight: FontWeight.w600),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: SkynetTheme.display(
                  size: 13,
                  weight: FontWeight.w400,
                  color: SkynetTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Switch(
          value: value,
          activeTrackColor: SkynetTheme.cyan.withValues(alpha: 0.35),
          activeThumbColor: SkynetTheme.cyan,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _RadioOption<T> extends StatelessWidget {
  final T value;
  final T groupValue;
  final String title;
  final String subtitle;
  final ValueChanged<T> onChanged;

  const _RadioOption({
    required this.value,
    required this.groupValue,
    required this.title,
    required this.subtitle,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selected = value == groupValue;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => onChanged(value),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? SkynetTheme.cyan.withValues(alpha: 0.08)
              : SkynetTheme.bgSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? SkynetTheme.cyan.withValues(alpha: 0.55)
                : SkynetTheme.borderSubtle,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? SkynetTheme.cyan : SkynetTheme.textMuted,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: SkynetTheme.display(
                      size: 14,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: SkynetTheme.display(
                      size: 12.8,
                      weight: FontWeight.w400,
                      color: SkynetTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
