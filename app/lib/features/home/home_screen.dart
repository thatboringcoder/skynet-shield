import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/models/diagnostic_error.dart';
import '../../core/theme/app_theme.dart';
import 'widgets/error_diagnosis_sheet.dart';
import 'widgets/mutation_drawer.dart';
import 'widgets/orbital_shield.dart';
import 'widgets/speed_graph.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onNavigateTab;

  const HomeScreen({super.key, required this.onNavigateTab});

  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  void _handleFixAction(
    BuildContext context,
    AdaptiveController ctrl,
    SkynetFixAction action,
  ) {
    if (action == SkynetFixAction.openSetupWizard) {
      onNavigateTab(3);
      return;
    }
    if (action == SkynetFixAction.runDiagnostics) {
      onNavigateTab(2);
      ctrl.runNetworkProbe();
      return;
    }
    if (action == SkynetFixAction.openCaptivePortal) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Open your browser and visit http://neverssl.com to complete college Wi-Fi sign-in, then tap Shield.',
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
    if (ctrl.selectedProfile == null) {
      onNavigateTab(3);
      return;
    }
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

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Brand + Stealth Telemetry Header
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          SkynetTheme.cyan.withValues(alpha: 0.25),
                          SkynetTheme.emerald.withValues(alpha: 0.15),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: SkynetTheme.cyan.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Icon(
                      Icons.security_rounded,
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
                            letterSpacing: 1.4,
                          ),
                        ),
                        Text(
                          'Adaptive Anti-DPI • Zero-Trace Stealth',
                          style: SkynetTheme.mono(
                            size: 11,
                            color: SkynetTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StatusChip(
                    label: ctrl.zeroTraceMode ? 'ZERO-TRACE' : 'STANDARD',
                    color: ctrl.zeroTraceMode
                        ? SkynetTheme.emerald
                        : SkynetTheme.textSecondary,
                    icon: Icons.visibility_off_rounded,
                  ),
                ],
              ),

              // Missing Desktop Core Engine quick installer banner
              if (!ctrl.coreInstalled) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: SkynetTheme.amber.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: SkynetTheme.amber.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.download_for_offline_rounded,
                        color: SkynetTheme.amber,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Install Free sing-box VPN Engine',
                              style: SkynetTheme.display(
                                size: 14,
                                weight: FontWeight.w700,
                                color: SkynetTheme.textPrimary,
                              ),
                            ),
                            Text(
                              ctrl.coreStatusText,
                              style: SkynetTheme.mono(
                                size: 11,
                                color: SkynetTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: ctrl.isDownloadingCore
                            ? null
                            : () => ctrl.downloadCoreEngine(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: SkynetTheme.amber,
                          foregroundColor: SkynetTheme.bgVoid,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        child: Text(
                          ctrl.isDownloadingCore ? 'Installing...' : 'Install',
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // User-Friendly Exact Error Banner (Tappable for full diagnosis modal)
              if (err != null) ...[
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openErrorSheet(context, ctrl),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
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
                            const Icon(
                              Icons.error_outline_rounded,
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
                                  color: SkynetTheme.textPrimary,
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
                            size: 13,
                            weight: FontWeight.w400,
                            color: SkynetTheme.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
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
                              icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                              label: Text(err.fixButtonLabel),
                            ),
                            const SizedBox(width: 10),
                            TextButton(
                              onPressed: () => _openErrorSheet(context, ctrl),
                              child: Text(
                                'Exact Details & Log',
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

              const SizedBox(height: 22),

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
                          size: 23,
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
                            label: 'AUTO-MUTATED x${ctrl.mutationCount}',
                            color: SkynetTheme.amber,
                            icon: Icons.shuffle_rounded,
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Active Adaptive Profile & Instant Evasion Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: SkynetTheme.glassCard(
                  borderColor: ctrl.isConnected
                      ? SkynetTheme.emerald.withValues(alpha: 0.45)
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
                                'ACTIVE ADAPTIVE ROUTE',
                                style: SkynetTheme.mono(
                                  size: 10,
                                  weight: FontWeight.w700,
                                  color: SkynetTheme.cyan,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                profile?.name ?? 'No Profile Configured Yet',
                                style: SkynetTheme.display(
                                  size: 17,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              onNavigateTab(profile == null ? 3 : 1),
                          icon: Icon(
                            profile == null
                                ? Icons.auto_awesome_rounded
                                : Icons.swap_horiz_rounded,
                            size: 17,
                            color: SkynetTheme.cyan,
                          ),
                          label: Text(
                            profile == null ? 'Free Setup' : 'Switch Node',
                            style: SkynetTheme.display(
                              size: 13,
                              color: SkynetTheme.cyan,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (strategy != null) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          _TagPill(strategy.protocolBadge, SkynetTheme.cyan),
                          _TagPill(
                            'PORT ${strategy.port}',
                            SkynetTheme.emerald,
                          ),
                          _TagPill(
                            'uTLS ${strategy.fingerprint.toUpperCase()}',
                            SkynetTheme.violet,
                          ),
                          if (strategy.tlsFragment)
                            const _TagPill('TLS-FRAGMENT', SkynetTheme.amber),
                          if (profile!.strategies.length > 1)
                            _TagPill(
                              'ROUTE ${profile.activeStrategyIndex + 1}/${profile.strategies.length}',
                              SkynetTheme.textSecondary,
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Endpoint: ${strategy.address}:${strategy.port}  •  SNI: ${strategy.sni ?? strategy.address}',
                        style: SkynetTheme.mono(
                          size: 11.5,
                          color: SkynetTheme.textMuted,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: ctrl.isBusy
                                  ? null
                                  : () => ctrl.panicMutateRoute(),
                              style: ElevatedButton.styleFrom(
                                backgroundColor:
                                    SkynetTheme.amber.withValues(alpha: 0.16),
                                foregroundColor: SkynetTheme.amber,
                                side: BorderSide(
                                  color: SkynetTheme.amber.withValues(alpha: 0.5),
                                ),
                              ),
                              icon: const Icon(Icons.shuffle_rounded, size: 18),
                              label: const Text('Blocked? Mutate Route'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () => _openMutationLab(context, ctrl),
                            icon: const Icon(Icons.tune_rounded, size: 17),
                            label: const Text('Lab'),
                          ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 10),
                      Text(
                        'Deploy a 100% free Cloudflare Worker tunnel in 3 minutes (no credit card!) or import any VLESS / Hysteria2 / Trojan link.',
                        style: SkynetTheme.display(
                          size: 13.5,
                          weight: FontWeight.w400,
                          color: SkynetTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => onNavigateTab(3),
                          icon: const Icon(Icons.rocket_launch_rounded, size: 18),
                          label: const Text('Launch 3-Minute Free Setup Wizard'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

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
        border: Border.all(color: color.withValues(alpha: 0.35)),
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
