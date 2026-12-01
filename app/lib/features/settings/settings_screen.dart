import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/models/connection_state.dart';
import '../../core/theme/app_theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const _dohOptions = {
    'Cloudflare (1.1.1.1 DoH)': 'https://1.1.1.1/dns-query',
    'Quad9 Privacy (9.9.9.9 DoH)': 'https://9.9.9.9/dns-query',
    'AdGuard Zero-Log DoH': 'https://dns.adguard-dns.com/dns-query',
    'Google Public DoH': 'https://8.8.8.8/dns-query',
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AdaptiveController>();
    final s = ctrl.settings;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Style, Privacy & Controls',
                style: SkynetTheme.display(size: 24, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Customize your look, companion personality, and campus stealth protection.',
                style: SkynetTheme.display(
                  size: 13.5,
                  weight: FontWeight.w400,
                  color: SkynetTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 18),

              // 1. Live Theme Switcher (Default = Matrix Ghost Black & Green!)
              _SectionCard(
                title: 'VISUAL THEME PALETTE',
                children: [
                  GridView.count(
                    crossAxisCount:
                        MediaQuery.of(context).size.width >= 600 ? 4 : 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.75,
                    children: SkynetPalette.all.map((palette) {
                      final selected = s.themePreset == palette.id;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => ctrl.setThemePreset(palette.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.bgVoid,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? palette.primary
                                  : palette.borderSubtle,
                              width: selected ? 1.8 : 1.0,
                            ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: palette.primary
                                          .withValues(alpha: 0.25),
                                      blurRadius: 14,
                                    ),
                                  ]
                                : null,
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
                              Text(
                                palette.tagline,
                                style: SkynetTheme.mono(
                                  size: 9.5,
                                  color: palette.textSecondary,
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

              const SizedBox(height: 14),

              // 2. Personality & Companion
              _SectionCard(
                title: 'COMPANION & EXPERIENCE',
                children: [
                  _ToggleRow(
                    title: 'Nyx the Stealth Chameleon & Wordplay',
                    subtitle:
                        'Shows animated Nyx mascot and witty campus status quips on the Shield screen',
                    value: s.showCompanionMascot,
                    onChanged: (v) => ctrl.updateSettings(
                      s.copyWith(showCompanionMascot: v),
                    ),
                  ),
                  const Divider(height: 18),
                  _ToggleRow(
                    title: 'Auto-Dodge Campus Blocks',
                    subtitle:
                        'Automatically switches disguises and syncs fresh routes if campus Wi-Fi blocks a port',
                    value: s.autoMutateOnBlock,
                    onChanged: (v) => ctrl.updateSettings(
                      s.copyWith(autoMutateOnBlock: v),
                    ),
                  ),
                  const Divider(height: 18),
                  _ToggleRow(
                    title: 'Zero-Trace Privacy Hygiene',
                    subtitle:
                        'Automatically shreds temporary keys & session logs the instant you disconnect',
                    value: ctrl.zeroTraceMode,
                    onChanged: ctrl.setZeroTraceMode,
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // 3. Campus Routing Policy (Friendly Language!)
              _SectionCard(
                title: 'HOW SHOULD CAMPUS APPS WORK?',
                children: [
                  _RadioOption<RoutingMode>(
                    value: RoutingMode.bypassLan,
                    groupValue: s.routingMode,
                    title: 'Smart Default (Cloak Internet + Keep Wi-Fi Login)',
                    subtitle:
                        'Hides 100% of your web & app traffic while still letting local Wi-Fi login & printers work.',
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(routingMode: v)),
                  ),
                  const SizedBox(height: 8),
                  _RadioOption<RoutingMode>(
                    value: RoutingMode.splitCampus,
                    groupValue: s.routingMode,
                    title: 'Keep University Portals (.edu / .ac.*) Direct',
                    subtitle:
                        'Great if your college attendance or exam portal requires a campus IP while everything else stays cloaked.',
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(routingMode: v)),
                  ),
                  const SizedBox(height: 8),
                  _RadioOption<RoutingMode>(
                    value: RoutingMode.global,
                    groupValue: s.routingMode,
                    title: 'Total Blackout Cloak (100% Everything)',
                    subtitle:
                        'Routes every single packet through the encrypted stealth tunnel.',
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(routingMode: v)),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // 4. Operator / Host Unlock Card
              _SectionCard(
                title: 'HOST & OPERATOR CONTROLS',
                children: [
                  _ToggleRow(
                    title: 'Host / Operator Mode (For Server Admins)',
                    subtitle:
                        'Unlocks the Free Server & Friend Pass Generator, raw route inspector, and Anti-Block Lab',
                    value: s.operatorMode,
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(operatorMode: v)),
                  ),
                  if (s.operatorMode) ...[
                    const Divider(height: 20),
                    _ToggleRow(
                      title: 'Strict Kill Switch & WebRTC/STUN Guard',
                      subtitle:
                          'Blocks plaintext STUN/WebRTC IP leaks and enforces strict TUN routing',
                      value: s.enableStrictKillSwitch,
                      onChanged: (v) => ctrl.updateSettings(
                        s.copyWith(enableStrictKillSwitch: v),
                      ),
                    ),
                    if (!Platform.isAndroid) ...[
                      const SizedBox(height: 14),
                      _RadioOption<TunnelDriverMode>(
                        value: TunnelDriverMode.systemProxy,
                        groupValue: s.tunnelMode,
                        title: 'Zero-Admin System Proxy (Default)',
                        subtitle:
                            'No admin/root password needed. Routes via 127.0.0.1:${s.mixedPort}.',
                        onChanged: (v) =>
                            ctrl.updateSettings(s.copyWith(tunnelMode: v)),
                      ),
                      const SizedBox(height: 8),
                      _RadioOption<TunnelDriverMode>(
                        value: TunnelDriverMode.tunFullDevice,
                        groupValue: s.tunnelMode,
                        title: 'Full-Device Virtual TUN Adapter',
                        subtitle:
                            'Captures 100% of OS traffic (games, CLI). Requires Admin/sudo.',
                        onChanged: (v) =>
                            ctrl.updateSettings(s.copyWith(tunnelMode: v)),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      'ENCRYPTED DNS PROVIDER (DoH)',
                      style: SkynetTheme.mono(
                        size: 10.5,
                        weight: FontWeight.w700,
                        color: SkynetTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _dohOptions.entries.map((entry) {
                        final selected = s.dohServer == entry.value;
                        return ChoiceChip(
                          label: Text(entry.key),
                          selected: selected,
                          selectedColor:
                              SkynetTheme.emerald.withValues(alpha: 0.2),
                          backgroundColor: SkynetTheme.bgSurface,
                          side: BorderSide(
                            color: selected
                                ? SkynetTheme.emerald
                                : SkynetTheme.borderSubtle,
                          ),
                          labelStyle: SkynetTheme.mono(
                            size: 11.5,
                            color: selected
                                ? SkynetTheme.emerald
                                : SkynetTheme.textSecondary,
                          ),
                          onSelected: (_) => ctrl.updateSettings(
                            s.copyWith(dohServer: entry.value),
                          ),
                        );
                      }).toList(),
                    ),
                    if (!Platform.isAndroid) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ctrl.coreStatusText,
                              style: SkynetTheme.mono(
                                size: 11,
                                color: SkynetTheme.textSecondary,
                              ),
                            ),
                          ),
                          OutlinedButton(
                            onPressed: ctrl.isDownloadingCore
                                ? null
                                : () => ctrl.downloadCoreEngine(),
                            child: Text(
                              ctrl.isDownloadingCore
                                  ? 'Updating...'
                                  : 'Update Core',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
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
      padding: const EdgeInsets.all(16),
      decoration: SkynetTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: SkynetTheme.mono(
              size: 10.5,
              weight: FontWeight.w700,
              color: SkynetTheme.cyan,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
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
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: SkynetTheme.display(
                  size: 12.5,
                  weight: FontWeight.w400,
                  color: SkynetTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Switch(
          value: value,
          activeTrackColor: SkynetTheme.emerald.withValues(alpha: 0.35),
          activeThumbColor: SkynetTheme.emerald,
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
      borderRadius: BorderRadius.circular(12),
      onTap: () => onChanged(value),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? SkynetTheme.cyan.withValues(alpha: 0.08)
              : SkynetTheme.bgSurface,
          borderRadius: BorderRadius.circular(12),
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
            const SizedBox(width: 10),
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
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: SkynetTheme.display(
                      size: 12,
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
