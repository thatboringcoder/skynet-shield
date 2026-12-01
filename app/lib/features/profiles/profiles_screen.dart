import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/theme/app_theme.dart';

class ProfilesScreen extends StatefulWidget {
  const ProfilesScreen({super.key});

  @override
  State<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends State<ProfilesScreen> {
  final _uriCtrl = TextEditingController();
  bool _importing = false;

  @override
  void dispose() {
    _uriCtrl.dispose();
    super.dispose();
  }

  Future<void> _importFromText(AdaptiveController ctrl) async {
    final raw = _uriCtrl.text.trim();
    if (raw.isEmpty) return;
    setState(() => _importing = true);
    try {
      int count;
      if (raw.startsWith('http://') || raw.startsWith('https://')) {
        count = await ctrl.importFromSubscriptionUrl(raw);
      } else {
        count = await ctrl.importFromText(raw);
      }
      _uriCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported $count adaptive profile(s)!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: SkynetTheme.crimson,
            content: Text('Import error: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _pasteAndImport(AdaptiveController ctrl) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      _uriCtrl.text = data.text!.trim();
      await _importFromText(ctrl);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clipboard is empty.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AdaptiveController>();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Adaptive Server Bundles',
                style: SkynetTheme.display(size: 24, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Paste any skynet:// bundle, vless://, trojan://, hysteria2://, vmess://, ss:// link, or HTTPS subscription URL.',
                style: SkynetTheme.display(
                  size: 13.5,
                  weight: FontWeight.w400,
                  color: SkynetTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 16),

              // Import Box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: SkynetTheme.glassCard(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _uriCtrl,
                      maxLines: 3,
                      minLines: 2,
                      style: SkynetTheme.mono(size: 12),
                      decoration: const InputDecoration(
                        hintText:
                            'skynet://...  or  vless://...  or  hysteria2://...  or  https://subscription-url',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _importing ? null : () => _pasteAndImport(ctrl),
                            icon: const Icon(Icons.content_paste_rounded, size: 17),
                            label: const Text('Paste Clipboard'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed:
                                _importing ? null : () => _importFromText(ctrl),
                            icon: const Icon(Icons.add_link_rounded, size: 18),
                            label: Text(_importing ? 'Importing...' : 'Import Link'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              if (ctrl.profiles.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: SkynetTheme.glassCard(),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.hub_outlined,
                        size: 46,
                        color: SkynetTheme.textMuted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No Profiles Saved Yet',
                        style: SkynetTheme.display(size: 17, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Use the Free Setup tab to create your own zero-cost Cloudflare Worker edge tunnel in 3 minutes, or paste any VLESS/Hysteria2 URI above.',
                        textAlign: TextAlign.center,
                        style: SkynetTheme.display(
                          size: 13.5,
                          weight: FontWeight.w400,
                          color: SkynetTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...ctrl.profiles.map((profile) {
                  final isSelected = ctrl.selectedProfile?.id == profile.id;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(16),
                    decoration: SkynetTheme.glassCard(
                      borderColor: isSelected
                          ? SkynetTheme.cyan.withValues(alpha: 0.7)
                          : SkynetTheme.borderSubtle,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            InkWell(
                              onTap: () => ctrl.selectProfile(profile.id),
                              child: Icon(
                                isSelected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                color: isSelected
                                    ? SkynetTheme.cyan
                                    : SkynetTheme.textMuted,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                onTap: () => ctrl.selectProfile(profile.id),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      profile.name,
                                      style: SkynetTheme.display(
                                        size: 16,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${profile.provider} • ${profile.strategies.length} Adaptive Strategies',
                                      style: SkynetTheme.mono(
                                        size: 11,
                                        color: SkynetTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (isSelected)
                              IconButton(
                                tooltip: 'Ping all strategies',
                                onPressed: () =>
                                    ctrl.pingAllStrategiesInSelectedProfile(),
                                icon: const Icon(
                                  Icons.speed_rounded,
                                  color: SkynetTheme.emerald,
                                  size: 20,
                                ),
                              ),
                            IconButton(
                              tooltip: 'Copy skynet:// adaptive bundle',
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: profile.toSkynetUri()),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Copied skynet:// adaptive bundle!'),
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.share_rounded,
                                color: SkynetTheme.cyan,
                                size: 19,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete profile',
                              onPressed: () => ctrl.deleteProfile(profile.id),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: SkynetTheme.crimson,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Divider(height: 1),
                        const SizedBox(height: 10),
                        // Strategy cascade list inside this bundle
                        ...List.generate(profile.strategies.length, (idx) {
                          final s = profile.strategies[idx];
                          final active =
                              isSelected && profile.activeStrategyIndex == idx;
                          final pingText = s.latencyMs == null
                              ? ''
                              : (s.latencyMs! < 0
                                  ? 'BLOCKED'
                                  : '${s.latencyMs}ms');
                          final pingColor = s.latencyMs == null
                              ? SkynetTheme.textMuted
                              : (s.latencyMs! < 0
                                  ? SkynetTheme.crimson
                                  : SkynetTheme.emerald);

                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              await ctrl.selectProfile(profile.id);
                              await ctrl.selectStrategyIndex(idx);
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? SkynetTheme.cyan.withValues(alpha: 0.1)
                                    : SkynetTheme.bgSurface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: active
                                      ? SkynetTheme.cyan.withValues(alpha: 0.55)
                                      : SkynetTheme.borderSubtle,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    '#${idx + 1}',
                                    style: SkynetTheme.mono(
                                      size: 11,
                                      weight: FontWeight.w700,
                                      color: active
                                          ? SkynetTheme.cyan
                                          : SkynetTheme.textMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.label,
                                          style: SkynetTheme.display(
                                            size: 13.5,
                                            weight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          '${s.protocolBadge} • ${s.address}:${s.port} • uTLS:${s.fingerprint}${s.tlsFragment ? " • FRAG" : ""}',
                                          style: SkynetTheme.mono(
                                            size: 10.5,
                                            color: SkynetTheme.textMuted,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (pingText.isNotEmpty)
                                    Text(
                                      pingText,
                                      style: SkynetTheme.mono(
                                        size: 11,
                                        weight: FontWeight.w700,
                                        color: pingColor,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
