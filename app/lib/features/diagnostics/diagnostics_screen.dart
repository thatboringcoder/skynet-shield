import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/models/connection_state.dart';
import '../../core/models/network_probe.dart';
import '../../core/theme/app_theme.dart';

class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key});

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  bool _showNerdLogs = false;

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
    final isOperator = ctrl.settings.operatorMode;
    final showLogs = isOperator || _showNerdLogs;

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
                          isOperator
                              ? 'Campus Firewall Probe'
                              : 'Wi-Fi Doctor',
                          style: SkynetTheme.display(
                            size: 24,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Checks if college Wi-Fi needs a browser sign-in or is blocking ports.',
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
                    onPressed:
                        report.isRunning ? null : () => ctrl.runNetworkProbe(),
                    icon: const Icon(Icons.radar_rounded, size: 18),
                    label: Text(report.isRunning ? 'Checking...' : 'Check Wi-Fi'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Verdict Banner
              Container(
                padding: const EdgeInsets.all(16),
                decoration: SkynetTheme.glassCard(
                  borderColor:
                      report.captivePortalDetected || report.dpiSuspected
                          ? SkynetTheme.amber.withValues(alpha: 0.6)
                          : SkynetTheme.cyan.withValues(alpha: 0.45),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.analytics_outlined,
                          color: SkynetTheme.cyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'DIAGNOSIS',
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
                      'Best Disguise: ${report.recommendedMode}',
                      style: SkynetTheme.mono(
                        size: 12,
                        color: SkynetTheme.emerald,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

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

              const SizedBox(height: 16),

              if (!isOperator)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() => _showNerdLogs = !_showNerdLogs),
                    icon: Icon(
                      _showNerdLogs
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.terminal_rounded,
                      size: 17,
                      color: SkynetTheme.textSecondary,
                    ),
                    label: Text(
                      _showNerdLogs
                          ? 'Hide Technical Console'
                          : 'Show Technical Console (For Host / Nerds)',
                      style: SkynetTheme.display(
                        size: 13,
                        color: SkynetTheme.textSecondary,
                      ),
                    ),
                  ),
                ),

              if (showLogs) ...[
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
                              const SnackBar(
                                content: Text('Copied logs for your host!'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 15),
                          label: const Text('Copy'),
                        ),
                        TextButton.icon(
                          onPressed: () => ctrl.clearLogs(),
                          icon: const Icon(
                            Icons.cleaning_services_rounded,
                            size: 15,
                          ),
                          label: const Text('Wipe'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  height: 230,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: SkynetTheme.bgVoid,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: SkynetTheme.borderSubtle),
                  ),
                  child: ctrl.logs.isEmpty
                      ? Center(
                          child: Text(
                            'Zero-Trace Mode: session logs stay clean.',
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
                                      style: TextStyle(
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
            ],
          ),
        ),
      ),
    );
  }
}
