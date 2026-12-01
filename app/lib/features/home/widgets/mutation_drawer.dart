import 'package:flutter/material.dart';
import '../../../core/engine/adaptive_controller.dart';
import '../../../core/theme/app_theme.dart';

/// Quick Anti-Block "Mutation Lab" bottom sheet — lets the user instantly swap
/// TLS fragmentation, uTLS browser fingerprint, camouflage SNI, port, or
/// transport strategy in 1 tap whenever rogue college security blocks a route.
class MutationLabSheet extends StatefulWidget {
  final AdaptiveController controller;

  const MutationLabSheet({super.key, required this.controller});

  @override
  State<MutationLabSheet> createState() => _MutationLabSheetState();
}

class _MutationLabSheetState extends State<MutationLabSheet> {
  late bool _tlsFrag;
  late bool _blockUdp;
  late String _fingerprint;
  late int? _portOverride;
  late TextEditingController _sniCtrl;

  @override
  void initState() {
    super.initState();
    final p = widget.controller.selectedProfile;
    _tlsFrag = p?.forceTlsFragment ?? false;
    _blockUdp = p?.blockUdpStrategies ?? false;
    _fingerprint = p?.overrideFingerprint ?? p?.activeStrategy.fingerprint ?? 'chrome';
    _portOverride = p?.overridePort;
    _sniCtrl = TextEditingController(text: p?.overrideSni ?? '');
  }

  @override
  void dispose() {
    _sniCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.controller.selectedProfile;
    if (profile == null) return const SizedBox.shrink();

    return Container(
      decoration: const BoxDecoration(
        color: SkynetTheme.bgSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: SkynetTheme.borderGlow)),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        12,
        22,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: SkynetTheme.borderGlow,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.tune_rounded, color: SkynetTheme.amber),
                const SizedBox(width: 10),
                Text(
                  'Anti-Block Mutation Lab',
                  style: SkynetTheme.display(size: 19, weight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Blocked by campus DPI? Mutate your packet signature instantly without editing config files.',
              style: SkynetTheme.display(
                size: 13,
                weight: FontWeight.w400,
                color: SkynetTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 18),

            // Toggle Switches
            _MutationToggle(
              title: 'TLS ClientHello Fragmentation',
              subtitle: 'Splits handshake across TCP packets to blind stateful SNI DPI',
              value: _tlsFrag,
              accent: SkynetTheme.amber,
              onChanged: (v) => setState(() => _tlsFrag = v),
            ),
            const SizedBox(height: 10),
            _MutationToggle(
              title: 'Force TCP-Only Stealth Mode',
              subtitle: 'Automatically skips UDP/QUIC routes on strict UDP-blocking Wi-Fi',
              value: _blockUdp,
              accent: SkynetTheme.cyan,
              onChanged: (v) => setState(() => _blockUdp = v),
            ),

            const SizedBox(height: 18),
            Text(
              'uTLS BROWSER FINGERPRINT CAMOUFLAGE',
              style: SkynetTheme.mono(
                size: 10.5,
                weight: FontWeight.w700,
                color: SkynetTheme.textMuted,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AdaptiveController.uTlsFingerprints.map((fp) {
                final selected = _fingerprint == fp;
                return ChoiceChip(
                  label: Text(fp.toUpperCase()),
                  selected: selected,
                  selectedColor: SkynetTheme.cyan.withValues(alpha: 0.2),
                  backgroundColor: SkynetTheme.bgCard,
                  side: BorderSide(
                    color: selected ? SkynetTheme.cyan : SkynetTheme.borderSubtle,
                  ),
                  labelStyle: SkynetTheme.mono(
                    size: 12,
                    weight: FontWeight.w600,
                    color: selected ? SkynetTheme.cyan : SkynetTheme.textSecondary,
                  ),
                  onSelected: (_) => setState(() => _fingerprint = fp),
                );
              }).toList(),
            ),

            const SizedBox(height: 18),
            Text(
              'PORT OVERRIDE (CLOUDFLARE / STEALTH TLS PORTS)',
              style: SkynetTheme.mono(
                size: 10.5,
                weight: FontWeight.w700,
                color: SkynetTheme.textMuted,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('AUTO'),
                  selected: _portOverride == null,
                  selectedColor: SkynetTheme.emerald.withValues(alpha: 0.2),
                  backgroundColor: SkynetTheme.bgCard,
                  side: BorderSide(
                    color: _portOverride == null
                        ? SkynetTheme.emerald
                        : SkynetTheme.borderSubtle,
                  ),
                  labelStyle: SkynetTheme.mono(
                    size: 12,
                    color: _portOverride == null
                        ? SkynetTheme.emerald
                        : SkynetTheme.textSecondary,
                  ),
                  onSelected: (_) => setState(() => _portOverride = null),
                ),
                ...AdaptiveController.cloudflareTlsPorts.map((port) {
                  final selected = _portOverride == port;
                  return ChoiceChip(
                    label: Text('$port'),
                    selected: selected,
                    selectedColor: SkynetTheme.emerald.withValues(alpha: 0.2),
                    backgroundColor: SkynetTheme.bgCard,
                    side: BorderSide(
                      color: selected
                          ? SkynetTheme.emerald
                          : SkynetTheme.borderSubtle,
                    ),
                    labelStyle: SkynetTheme.mono(
                      size: 12,
                      color: selected
                          ? SkynetTheme.emerald
                          : SkynetTheme.textSecondary,
                    ),
                    onSelected: (_) => setState(() => _portOverride = port),
                  );
                }),
              ],
            ),

            const SizedBox(height: 18),
            Text(
              'CAMOUFLAGE SNI OVERRIDE (OPTIONAL)',
              style: SkynetTheme.mono(
                size: 10.5,
                weight: FontWeight.w700,
                color: SkynetTheme.textMuted,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _sniCtrl,
              style: SkynetTheme.mono(size: 13),
              decoration: const InputDecoration(
                hintText: 'Leave empty for strategy default (e.g. www.microsoft.com)',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: AdaptiveController.stealthSniPresets.map((sni) {
                return ActionChip(
                  label: Text(sni, style: SkynetTheme.mono(size: 11)),
                  backgroundColor: SkynetTheme.bgCard,
                  side: const BorderSide(color: SkynetTheme.borderSubtle),
                  onPressed: () => setState(() => _sniCtrl.text = sni),
                );
              }).toList(),
            ),

            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await widget.controller.updateActiveProfileMutations(
                        forceTlsFragment: false,
                        blockUdpStrategies: false,
                        clearFingerprint: true,
                        clearSni: true,
                        clearPort: true,
                      );
                    },
                    child: const Text('Reset Defaults'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await widget.controller.updateActiveProfileMutations(
                        forceTlsFragment: _tlsFrag,
                        blockUdpStrategies: _blockUdp,
                        overrideFingerprint: _fingerprint,
                        overridePort: _portOverride,
                        clearPort: _portOverride == null,
                        overrideSni: _sniCtrl.text.trim(),
                        clearSni: _sniCtrl.text.trim().isEmpty,
                      );
                    },
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    label: const Text('Apply Mutation'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MutationToggle extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final Color accent;
  final ValueChanged<bool> onChanged;

  const _MutationToggle({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.accent,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: SkynetTheme.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: value ? accent.withValues(alpha: 0.6) : SkynetTheme.borderSubtle,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: SkynetTheme.display(size: 14, weight: FontWeight.w600),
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
          Switch(
            value: value,
            activeTrackColor: accent.withValues(alpha: 0.4),
            activeThumbColor: accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
