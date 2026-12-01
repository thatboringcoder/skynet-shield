import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/theme/app_theme.dart';

/// **Host Admin & Friend Pass Generator** (for you, the technical admin):
/// - Method 0 (Recommended for Hostile / WARP-Blocked Networks):
///     AWS $300 Credit "Ghost Fleet" (CloudFront CDN + ASN-Matched REALITY)
/// - Method 1: Zero-VPS Cloudflare Worker Fleet
/// - Method 2: Oracle Cloud Always Free / Generic VPS
class FreeSetupScreen extends StatefulWidget {
  final VoidCallback onProfileCreated;

  const FreeSetupScreen({super.key, required this.onProfileCreated});

  @override
  State<FreeSetupScreen> createState() => _FreeSetupScreenState();
}

class _FreeSetupScreenState extends State<FreeSetupScreen> {
  int _selectedMethod = 0; // 0 = AWS Ghost Fleet, 1 = Cloudflare Worker, 2 = Oracle VPS
  late List<String> _friendUuids;
  final _domainCtrl = TextEditingController();
  final _nameCtrl = TextEditingController(text: 'Skynet Stealth Pass');
  final _awsPassCtrl = TextEditingController();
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
    _awsPassCtrl.dispose();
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

  String get _awsOneLiner =>
      'sudo bash -c "\$(curl -fsSL https://raw.githubusercontent.com/thatboringcoder/skynet-shield/main/server/aws-stealth/deploy-aws.sh)"';

  String get _awsCloudShellOneLiner =>
      'curl -fsSL https://raw.githubusercontent.com/thatboringcoder/skynet-shield/main/server/aws-stealth/create-cloudfront.sh | bash -s -- <YOUR_EC2_PUBLIC_DNS>';

  String get _vpsOneLiner =>
      'sudo bash -c "\$(curl -fsSL https://raw.githubusercontent.com/thatboringcoder/skynet-shield/main/server/free-vps/deploy.sh)"';

  Future<void> _activatePassInput(
    AdaptiveController ctrl,
    TextEditingController textCtrl,
    String successMsg,
  ) async {
    try {
      await ctrl.activateAccessPass(textCtrl.text);
      textCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMsg)),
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

  Future<void> _saveWorkerHostProfile(AdaptiveController ctrl) async {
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

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AdaptiveController>();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Self-Host a Server',
                style: SkynetTheme.display(size: 26, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Spin up your own private server for free — and share 1-click passes with friends.',
                style: SkynetTheme.display(
                  size: 14,
                  weight: FontWeight.w400,
                  color: SkynetTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 24),

              // 3-Tier Backend Selector
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: 255,
                    child: _MethodCard(
                      selected: _selectedMethod == 0,
                      badge: 'BEATS WARP BLOCKS',
                      title: 'AWS \$300 Ghost Fleet',
                      subtitle: 'CloudFront Hides IP + AWS REALITY',
                      icon: Icons.security_update_good_rounded,
                      onTap: () => setState(() => _selectedMethod = 0),
                    ),
                  ),
                  SizedBox(
                    width: 255,
                    child: _MethodCard(
                      selected: _selectedMethod == 1,
                      badge: 'ZERO VPS • \$0',
                      title: 'Cloudflare Worker',
                      subtitle: 'Custom Domain + WS Edge Fleet',
                      icon: Icons.cloud_done_rounded,
                      onTap: () => setState(() => _selectedMethod = 1),
                    ),
                  ),
                  SizedBox(
                    width: 255,
                    child: _MethodCard(
                      selected: _selectedMethod == 2,
                      badge: '10TB FREE FOREVER',
                      title: 'Oracle / Free VPS',
                      subtitle: 'Abuse-Safe Multi-Protocol Node',
                      icon: Icons.dns_rounded,
                      onTap: () => setState(() => _selectedMethod = 2),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              if (_selectedMethod == 0)
                _buildAwsGhostAdminPanel(ctrl)
              else if (_selectedMethod == 1)
                _buildCloudflareAdminPanel(ctrl)
              else
                _buildFreeVpsAdminPanel(ctrl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAwsGhostAdminPanel(AdaptiveController ctrl) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: SkynetTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'WHY AWS CLOUDFRONT + REALITY DEFEATS WARP-BLOCKING FIREWALLS',
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w700,
              color: SkynetTheme.cyan,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Campus firewalls block WARP by dropping UDP and blacklisting Cloudflare\'s 162.159.192.x subnet. With AWS CloudFront in front of a tiny t4g.small EC2 (~6/mo from your \$300 credit + \$0 EC2->CloudFront transfer + 1TB/mo free CloudFront egress), campus Wi-Fi NEVER sees your EC2 IP — it only sees standard TCP 443 HTTPS to *.cloudfront.net (the exact same CDN used by Canvas LMS & Coursera!).',
            style: SkynetTheme.display(
              size: 13,
              weight: FontWeight.w400,
              color: SkynetTheme.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),

          const _StepRow(
            '1',
            'Launch an AWS EC2 Ubuntu 24.04 instance (`t4g.small` ARM64 or `t3.small`). In its Security Group, open Inbound TCP 22 (SSH), TCP 443, UDP 443, and TCP 8080.',
          ),
          const _StepRow(
            '2',
            'SSH into your EC2 instance and run this 1-command Ghost Server installer:',
          ),
          _CopyCodeBox(code: _awsOneLiner, label: 'Copied AWS EC2 deploy command!'),
          const SizedBox(height: 12),

          const _StepRow(
            '3',
            'Open AWS CloudShell (top-right terminal icon in AWS Console) and create your WebSocket CloudFront cloak in 1 command (replace `<YOUR_EC2_PUBLIC_DNS>`):',
          ),
          _CopyCodeBox(
            code: _awsCloudShellOneLiner,
            label: 'Copied CloudShell distribution creator!',
          ),
          const SizedBox(height: 12),

          const _StepRow(
            '4',
            'Link your new `dxxxxxx.cloudfront.net` domain & mint 1-click auto-updating passes for friends:',
          ),
          const _CopyCodeBox(
            code:
                'sudo skynet-link-cloudfront dxxxxxx.cloudfront.net\nsudo skynet-add-friend alice',
            label: 'Copied friend pass commands!',
          ),
          const SizedBox(height: 12),

          const _StepRow(
            '5',
            'If rogue security EVER blocks a route later, rotate everything in 3 seconds (all friends auto-sync!):',
          ),
          const _CopyCodeBox(
            code: 'sudo skynet-rotate-disguise',
            label: 'Copied 3-second disguise rotation command!',
          ),

          const SizedBox(height: 18),
          Text(
            'ACTIVATE YOUR AWS ADMIN PASS ON THIS DEVICE',
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w700,
              color: SkynetTheme.emerald,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _awsPassCtrl,
            maxLines: 2,
            style: SkynetTheme.mono(size: 12),
            decoration: const InputDecoration(
              hintText:
                  'Paste https://dxxxx.cloudfront.net/pass/.../admin.txt or skynet://...',
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _activatePassInput(
                ctrl,
                _awsPassCtrl,
                '7-Layer AWS Ghost Pass activated!',
              ),
              icon: const Icon(Icons.shield_rounded, size: 18),
              label: const Text('Activate AWS Ghost Pass'),
            ),
          ),
        ],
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
            'PRO-TIP FOR WARP-BLOCKED NETWORKS: ATTACH A CUSTOM DOMAIN',
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w700,
              color: SkynetTheme.amber,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Hostile campus firewalls often block *.workers.dev SNIs, but CANNOT block normal websites behind Cloudflare CDN! Attach any cheap/free custom domain in Worker Settings -> Domains & Routes.',
            style: SkynetTheme.display(
              size: 12.5,
              weight: FontWeight.w400,
              color: SkynetTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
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
          const SizedBox(height: 14),
          TextField(
            controller: _domainCtrl,
            onChanged: (_) => setState(() {}),
            style: SkynetTheme.mono(size: 13),
            decoration: const InputDecoration(
              labelText: 'Your Custom Domain or Worker Host',
              hintText: 'e.g. notes.your-domain.com',
            ),
          ),
          const SizedBox(height: 14),
          ...List.generate(_friendUuids.length, (idx) {
            final uuid = _friendUuids[idx];
            final role = idx == 0 ? 'You (Admin)' : 'Friend #$idx';
            final passUrl = hasHost
                ? 'https://$_cleanWorkerHost/$uuid/bundle'
                : 'Enter domain above to generate pass link';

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
                                content: Text('Copied $role Access Pass!'),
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
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _saveWorkerHostProfile(ctrl),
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
            'ABUSE-SAFE MULTI-USER ORACLE / GENERIC VPS INSTALLER',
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
            'Open inbound TCP 443, UDP 443, and TCP 8443 in your VPS firewall, then run:',
          ),
          _CopyCodeBox(
            code: _vpsOneLiner,
            label: 'Copied VPS deploy command!',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _vpsBundleCtrl,
            maxLines: 3,
            style: SkynetTheme.mono(size: 12),
            decoration: const InputDecoration(
              hintText: 'Paste the skynet://... bundle printed by deploy.sh',
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _activatePassInput(
                ctrl,
                _vpsBundleCtrl,
                'VPS Multi-Protocol Bundle activated!',
              ),
              icon: const Icon(Icons.download_done_rounded, size: 18),
              label: const Text('Activate VPS Bundle'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyCodeBox extends StatelessWidget {
  final String code;
  final String label;

  const _CopyCodeBox({required this.code, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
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
              code,
              style: SkynetTheme.mono(
                size: 11.2,
                color: SkynetTheme.emerald,
                height: 1.4,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Copy command',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(label)),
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
