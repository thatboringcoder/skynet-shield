import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/theme/app_theme.dart';

/// Built-in 100% Free Server Setup Wizard:
/// 1) Zero-VPS Cloudflare Workers (no credit card, 3 minutes)
/// 2) Oracle Cloud Always Free / Free VPS Multi-Protocol Script
class FreeSetupScreen extends StatefulWidget {
  final VoidCallback onProfileCreated;

  const FreeSetupScreen({super.key, required this.onProfileCreated});

  @override
  State<FreeSetupScreen> createState() => _FreeSetupScreenState();
}

class _FreeSetupScreenState extends State<FreeSetupScreen> {
  int _selectedMethod = 0; // 0 = Cloudflare Worker, 1 = Free VPS
  late String _generatedUuid;
  final _domainCtrl = TextEditingController();
  final _nameCtrl = TextEditingController(text: 'My Free CF Shield');
  final _vpsBundleCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _generatedUuid = const Uuid().v4();
  }

  @override
  void dispose() {
    _domainCtrl.dispose();
    _nameCtrl.dispose();
    _vpsBundleCtrl.dispose();
    super.dispose();
  }

  void _regenerateUuid() {
    setState(() => _generatedUuid = const Uuid().v4());
  }

  String get _vpsOneLiner =>
      'sudo bash -c "\$(curl -fsSL https://raw.githubusercontent.com/thatboringcoder/skynet-shield/main/server/free-vps/deploy.sh)"';

  Future<void> _saveWorkerProfile(AdaptiveController ctrl) async {
    try {
      await ctrl.addCloudflareWorkerProfile(
        workerDomain: _domainCtrl.text,
        userUuid: _generatedUuid,
        name: _nameCtrl.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '5-Strategy Cloudflare Edge Bundle created! Tap Engage Shield.',
            ),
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
            content: Text('VPS Adaptive Bundle imported! Tap Engage Shield.'),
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
                '100% Free Server Setup',
                style: SkynetTheme.display(size: 24, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Build your own private, untraceable VPN backend using completely free infrastructure.',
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
                      badge: 'NO CREDIT CARD',
                      title: 'Cloudflare Worker',
                      subtitle: '3 min • 100k req/day free • Port 443 CDN',
                      icon: Icons.cloud_done_rounded,
                      onTap: () => setState(() => _selectedMethod = 0),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MethodCard(
                      selected: _selectedMethod == 1,
                      badge: 'MAXIMUM STEALTH',
                      title: 'Oracle / Free VPS',
                      subtitle: 'VLESS-REALITY + WS-CDN + Hysteria2',
                      icon: Icons.dns_rounded,
                      onTap: () => setState(() => _selectedMethod = 1),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              if (_selectedMethod == 0)
                _buildCloudflareWizard(ctrl)
              else
                _buildFreeVpsWizard(ctrl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCloudflareWizard(AdaptiveController ctrl) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: SkynetTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'STEP 1 • YOUR PRIVATE SECRET UUID',
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w700,
              color: SkynetTheme.cyan,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: SkynetTheme.bgVoid,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SkynetTheme.borderSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    _generatedUuid,
                    style: SkynetTheme.mono(
                      size: 12.5,
                      color: SkynetTheme.emerald,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Generate fresh UUID',
                  onPressed: _regenerateUuid,
                  icon: const Icon(Icons.refresh_rounded, size: 19),
                ),
                IconButton(
                  tooltip: 'Copy UUID',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _generatedUuid));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Copied secret UUID!')),
                    );
                  },
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: SkynetTheme.cyan,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'STEP 2 • DEPLOY FREE WORKER (3 MINUTES)',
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
            'Sign up free at dash.cloudflare.com (no credit card required).',
          ),
          const _StepRow(
            '2',
            'Open Workers & Pages -> Create -> Create Worker -> click Deploy.',
          ),
          const _StepRow(
            '3',
            'Click "Edit Code", paste server/cloudflare-worker/worker.js from this repo, and replace USER_ID with your UUID above (or set env variable UUID in Settings -> Variables).',
          ),
          const _StepRow(
            '4',
            'Click Deploy! Copy your worker domain (e.g. my-edge.username.workers.dev) below.',
          ),
          const SizedBox(height: 16),
          Text(
            'STEP 3 • CONNECT SKYNET SHIELD',
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w700,
              color: SkynetTheme.emerald,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _domainCtrl,
            style: SkynetTheme.mono(size: 13),
            decoration: const InputDecoration(
              labelText: 'Cloudflare Worker Domain',
              hintText: 'e.g. skynet-edge.yourname.workers.dev',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Profile Name',
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _saveWorkerProfile(ctrl),
              icon: const Icon(Icons.shield_rounded, size: 18),
              label: const Text('Create 5-Strategy Adaptive Bundle'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFreeVpsWizard(AdaptiveController ctrl) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: SkynetTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'STEP 1 • CLAIM AN ALWAYS-FREE SERVER',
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
            'Create an Oracle Cloud Always Free VM (Ubuntu 24.04 ARM Ampere — 10TB/mo free forever) or AWS/GCP Free Tier VM.',
          ),
          const _StepRow(
            '2',
            'In your Cloud Firewall / Security List, open inbound TCP 443, UDP 443, and TCP 8443.',
          ),
          const _StepRow(
            '3',
            'SSH into your VPS and run this 1-command multi-protocol installer (deploys VLESS-REALITY + WS-TLS + Hysteria2):',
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
                      const SnackBar(content: Text('Copied VPS deploy command!')),
                    );
                  },
                  icon: const Icon(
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
            'STEP 2 • PASTE GENERATED skynet:// BUNDLE',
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
              hintText: 'Paste the skynet://... URI printed by deploy.sh',
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _importVpsBundle(ctrl),
              icon: const Icon(Icons.download_done_rounded, size: 18),
              label: const Text('Import VPS Multi-Protocol Bundle'),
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
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: (selected ? SkynetTheme.emerald : SkynetTheme.textMuted)
                        .withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    badge,
                    style: SkynetTheme.mono(
                      size: 9.5,
                      weight: FontWeight.w700,
                      color:
                          selected ? SkynetTheme.emerald : SkynetTheme.textMuted,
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
              style: SkynetTheme.mono(size: 10.5, color: SkynetTheme.textSecondary),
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
                size: 13.5,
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
