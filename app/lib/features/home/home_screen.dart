import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/models/diagnostic_error.dart';
import '../../core/theme/app_theme.dart';
import 'widgets/error_diagnosis_sheet.dart';
import 'widgets/mutation_drawer.dart';
import 'widgets/nyx_mascot.dart';
import 'widgets/orbital_shield.dart';
import 'widgets/speed_graph.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int> onNavigateTab;
  final VoidCallback onOpenHostSetup;
  final VoidCallback onOpenProbe;

  const HomeScreen({
    super.key,
    required this.onNavigateTab,
    required this.onOpenHostSetup,
    required this.onOpenProbe,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _activatingPass = false;
  bool _showManualPaste = false;
  final _manualPassCtrl = TextEditingController();

  @override
  void dispose() {
    _manualPassCtrl.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Future<void> _activateFromClipboard(AdaptiveController ctrl) async {
    setState(() => _activatingPass = true);
    try {
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      final raw = clip?.text?.trim() ?? '';
      if (raw.isEmpty) {
        setState(() => _showManualPaste = true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Clipboard looks empty — copy the Access Pass your host sent you first!',
              ),
            ),
          );
        }
        return;
      }
      await ctrl.activateAccessPass(raw);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Access Pass activated! Tap the glowing orb to vanish.'),
          ),
        );
      }
    } catch (e) {
      setState(() => _showManualPaste = true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: SkynetTheme.crimson,
            content: Text('Couldn\'t read that pass: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _activatingPass = false);
    }
  }

  Future<void> _activateManualText(AdaptiveController ctrl) async {
    final raw = _manualPassCtrl.text.trim();
    if (raw.isEmpty) return;
    setState(() => _activatingPass = true);
    try {
      await ctrl.activateAccessPass(raw);
      _manualPassCtrl.clear();
      setState(() => _showManualPaste = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Access Pass activated! Tap the orb to go ghost.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: SkynetTheme.crimson,
            content: Text('Invalid Access Pass: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _activatingPass = false);
    }
  }

  void _handleFixAction(
    BuildContext context,
    AdaptiveController ctrl,
    SkynetFixAction action,
  ) {
    if (action == SkynetFixAction.openSetupWizard) {
      if (ctrl.settings.operatorMode) {
        widget.onOpenHostSetup();
      } else {
        setState(() => _showManualPaste = true);
      }
      return;
    }
    if (action == SkynetFixAction.runDiagnostics) {
      widget.onOpenProbe();
      ctrl.runNetworkProbe();
      return;
    }
    if (action == SkynetFixAction.openCaptivePortal) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Open your browser and visit http://neverssl.com to sign in to college Wi-Fi first, then tap the Shield!',
          ),
          duration: Duration(seconds: 6),
        ),
      );
      return;
    }
    ctrl.executeErrorFix(action);
  }

  void _openErrorSheet(BuildContext context, AdaptiveController ctrl) {
    final err = ctrl.lastError;
    if (err == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ErrorDiagnosisSheet(
        error: err,
        onExecuteFix: (action) => _handleFixAction(context, ctrl, action),
      ),
    );
  }

  void _openMutationLab(BuildContext context, AdaptiveController ctrl) {
    if (ctrl.selectedProfile == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MutationLabSheet(controller: ctrl),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AdaptiveController>();
    final profile = ctrl.selectedProfile;
    final strategy = ctrl.activeStrategy;
    final err = ctrl.lastError;
    final isOperator = ctrl.settings.operatorMode;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Brand Header
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          SkynetTheme.cyan.withValues(alpha: 0.28),
                          SkynetTheme.emerald.withValues(alpha: 0.14),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: SkynetTheme.cyan.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Icon(
                      Icons.shield_moon_rounded,
                      color: SkynetTheme.cyan,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SKYNET SHIELD',
                          style: SkynetTheme.display(
                            size: 18,
                            weight: FontWeight.w700,
                            letterSpacing: 1.5,
                          ),
                        ),
                        Text(
                          isOperator
                              ? 'Operator Mode • Adaptive Anti-DPI'
                              : 'Campus Stealth Cloak • Zero-Trace',
                          style: SkynetTheme.mono(
                            size: 11,
                            color: SkynetTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StatusChip(
                    label: ctrl.isConnected ? 'INVISIBLE' : 'ZERO-TRACE',
                    color: ctrl.isConnected
                        ? SkynetTheme.emerald
                        : SkynetTheme.cyan,
                    icon: Icons.visibility_off_rounded,
                  ),
                ],
              ),

              // Nyx the Stealth Chameleon + Witty Campus Wordplay
              if (ctrl.settings.showCompanionMascot) ...[
                const SizedBox(height: 16),
                NyxCompanionBanner(
                  phase: ctrl.phase,
                  quip: ctrl.currentQuip,
                  onTapQuip: ctrl.cycleQuip,
                ),
              ],

              // Friendly Exact Error Diagnosis Card (1-Tap Fix!)
              if (err != null) ...[
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openErrorSheet(context, ctrl),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: SkynetTheme.crimson.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: SkynetTheme.crimson.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.health_and_safety_rounded,
                              color: SkynetTheme.crimson,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                err.title,
                                style: SkynetTheme.display(
                                  size: 15,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: SkynetTheme.crimson.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                err.technicalCode,
                                style: SkynetTheme.mono(
                                  size: 10,
                                  weight: FontWeight.w700,
                                  color: SkynetTheme.crimson,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          err.plainExplanation,
                          style: SkynetTheme.display(
                            size: 13.2,
                            weight: FontWeight.w400,
                            color: SkynetTheme.textSecondary,
                            height: 1.42,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => _handleFixAction(
                                context,
                                ctrl,
                                err.recommendedFix,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: SkynetTheme.crimson,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                              ),
                              icon: const Icon(
                                Icons.auto_fix_high_rounded,
                                size: 16,
                              ),
                              label: Text(err.fixButtonLabel),
                            ),
                            TextButton(
                              onPressed: () => _openErrorSheet(context, ctrl),
                              child: Text(
                                'Why did this happen?',
                                style: SkynetTheme.display(
                                  size: 13,
                                  color: SkynetTheme.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // Centerpiece Animated Orbital Shield
              Center(
                child: Column(
                  children: [
                    OrbitalShieldButton(
                      phase: ctrl.phase,
                      onTap: () => ctrl.toggleShield(),
                    ),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      child: Text(
                        ctrl.statusHeadline,
                        key: ValueKey(ctrl.statusHeadline),
                        textAlign: TextAlign.center,
                        style: SkynetTheme.display(
                          size: 24,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ctrl.statusDetail,
                      textAlign: TextAlign.center,
                      style: SkynetTheme.mono(
                        size: 12,
                        color: SkynetTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        _StatusChip(
                          label: _formatDuration(ctrl.uptime),
                          color: ctrl.isConnected
                              ? SkynetTheme.emerald
                              : SkynetTheme.textMuted,
                          icon: Icons.timer_outlined,
                        ),
                        _StatusChip(
                          label: ctrl.verifiedPingMs != null
                              ? '${ctrl.verifiedPingMs} ms'
                              : 'PING --',
                          color: ctrl.verifiedPingMs != null
                              ? SkynetTheme.cyan
                              : SkynetTheme.textMuted,
                          icon: Icons.bolt_rounded,
                        ),
                        if (ctrl.mutationCount > 0)
                          _StatusChip(
                            label: 'DODGED x${ctrl.mutationCount}',
                            color: SkynetTheme.amber,
                            icon: Icons.shuffle_rounded,
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Consumer Zero-Jargon Pass Card OR Active Cloak Card
              if (profile == null)
                _buildFirstRunPassCard(ctrl)
              else
                _buildActiveCloakCard(context, ctrl, profile, strategy, isOperator),

              const SizedBox(height: 16),

              // Live Real-Time Speed Sparkline
              SpeedGraphCard(
                points: ctrl.trafficHistory,
                downKbps: ctrl.currentDownKbps,
                upKbps: ctrl.currentUpKbps,
                totalDownBytes: ctrl.totalDownBytes,
                totalUpBytes: ctrl.totalUpBytes,
                isConnected: ctrl.isConnected,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFirstRunPassCard(AdaptiveController ctrl) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: SkynetTheme.glassCard(
        borderColor: SkynetTheme.cyan.withValues(alpha: 0.45),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.vpn_key_rounded, color: SkynetTheme.cyan, size: 20),
              const SizedBox(width: 8),
              Text(
                'ONE-TIME ACCESS PASS',
                style: SkynetTheme.mono(
                  size: 11,
                  weight: FontWeight.w700,
                  color: SkynetTheme.cyan,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Copy the Access Pass link your host shared with you, then tap below — zero setup or tech skills needed.',
            style: SkynetTheme.display(
              size: 14,
              weight: FontWeight.w400,
              color: SkynetTheme.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed:
                  _activatingPass ? null : () => _activateFromClipboard(ctrl),
              icon: const Icon(Icons.bolt_rounded, size: 20),
              label: Text(
                _activatingPass
                    ? 'Activating Pass...'
                    : 'Activate Pass From Clipboard',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () =>
                    setState(() => _showManualPaste = !_showManualPaste),
                child: Text(
                  _showManualPaste ? 'Hide paste box' : 'Or type / paste manually',
                  style: SkynetTheme.display(
                    size: 12.5,
                    color: SkynetTheme.textSecondary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  await ctrl.updateSettings(
                    ctrl.settings.copyWith(operatorMode: true),
                  );
                  widget.onOpenHostSetup();
                },
                icon: Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 16,
                  color: SkynetTheme.cyan,
                ),
                label: Text(
                  'I\'m the Host (Setup Server)',
                  style: SkynetTheme.display(
                    size: 12.5,
                    color: SkynetTheme.cyan,
                  ),
                ),
              ),
            ],
          ),
          if (_showManualPaste) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _manualPassCtrl,
              style: SkynetTheme.mono(size: 12),
              decoration: const InputDecoration(
                hintText: 'Paste skynet://... or https://... pass here',
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed:
                    _activatingPass ? null : () => _activateManualText(ctrl),
                child: const Text('Unlock Shield'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActiveCloakCard(
    BuildContext context,
    AdaptiveController ctrl,
    dynamic profile,
    dynamic strategy,
    bool isOperator,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: SkynetTheme.glassCard(
        borderColor: ctrl.isConnected
            ? SkynetTheme.emerald.withValues(alpha: 0.5)
            : SkynetTheme.borderSubtle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.remoteSubscriptionUrl != null
                          ? 'AUTO-SYNCED ACCESS PASS'
                          : 'ACTIVE STEALTH PASS',
                      style: SkynetTheme.mono(
                        size: 10,
                        weight: FontWeight.w700,
                        color: SkynetTheme.cyan,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.name as String,
                      style: SkynetTheme.display(
                        size: 17,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (isOperator)
                TextButton.icon(
                  onPressed: () => widget.onNavigateTab(1),
                  icon: Icon(
                    Icons.swap_horiz_rounded,
                    size: 17,
                    color: SkynetTheme.cyan,
                  ),
                  label: Text(
                    'Routes',
                    style: SkynetTheme.display(
                      size: 13,
                      color: SkynetTheme.cyan,
                    ),
                  ),
                )
              else
                TextButton.icon(
                  onPressed: () => _activateFromClipboard(ctrl),
                  icon: Icon(
                    Icons.content_paste_go_rounded,
                    size: 16,
                    color: SkynetTheme.textSecondary,
                  ),
                  label: Text(
                    'Update Pass',
                    style: SkynetTheme.display(
                      size: 12.5,
                      color: SkynetTheme.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
          if (strategy != null) ...[
            const SizedBox(height: 10),
            if (isOperator) ...[
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  _TagPill(strategy.protocolBadge as String, SkynetTheme.cyan),
                  _TagPill('PORT ${strategy.port}', SkynetTheme.emerald),
                  _TagPill(
                    'uTLS ${(strategy.fingerprint as String).toUpperCase()}',
                    SkynetTheme.violet,
                  ),
                  if (strategy.tlsFragment == true)
                    _TagPill('TLS-FRAGMENT', SkynetTheme.amber),
                  if ((profile.strategies as List).length > 1)
                    _TagPill(
                      'ROUTE ${(profile.activeStrategyIndex as int) + 1}/${(profile.strategies as List).length}',
                      SkynetTheme.textSecondary,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Endpoint: ${strategy.address}:${strategy.port}  •  SNI: ${strategy.sni ?? strategy.address}',
                style: SkynetTheme.mono(
                  size: 11.5,
                  color: SkynetTheme.textMuted,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ] else ...[
              Text(
                'Disguise #${(profile.activeStrategyIndex as int) + 1} of ${(profile.strategies as List).length} ready • If campus Wi-Fi ever slows down or blocks a site, tap Magic Fix below.',
                style: SkynetTheme.display(
                  size: 13.2,
                  weight: FontWeight.w400,
                  color: SkynetTheme.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed:
                        ctrl.isBusy ? null : () => ctrl.panicMutateRoute(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SkynetTheme.amber.withValues(alpha: 0.16),
                      foregroundColor: SkynetTheme.amber,
                      side: BorderSide(
                        color: SkynetTheme.amber.withValues(alpha: 0.5),
                      ),
                    ),
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                    label: Text(
                      isOperator
                          ? 'Blocked? Mutate Route'
                          : 'Still Blocked? Magic Fix',
                    ),
                  ),
                ),
                if (isOperator) ...[
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () => _openMutationLab(context, ctrl),
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    label: const Text('Lab'),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;

  const _StatusChip({
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: SkynetTheme.mono(
              size: 11,
              weight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  final String text;
  final Color color;

  const _TagPill(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: SkynetTheme.mono(
          size: 10.5,
          weight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
