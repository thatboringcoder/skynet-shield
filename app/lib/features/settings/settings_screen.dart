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
                'Security & Stealth Settings',
                style: SkynetTheme.display(size: 24, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Hardened anti-leak controls, encrypted DNS-over-HTTPS, and adaptive failover tuning.',
                style: SkynetTheme.display(
                  size: 13.5,
                  weight: FontWeight.w400,
                  color: SkynetTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 18),

              // Adaptive Stealth Section
              _SectionCard(
                title: 'STEALTH & ANTI-BLOCK INTELLIGENCE',
                children: [
                  _ToggleRow(
                    title: 'Auto-Mutate When Blocked',
                    subtitle:
                        'Automatically switch ports, Clean IPs, and TLS fragmentation if campus DPI resets the tunnel',
                    value: s.autoMutateOnBlock,
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(autoMutateOnBlock: v)),
                  ),
                  const Divider(height: 18),
                  _ToggleRow(
                    title: 'Zero-Trace Privacy Hygiene',
                    subtitle:
                        'Wipe runtime logs & overwrite config keys (0600) immediately on disconnect',
                    value: ctrl.zeroTraceMode,
                    onChanged: ctrl.setZeroTraceMode,
                  ),
                  const Divider(height: 18),
                  _ToggleRow(
                    title: 'Strict Kill Switch & WebRTC/STUN Guard',
                    subtitle:
                        'Blocks plaintext STUN/WebRTC IP leaks and enforces strict TUN routing',
                    value: s.enableStrictKillSwitch,
                    onChanged: (v) => ctrl
                        .updateSettings(s.copyWith(enableStrictKillSwitch: v)),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Tunnel Driver Mode (Desktop)
              if (!Platform.isAndroid) ...[
                _SectionCard(
                  title: 'TUNNEL DRIVER MODE',
                  children: [
                    _RadioOption<TunnelDriverMode>(
                      value: TunnelDriverMode.systemProxy,
                      groupValue: s.tunnelMode,
                      title: 'Zero-Admin System Proxy (Recommended)',
                      subtitle:
                          'Works without Administrator/Root password. Routes browsers & apps cleanly via 127.0.0.1:${s.mixedPort}.',
                      onChanged: (v) =>
                          ctrl.updateSettings(s.copyWith(tunnelMode: v)),
                    ),
                    const SizedBox(height: 8),
                    _RadioOption<TunnelDriverMode>(
                      value: TunnelDriverMode.tunFullDevice,
                      groupValue: s.tunnelMode,
                      title: 'Full-Device Virtual TUN Adapter',
                      subtitle:
                          'Captures 100% of OS traffic (games, CLI, terminals). Requires Admin on Windows or sudo on Linux.',
                      onChanged: (v) =>
                          ctrl.updateSettings(s.copyWith(tunnelMode: v)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              // Routing Mode
              _SectionCard(
                title: 'CAMPUS ROUTING POLICY',
                children: [
                  _RadioOption<RoutingMode>(
                    value: RoutingMode.bypassLan,
                    groupValue: s.routingMode,
                    title: 'Bypass Local LAN & Campus Wi-Fi Gateway',
                    subtitle:
                        'Tunnels all internet traffic while keeping local 10.x/192.168.x portals & printers reachable.',
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(routingMode: v)),
                  ),
                  const SizedBox(height: 8),
                  _RadioOption<RoutingMode>(
                    value: RoutingMode.splitCampus,
                    groupValue: s.routingMode,
                    title: 'Split Campus Intranet (.edu / .ac.* Direct)',
                    subtitle:
                        'Keeps university LMS/exam portals direct while cloaking all external internet traffic.',
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(routingMode: v)),
                  ),
                  const SizedBox(height: 8),
                  _RadioOption<RoutingMode>(
                    value: RoutingMode.global,
                    groupValue: s.routingMode,
                    title: 'Global Maximum Cloaking',
                    subtitle:
                        'Forces 100% of traffic through the encrypted stealth tunnel.',
                    onChanged: (v) =>
                        ctrl.updateSettings(s.copyWith(routingMode: v)),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Encrypted DNS
              _SectionCard(
                title: 'ENCRYPTED DNS-OVER-HTTPS (ZERO DNS LEAKS)',
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _dohOptions.entries.map((entry) {
                      final selected = s.dohServer == entry.value;
                      return ChoiceChip(
                        label: Text(entry.key),
                        selected: selected,
                        selectedColor: SkynetTheme.emerald.withValues(alpha: 0.2),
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
                        onSelected: (_) => ctrl
                            .updateSettings(s.copyWith(dohServer: entry.value)),
                      );
                    }).toList(),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Core Engine Panel
              _SectionCard(
                title: 'OPEN-SOURCE VPN ENGINE (sing-box)',
                children: [
                  Row(
                    children: [
                      Icon(
                        ctrl.coreInstalled
                            ? Icons.verified_rounded
                            : Icons.warning_amber_rounded,
                        color: ctrl.coreInstalled
                            ? SkynetTheme.emerald
                            : SkynetTheme.amber,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          ctrl.coreStatusText,
                          style: SkynetTheme.mono(
                            size: 11.5,
                            color: SkynetTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!Platform.isAndroid) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: ctrl.isDownloadingCore
                              ? null
                              : () => ctrl.downloadCoreEngine(),
                          icon: const Icon(Icons.download_rounded, size: 17),
                          label: Text(
                            ctrl.isDownloadingCore
                                ? 'Downloading...'
                                : (ctrl.coreInstalled
                                    ? 'Reinstall / Update Core'
                                    : 'Auto-Download sing-box'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: () => ctrl.refreshCoreStatus(),
                          child: const Text('Recheck'),
                        ),
                      ],
                    ),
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
