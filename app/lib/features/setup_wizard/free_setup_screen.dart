import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/theme/app_theme.dart';

/// **Host Admin & Friend Pass Generator** (for you, the technical admin):
/// - Deploys your own 100% free Cloudflare Worker or Abuse-Safe Oracle Cloud VPS
/// - Generates individual revocable UUIDs + **1-Click Friend Access Passes**
///   that non-technical friends simply copy & activate in 1 tap!
class FreeSetupScreen extends StatefulWidget {
  final VoidCallback onProfileCreated;

  const FreeSetupScreen({super.key, required this.onProfileCreated});

  @override
  State<FreeSetupScreen> createState() => _FreeSetupScreenState();
}

class _FreeSetupScreenState extends State<FreeSetupScreen> {
  int _selectedMethod = 0; // 0 = Cloudflare Worker Fleet, 1 = Oracle/Free VPS
  late List<String> _friendUuids;
  final _domainCtrl = TextEditingController();
  final _nameCtrl = TextEditingController(text: 'Skynet Stealth Pass');
  final _vpsBundleCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    const u = Uuid();
    _friendUuids = [u.v4(), u.v4(), u.v4()];
  }

  @override
  void dispose() {
    _domainCtrl.dispose();
    _nameCtrl.dispose();
    _vpsBundleCtrl.dispose();
    super.dispose();
  }

  void _addFriendSlot() {
    setState(() => _friendUuids.add(const Uuid().v4()));
  }

  String get _commaSeparatedUuids => _friendUuids.join(',');

  String get _cleanWorkerHost => _domainCtrl.text
      .trim()
      .replaceFirst(RegExp(r'^https?://'), '')
      .split('/')
      .first;

  String get _vpsOneLiner =>
      'sudo bash -c "\$(curl -fsSL https://raw.githubusercontent.com/thatboringcoder/skynet-shield/main/server/free-vps/deploy.sh)"';

  Future<void> _saveHostProfile(AdaptiveController ctrl) async {
    try {
      await ctrl.addCloudflareWorkerProfile(
        workerDomain: _domainCtrl.text,
        userUuid: _friendUuids.first,
        name: _nameCtrl.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Admin pass activated on this device!'),
          ),
        );
        widget.onProfileCreated();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: SkynetTheme.crimson,
            content: Text('$e'),
          ),
        );
      }
    }
  }

  Future<void> _importVpsBundle(AdaptiveController ctrl) async {
    try {
      await ctrl.importFromText(_vpsBundleCtrl.text);
      _vpsBundleCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('VPS Multi-Protocol Bundle imported!'),
          ),
        );
        widget.onProfileCreated();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: SkynetTheme.crimson,
            content: Text('$e'),
          ),
        );
      }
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
                'Host Admin & Friend Passes',
                style: SkynetTheme.display(size: 24, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Host once for \$0 — hand non-technical friends a 1-click auto-updating Access Pass.',
                style: SkynetTheme.display(
                  size: 13.5,
                  weight: FontWeight.w400,
                  color: SkynetTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 16),

              // Method Selector
              Row(
                children: [
                  Expanded(
                    child: _MethodCard(
                      selected: _selectedMethod == 0,
                      badge: 'ZERO COST • MULTI-USER',
                      title: 'Cloudflare Worker Fleet',
                      subtitle: 'No credit card • Auto-updating friend passes',
                      icon: Icons.cloud_done_rounded,
                      onTap: () => setState(() => _selectedMethod = 0),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MethodCard(
                      selected: _selectedMethod == 1,
                      badge: 'ABUSE-SAFE • 10TB FREE',
                      title: 'Oracle / Free VPS',
                      subtitle: 'REALITY + Hysteria2 • Blocks Torrents/Spam',
                      icon: Icons.dns_rounded,
                      onTap: () => setState(() => _selectedMethod = 1),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              if (_selectedMethod == 0)
                _buildCloudflareAdminPanel(ctrl)
              else
                _buildFreeVpsAdminPanel(ctrl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCloudflareAdminPanel(AdaptiveController ctrl) {
    final hasHost = _cleanWorkerHost.contains('.');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: SkynetTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'STEP 1 • GENERATE REVOCABLE PER-FRIEND TOKENS',
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w700,
              color: SkynetTheme.cyan,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Each friend gets their own UUID token. If a token ever leaks on campus, delete just that UUID in Cloudflare without disconnecting anyone else!',
            style: SkynetTheme.display(
              size: 12.5,
              weight: FontWeight.w400,
              color: SkynetTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SkynetTheme.bgVoid,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SkynetTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ALLOWED_UUIDS = $_commaSeparatedUuids',
                  style: SkynetTheme.mono(
                    size: 11,
                    color: SkynetTheme.emerald,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: _commaSeparatedUuids),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Copied ALLOWED_UUIDS list for Cloudflare Variables!',
                            ),
                          ),
                        );
                      },
                      icon: Icon(
                        Icons.copy_rounded,
                        size: 16,
                        color: SkynetTheme.cyan,
                      ),
                      label: const Text('Copy ALLOWED_UUIDS'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _addFriendSlot,
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                      label: Text('Add Friend (#${_friendUuids.length + 1})'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          Text(
            'STEP 2 • DEPLOY WORKER & ENTER DOMAIN',
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w700,
              color: SkynetTheme.cyan,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          const _StepRow(
            '1',
            'Create a free Worker at dash.cloudflare.com -> Edit Code -> paste server/cloudflare-worker/worker.js -> Deploy.',
          ),
          const _StepRow(
            '2',
            'In Worker Settings -> Variables & Secrets, add Secret `ALLOWED_UUIDS` and paste the comma-separated list from Step 1.',
          ),
          const _StepRow(
            '3',
            'Enter your Worker domain below to mint 1-click auto-updating Access Passes for your friends!',
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _domainCtrl,
            onChanged: (_) => setState(() {}),
            style: SkynetTheme.mono(size: 13),
            decoration: const InputDecoration(
              labelText: 'Your Cloudflare Worker / Custom Domain',
              hintText: 'e.g. shield.your-domain.com or my-edge.workers.dev',
            ),
          ),

          const SizedBox(height: 18),
          Text(
            'STEP 3 • SHARE 1-CLICK FRIEND ACCESS PASSES',
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w700,
              color: SkynetTheme.emerald,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          ...List.generate(_friendUuids.length, (idx) {
            final uuid = _friendUuids[idx];
            final role = idx == 0 ? 'You (Admin)' : 'Friend #$idx';
            final passUrl = hasHost
                ? 'https://$_cleanWorkerHost/$uuid/bundle'
                : 'Enter Worker domain above to generate pass link';

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: SkynetTheme.bgSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: SkynetTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          role,
                          style: SkynetTheme.display(
                            size: 13.5,
                            weight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          passUrl,
                          style: SkynetTheme.mono(
                            size: 11,
                            color: hasHost
                                ? SkynetTheme.emerald
                                : SkynetTheme.textMuted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy Friend Access Pass',
                    onPressed: !hasHost
                        ? null
                        : () {
                            Clipboard.setData(ClipboardData(text: passUrl));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Copied $role Access Pass! Send it on Signal/WhatsApp.',
                                ),
                              ),
                            );
                          },
                    icon: Icon(
                      Icons.ios_share_rounded,
                      size: 18,
                      color: hasHost ? SkynetTheme.cyan : SkynetTheme.textMuted,
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _saveHostProfile(ctrl),
              icon: const Icon(Icons.shield_rounded, size: 18),
              label: const Text('Activate Admin Pass On This Device'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFreeVpsAdminPanel(AdaptiveController ctrl) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: SkynetTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ABUSE-SAFE MULTI-USER ORACLE / FREE VPS INSTALLER',
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w700,
              color: SkynetTheme.cyan,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          const _StepRow(
            '1',
            'Spin up an Oracle Cloud Always Free Ubuntu 24.04 VM (4 ARM CPUs, 24GB RAM, 10TB/mo free forever) and open TCP 443, UDP 443, TCP 8443.',
          ),
          const _StepRow(
            '2',
            'Hardened Host Protection built-in: automatically blocks BitTorrent/P2P (zero DMCA complaints), blocks SMTP spam ports, blocks private subnet scanning, and keeps zero traffic logs!',
          ),
          const _StepRow(
            '3',
            'SSH into your server and run this single command (also installs `sudo skynet-add-friend <name>` to mint passes for friends anytime):',
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SkynetTheme.bgVoid,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SkynetTheme.borderSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    _vpsOneLiner,
                    style: SkynetTheme.mono(
                      size: 11.5,
                      color: SkynetTheme.emerald,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copy deploy command',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _vpsOneLiner));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Copied hardened VPS deploy command!'),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: SkynetTheme.cyan,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'PASTE GENERATED skynet:// ADMIN BUNDLE',
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w700,
              color: SkynetTheme.emerald,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _vpsBundleCtrl,
            maxLines: 3,
            style: SkynetTheme.mono(size: 12),
            decoration: const InputDecoration(
              hintText: 'Paste the skynet://... bundle printed by deploy.sh',
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _importVpsBundle(ctrl),
              icon: const Icon(Icons.download_done_rounded, size: 18),
              label: const Text('Activate VPS Multi-Protocol Bundle'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  final bool selected;
  final String badge;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _MethodCard({
    required this.selected,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: SkynetTheme.glassCard(
          borderColor: selected ? SkynetTheme.cyan : SkynetTheme.borderSubtle,
          fillColor: selected
              ? SkynetTheme.cyan.withValues(alpha: 0.1)
              : SkynetTheme.bgCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  color: selected ? SkynetTheme.cyan : SkynetTheme.textMuted,
                  size: 20,
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color:
                        (selected ? SkynetTheme.emerald : SkynetTheme.textMuted)
                            .withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    badge,
                    style: SkynetTheme.mono(
                      size: 9.5,
                      weight: FontWeight.w700,
                      color: selected
                          ? SkynetTheme.emerald
                          : SkynetTheme.textMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: SkynetTheme.display(size: 15, weight: FontWeight.w700),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style:
                  SkynetTheme.mono(size: 10.5, color: SkynetTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final String numText;
  final String body;

  const _StepRow(this.numText, this.body);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: SkynetTheme.cyan.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              numText,
              style: SkynetTheme.mono(
                size: 11,
                weight: FontWeight.w700,
                color: SkynetTheme.cyan,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              body,
              style: SkynetTheme.display(
                size: 13.2,
                weight: FontWeight.w400,
                color: SkynetTheme.textPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
