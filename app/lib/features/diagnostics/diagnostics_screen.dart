import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/models/connection_state.dart';
import '../../core/models/network_probe.dart';
import '../../core/theme/app_theme.dart';

class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({super.key});

  Color _stepColor(ProbeStepStatus status) {
    switch (status) {
      case ProbeStepStatus.passed:
        return SkynetTheme.emerald;
      case ProbeStepStatus.running:
        return SkynetTheme.cyan;
      case ProbeStepStatus.warning:
        return SkynetTheme.amber;
      case ProbeStepStatus.failed:
        return SkynetTheme.crimson;
      case ProbeStepStatus.idle:
        return SkynetTheme.textMuted;
    }
  }

  IconData _stepIcon(ProbeStepStatus status) {
    switch (status) {
      case ProbeStepStatus.passed:
        return Icons.check_circle_rounded;
      case ProbeStepStatus.running:
        return Icons.sync_rounded;
      case ProbeStepStatus.warning:
        return Icons.warning_amber_rounded;
      case ProbeStepStatus.failed:
        return Icons.cancel_rounded;
      case ProbeStepStatus.idle:
        return Icons.radio_button_unchecked_rounded;
    }
  }

  Color _logColor(LogLevel level) {
    switch (level) {
      case LogLevel.success:
        return SkynetTheme.emerald;
      case LogLevel.warn:
        return SkynetTheme.amber;
      case LogLevel.error:
        return SkynetTheme.crimson;
      case LogLevel.mutation:
        return SkynetTheme.violet;
      case LogLevel.info:
        return SkynetTheme.cyan;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AdaptiveController>();
    final report = ctrl.probeReport;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Campus Firewall Probe',
                          style: SkynetTheme.display(
                            size: 24,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Inspects Captive Portals, DNS poisoning, port blocks, and DPI resets in real time.',
                          style: SkynetTheme.display(
                            size: 13.5,
                            weight: FontWeight.w400,
                            color: SkynetTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: report.isRunning
                        ? null
                        : () => ctrl.runNetworkProbe(),
                    icon: const Icon(Icons.radar_rounded, size: 18),
                    label: Text(report.isRunning ? 'Probing...' : 'Run Probe'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Verdict Banner
              Container(
                padding: const EdgeInsets.all(16),
                decoration: SkynetTheme.glassCard(
                  borderColor: report.captivePortalDetected || report.dpiSuspected
                      ? SkynetTheme.amber.withValues(alpha: 0.6)
                      : SkynetTheme.cyan.withValues(alpha: 0.45),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.analytics_outlined,
                          color: SkynetTheme.cyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'NETWORK VERDICT',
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
                      report.summaryVerdict,
                      style: SkynetTheme.display(
                        size: 15,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Recommended Strategy: ${report.recommendedMode}',
                      style: SkynetTheme.mono(
                        size: 12,
                        color: SkynetTheme.emerald,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 5-Stage Probe List
              ...report.steps.map((step) {
                final color = _stepColor(step.status);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: SkynetTheme.glassCard(
                    borderColor: step.status == ProbeStepStatus.idle
                        ? SkynetTheme.borderSubtle
                        : color.withValues(alpha: 0.45),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      step.status == ProbeStepStatus.running
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: color,
                              ),
                            )
                          : Icon(_stepIcon(step.status), color: color, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    step.title,
                                    style: SkynetTheme.display(
                                      size: 14.5,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (step.latencyMs != null)
                                  Text(
                                    '${step.latencyMs}ms',
                                    style: SkynetTheme.mono(
                                      size: 11.5,
                                      weight: FontWeight.w700,
                                      color: color,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              step.detail,
                              style: SkynetTheme.mono(
                                size: 11.5,
                                color: SkynetTheme.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),

              const SizedBox(height: 20),

              // Live Engine Telemetry Console
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'LIVE ENGINE LOGS (${ctrl.logs.length})',
                    style: SkynetTheme.mono(
                      size: 11.5,
                      weight: FontWeight.w700,
                      color: SkynetTheme.textMuted,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          final text = ctrl.logs
                              .map(
                                (l) =>
                                    '[${l.timestamp.toIso8601String()}] [${l.tag}] ${l.message}',
                              )
                              .join('\n');
                          Clipboard.setData(ClipboardData(text: text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copied engine logs!')),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label: const Text('Copy'),
                      ),
                      TextButton.icon(
                        onPressed: () => ctrl.clearLogs(),
                        icon: const Icon(Icons.cleaning_services_rounded, size: 15),
                        label: const Text('Wipe'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                height: 240,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: SkynetTheme.bgVoid,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SkynetTheme.borderSubtle),
                ),
                child: ctrl.logs.isEmpty
                    ? Center(
                        child: Text(
                          'No logs yet. Zero-Trace mode keeps session history ephemeral.',
                          style: SkynetTheme.mono(
                            size: 12,
                            color: SkynetTheme.textMuted,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: ctrl.logs.length,
                        itemBuilder: (_, idx) {
                          final entry = ctrl.logs[idx];
                          final t = entry.timestamp;
                          final hhmmss =
                              '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: RichText(
                              text: TextSpan(
                                style: SkynetTheme.mono(
                                  size: 11.5,
                                  height: 1.4,
                                  color: SkynetTheme.textPrimary,
                                ),
                                children: [
                                  TextSpan(
                                    text: '$hhmmss ',
                                    style: const TextStyle(
                                      color: SkynetTheme.textMuted,
                                    ),
                                  ),
                                  TextSpan(
                                    text: '[${entry.tag}] ',
                                    style: TextStyle(
                                      color: _logColor(entry.level),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  TextSpan(text: entry.message),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
