import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/models/diagnostic_error.dart';
import '../../core/theme/app_theme.dart';
import 'widgets/connection_flow_hero.dart';
import 'widgets/error_diagnosis_sheet.dart';
import 'widgets/mutation_drawer.dart';

/// Breathable, spacious, calm Home Screen featuring the sketch-inspired
/// `[Campus Wi-Fi]  - - -  [Red Lock / Skynet Shield]  - - -  [Your Device]`
/// centerpiece animation, clean metrics, and 1-tap Access Pass / Route switching.
class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenSelfHost;
  final VoidCallback onOpenSpeedAndCheck;

  const HomeScreen({
    super.key,
    required this.onOpenSelfHost,
    required this.onOpenSpeedAndCheck,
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

  String _formatRate(double kbps) {
    if (kbps >= 1024) {
      return '${(kbps / 1024).toStringAsFixed(1)} MB/s';
    }
    return '${kbps.toStringAsFixed(0)} KB/s';
  }

  Future<void> _pastePass(AdaptiveController ctrl) async {
    setState(() => _activatingPass = true);
    try {
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      final raw = clip?.text?.trim() ?? '';
      if (raw.isEmpty) {
        setState(() => _showManualPaste = true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Clipboard is empty — copy your Access Pass first.'),
            ),
          );
        }
        return;
      }
      await ctrl.activateAccessPass(raw);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pass added. Tap the lock to connect.')),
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

  Future<void> _submitManualPass(AdaptiveController ctrl) async {
    final raw = _manualPassCtrl.text.trim();
    if (raw.isEmpty) return;
    setState(() => _activatingPass = true);
    try {
      await ctrl.activateAccessPass(raw);
      _manualPassCtrl.clear();
      setState(() => _showManualPaste = false);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: SkynetTheme.crimson,
            content: Text('Invalid pass: $e'),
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
      widget.onOpenSelfHost();
      return;
    }
    if (action == SkynetFixAction.runDiagnostics) {
      widget.onOpenSpeedAndCheck();
      ctrl.runNetworkProbe();
      return;
    }
    if (action == SkynetFixAction.openCaptivePortal) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Reconnect to your college 802.1X Wi-Fi with your ID & password first.',
          ),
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
    final err = ctrl.lastError;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 30),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Minimal Airy Top Bar
              Row(
                children: [
                  Text(
                    'Skynet Shield',
                    style: SkynetTheme.display(
                      size: 20,
                      weight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: widget.onOpenSpeedAndCheck,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: SkynetTheme.bgSurface,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: SkynetTheme.borderSubtle),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.speed_rounded,
                            size: 15,
                            color: SkynetTheme.cyan,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Speed Test',
                            style: SkynetTheme.display(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: SkynetTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // Spacious Hero Stage: Wi-Fi - - - [Red Lock / Green Shield] - - - Device
              Center(
                child: ConnectionFlowHero(
                  phase: ctrl.phase,
                  onTap: ctrl.toggleShield,
                ),
              ),

              const SizedBox(height: 22),

              // Casual, Clean Status Headline
              Center(
                child: Column(
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      child: Text(
                        ctrl.statusHeadline,
                        key: ValueKey(ctrl.statusHeadline),
                        textAlign: TextAlign.center,
                        style: SkynetTheme.display(
                          size: 26,
                          weight: FontWeight.w700,
                          color: ctrl.isConnected
                              ? SkynetTheme.cyan
                              : SkynetTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ctrl.statusDetail,
                      textAlign: TextAlign.center,
                      style: SkynetTheme.display(
                        size: 14,
                        weight: FontWeight.w400,
                        color: SkynetTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Breathable Inline Telemetry Strip
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
                decoration: SkynetTheme.glassCard(),
                child: Row(
                  children: [
                    Expanded(
                      child: _InlineStat(
                        label: 'Session',
                        value: _formatDuration(ctrl.uptime),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 30,
                      color: SkynetTheme.borderSubtle,
                    ),
                    Expanded(
                      child: _InlineStat(
                        label: 'Ping',
                        value: ctrl.verifiedPingMs != null
                            ? '${ctrl.verifiedPingMs} ms'
                            : '--',
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 30,
                      color: SkynetTheme.borderSubtle,
                    ),
                    Expanded(
                      child: _InlineStat(
                        label: 'Traffic',
                        value: ctrl.isConnected
                            ? '↓ ${_formatRate(ctrl.currentDownKbps)}'
                            : 'Idle',
                      ),
                    ),
                  ],
                ),
              ),

              // Friendly Error Card (only when needed)
              if (err != null) ...[
                const SizedBox(height: 22),
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openErrorSheet(context, ctrl),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: SkynetTheme.crimson.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: SkynetTheme.crimson.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: SkynetTheme.crimson,
                              size: 20,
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
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          err.plainExplanation,
                          style: SkynetTheme.display(
                            size: 13.5,
                            weight: FontWeight.w400,
                            color: SkynetTheme.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            ElevatedButton(
                              onPressed: () => _handleFixAction(
                                context,
                                ctrl,
                                err.recommendedFix,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: SkynetTheme.crimson,
                                foregroundColor: Colors.white,
                              ),
                              child: Text(err.fixButtonLabel),
                            ),
                            TextButton(
                              onPressed: () => _openErrorSheet(context, ctrl),
                              child: const Text('See exact error'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Bottom Pass / Route Control Card (Spacious & Uncluttered)
              if (profile == null)
                _buildNoPassCard(ctrl)
              else
                _buildActivePassCard(context, ctrl, profile),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoPassCard(AdaptiveController ctrl) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: SkynetTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Add an Access Pass',
            style: SkynetTheme.display(size: 17, weight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Got a pass link from a friend? Copy it and tap below — or host your own server for free.',
            style: SkynetTheme.display(
              size: 13.8,
              weight: FontWeight.w400,
              color: SkynetTheme.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: _activatingPass ? null : () => _pastePass(ctrl),
                icon: const Icon(Icons.content_paste_rounded, size: 18),
                label: Text(
                  _activatingPass ? 'Adding...' : 'Paste Access Pass',
                ),
              ),
              OutlinedButton.icon(
                onPressed: widget.onOpenSelfHost,
                icon: const Icon(Icons.dns_outlined, size: 17),
                label: const Text('Self-Host Server'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () =>
                setState(() => _showManualPaste = !_showManualPaste),
            child: Text(
              _showManualPaste ? 'Hide text box' : 'Type link manually',
              style: SkynetTheme.display(
                size: 12.5,
                color: SkynetTheme.textMuted,
              ),
            ),
          ),
          if (_showManualPaste) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _manualPassCtrl,
              style: SkynetTheme.mono(size: 12.5),
              decoration: const InputDecoration(
                hintText: 'https://... or skynet://... or vless://...',
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed:
                    _activatingPass ? null : () => _submitManualPass(ctrl),
                child: const Text('Save Pass'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActivePassCard(
    BuildContext context,
    AdaptiveController ctrl,
    dynamic profile,
  ) {
    final routeNum = (profile.activeStrategyIndex as int) + 1;
    final routeTotal = (profile.strategies as List).length;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: SkynetTheme.glassCard(),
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
                      profile.name as String,
                      style: SkynetTheme.display(
                        size: 16.5,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Route $routeNum of $routeTotal  •  ${profile.provider}',
                      style: SkynetTheme.display(
                        size: 13,
                        weight: FontWeight.w400,
                        color: SkynetTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: widget.onOpenSelfHost,
                child: const Text('Change'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      ctrl.isBusy ? null : () => ctrl.panicMutateRoute(),
                  icon: const Icon(Icons.swap_calls_rounded, size: 18),
                  label: const Text('Blocked? Switch route'),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                tooltip: 'Tweak disguise (Ports / TLS Fragment)',
                onPressed: () => _openMutationLab(context, ctrl),
                icon: Icon(
                  Icons.tune_rounded,
                  color: SkynetTheme.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InlineStat extends StatelessWidget {
  final String label;
  final String value;

  const _InlineStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: SkynetTheme.display(
            size: 12,
            weight: FontWeight.w500,
            color: SkynetTheme.textMuted,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: SkynetTheme.mono(
            size: 14.5,
            weight: FontWeight.w600,
            color: SkynetTheme.textPrimary,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
