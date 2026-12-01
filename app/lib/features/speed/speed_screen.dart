import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/engine/adaptive_controller.dart';
import '../../core/engine/speed_test_engine.dart';
import '../../core/models/network_probe.dart';
import '../../core/theme/app_theme.dart';

/// Breathable, Cloudflare-Speed-Test-inspired screen with:
/// 1) Built-in Unblockable Speed Test (Download/Upload animated waves, Ping,
///    Jitter, Loaded Latency, and Streaming/Gaming/Calls quality ratings)
/// 2) 802.1X Campus Firewall Check
class SpeedScreen extends StatefulWidget {
  const SpeedScreen({super.key});

  @override
  State<SpeedScreen> createState() => _SpeedScreenState();
}

class _SpeedScreenState extends State<SpeedScreen> {
  int _mode = 0; // 0 = Speed Test, 1 = Firewall Check
  bool _showRawLogs = false;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AdaptiveController>();
    final snap = ctrl.speedSnapshot;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Spacious Header + Clean Mode Switcher
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 14,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _mode == 0 ? 'Speed Test' : '802.1X Firewall Check',
                        style: SkynetTheme.display(
                          size: 26,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _mode == 0
                            ? (ctrl.isConnected
                                ? 'Testing encrypted tunnel speed'
                                : 'Works even when campus Wi-Fi blocks Speedtest.net')
                            : 'Checks 802.1X campus gateway, DNS, and port blocks',
                        style: SkynetTheme.display(
                          size: 13.5,
                          weight: FontWeight.w400,
                          color: SkynetTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: SkynetTheme.bgSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: SkynetTheme.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SegPill(
                          label: 'Speed Test',
                          active: _mode == 0,
                          onTap: () => setState(() => _mode = 0),
                        ),
                        _SegPill(
                          label: 'Firewall Check',
                          active: _mode == 1,
                          onTap: () => setState(() => _mode = 1),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              if (_mode == 0)
                _buildCloudflareSpeedView(context, ctrl, snap)
              else
                _buildFirewallCheckView(context, ctrl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCloudflareSpeedView(
    BuildContext context,
    AdaptiveController ctrl,
    SpeedTestSnapshot snap,
  ) {
    final isWide = MediaQuery.of(context).size.width >= 620;

    final downCard = _SpeedWaveCard(
      label: 'DOWNLOAD',
      mbps: snap.downloadMbps,
      series: snap.downloadSeries,
      color: SkynetTheme.cyan,
      active: snap.phase == SpeedTestPhase.download,
    );

    final upCard = _SpeedWaveCard(
      label: 'UPLOAD',
      mbps: snap.uploadMbps,
      series: snap.uploadSeries,
      color: SkynetTheme.emerald,
      active: snap.phase == SpeedTestPhase.upload,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Main Download & Upload Wave Cards
        if (isWide)
          Row(
            children: [
              Expanded(child: downCard),
              const SizedBox(width: 20),
              Expanded(child: upCard),
            ],
          )
        else ...[
          downCard,
          const SizedBox(height: 18),
          upCard,
        ],

        const SizedBox(height: 22),

        // Progress Bar + Action Row
        if (snap.isRunning) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: snap.progress,
              minHeight: 5,
              backgroundColor: SkynetTheme.bgElevated,
              color: SkynetTheme.cyan,
            ),
          ),
          const SizedBox(height: 16),
        ],

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _phaseDescription(snap),
                    style: SkynetTheme.display(
                      size: 14,
                      weight: FontWeight.w600,
                      color: snap.phase == SpeedTestPhase.failed
                          ? SkynetTheme.crimson
                          : SkynetTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    snap.serverLabel,
                    style: SkynetTheme.mono(
                      size: 11.5,
                      color: snap.bypassedCampusBlock
                          ? SkynetTheme.amber
                          : SkynetTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            snap.isRunning
                ? OutlinedButton.icon(
                    onPressed: ctrl.stopSpeedTest,
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('Stop'),
                  )
                : ElevatedButton.icon(
                    onPressed: ctrl.startSpeedTest,
                    icon: const Icon(Icons.speed_rounded, size: 19),
                    label: Text(
                      snap.phase == SpeedTestPhase.complete
                          ? 'Retest'
                          : 'Start Test',
                    ),
                  ),
          ],
        ),

        const SizedBox(height: 28),

        // Latency & Jitter Trio (Cloudflare style)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          decoration: SkynetTheme.glassCard(),
          child: Row(
            children: [
              Expanded(
                child: _LatencyStat(
                  label: 'Ping',
                  value: snap.pingMs != null ? '${snap.pingMs}' : '--',
                  unit: 'ms',
                ),
              ),
              Container(width: 1, height: 36, color: SkynetTheme.borderSubtle),
              Expanded(
                child: _LatencyStat(
                  label: 'Jitter',
                  value: snap.jitterMs != null ? '${snap.jitterMs}' : '--',
                  unit: 'ms',
                ),
              ),
              Container(width: 1, height: 36, color: SkynetTheme.borderSubtle),
              Expanded(
                child: _LatencyStat(
                  label: 'Loaded Ping',
                  value:
                      snap.loadedPingMs != null ? '${snap.loadedPingMs}' : '--',
                  unit: 'ms',
                ),
              ),
            ],
          ),
        ),

        if (snap.phase == SpeedTestPhase.complete) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            decoration: SkynetTheme.glassCard(),
            child: Wrap(
              spacing: 24,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              children: [
                _QualityItem('Streaming', snap.streamingRating),
                _QualityItem('Gaming', snap.gamingRating),
                _QualityItem('Video Calls', snap.callsRating),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _phaseDescription(SpeedTestSnapshot s) {
    switch (s.phase) {
      case SpeedTestPhase.idle:
        return 'Ready to measure real throughput & latency';
      case SpeedTestPhase.ping:
        return 'Measuring unloaded latency & jitter...';
      case SpeedTestPhase.download:
        return 'Measuring download speed...';
      case SpeedTestPhase.upload:
        return 'Measuring upload speed...';
      case SpeedTestPhase.complete:
        return 'Test finished';
      case SpeedTestPhase.failed:
        return s.errorMessage ?? 'Speed test interrupted';
    }
  }

  Widget _buildFirewallCheckView(BuildContext context, AdaptiveController ctrl) {
    final report = ctrl.probeReport;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: SkynetTheme.glassCard(),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.summaryVerdict,
                      style: SkynetTheme.display(
                        size: 15.5,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Recommended route: ${report.recommendedMode}',
                      style: SkynetTheme.mono(
                        size: 12,
                        color: SkynetTheme.cyan,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              ElevatedButton(
                onPressed:
                    report.isRunning ? null : () => ctrl.runNetworkProbe(),
                child: Text(report.isRunning ? 'Scanning...' : 'Scan Wi-Fi'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ...report.steps.map((step) {
          final color = _probeColor(step.status);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: SkynetTheme.glassCard(),
            child: Row(
              children: [
                step.status == ProbeStepStatus.running
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: color,
                        ),
                      )
                    : Icon(_probeIcon(step.status), color: color, size: 20),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: SkynetTheme.display(
                          size: 14.5,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        step.detail,
                        style: SkynetTheme.display(
                          size: 12.5,
                          weight: FontWeight.w400,
                          color: SkynetTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (step.latencyMs != null)
                  Text(
                    '${step.latencyMs} ms',
                    style: SkynetTheme.mono(
                      size: 12,
                      weight: FontWeight.w600,
                      color: color,
                    ),
                  ),
              ],
            ),
          );
        }),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _showRawLogs = !_showRawLogs),
            child: Text(
              _showRawLogs ? 'Hide engine logs' : 'View engine logs',
              style: SkynetTheme.display(
                size: 13,
                color: SkynetTheme.textMuted,
              ),
            ),
          ),
        ),
        if (_showRawLogs)
          Container(
            height: 200,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: SkynetTheme.bgVoid,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: SkynetTheme.borderSubtle),
            ),
            child: ctrl.logs.isEmpty
                ? Center(
                    child: Text(
                      'No session logs recorded.',
                      style: SkynetTheme.mono(
                        size: 12,
                        color: SkynetTheme.textMuted,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: ctrl.logs.length,
                    itemBuilder: (_, i) {
                      final l = ctrl.logs[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          '[${l.tag}] ${l.message}',
                          style: SkynetTheme.mono(
                            size: 11.5,
                            color: SkynetTheme.textSecondary,
                          ),
                        ),
                      );
                    },
                  ),
          ),
      ],
    );
  }

  Color _probeColor(ProbeStepStatus s) {
    switch (s) {
      case ProbeStepStatus.passed:
        return SkynetTheme.cyan;
      case ProbeStepStatus.running:
        return SkynetTheme.emerald;
      case ProbeStepStatus.warning:
        return SkynetTheme.amber;
      case ProbeStepStatus.failed:
        return SkynetTheme.crimson;
      case ProbeStepStatus.idle:
        return SkynetTheme.textMuted;
    }
  }

  IconData _probeIcon(ProbeStepStatus s) {
    switch (s) {
      case ProbeStepStatus.passed:
        return Icons.check_circle_outline_rounded;
      case ProbeStepStatus.running:
        return Icons.sync_rounded;
      case ProbeStepStatus.warning:
        return Icons.info_outline_rounded;
      case ProbeStepStatus.failed:
        return Icons.error_outline_rounded;
      case ProbeStepStatus.idle:
        return Icons.circle_outlined;
    }
  }
}

class _SegPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SegPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? SkynetTheme.cyan.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: SkynetTheme.display(
            size: 13,
            weight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? SkynetTheme.cyan : SkynetTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _SpeedWaveCard extends StatelessWidget {
  final String label;
  final double mbps;
  final List<double> series;
  final Color color;
  final bool active;

  const _SpeedWaveCard({
    required this.label,
    required this.mbps,
    required this.series,
    required this.color,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
      decoration: SkynetTheme.glassCard(
        borderColor:
            active ? color.withValues(alpha: 0.65) : SkynetTheme.borderSubtle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: SkynetTheme.mono(
                  size: 11,
                  weight: FontWeight.w700,
                  color: SkynetTheme.textMuted,
                  letterSpacing: 1.3,
                ),
              ),
              const Spacer(),
              Text(
                'Mbps',
                style: SkynetTheme.mono(
                  size: 11.5,
                  color: color,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            mbps.toStringAsFixed(mbps >= 100 ? 1 : 2),
            style: SkynetTheme.mono(
              size: 40,
              weight: FontWeight.w700,
              color: SkynetTheme.textPrimary,
              letterSpacing: -1.0,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 68,
            width: double.infinity,
            child: CustomPaint(
              painter: _CloudflareWavePainter(
                values: series,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CloudflareWavePainter extends CustomPainter {
  final List<double> values;
  final Color color;

  _CloudflareWavePainter({required this.values, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    // Baseline
    canvas.drawLine(
      Offset(0, size.height - 2),
      Offset(size.width, size.height - 2),
      Paint()
        ..color = SkynetTheme.borderSubtle
        ..strokeWidth = 1,
    );

    if (values.isEmpty) return;
    final pts = values.length == 1 ? [0.0, values.first] : values;

    double maxV = 10.0;
    for (final v in pts) {
      maxV = math.max(maxV, v * 1.15);
    }

    final stepX = size.width / (pts.length - 1);
    final line = Path();
    final area = Path();

    for (int i = 0; i < pts.length; i++) {
      final x = i * stepX;
      final y = size.height - 4 - ((pts[i] / maxV).clamp(0.0, 1.0)) * (size.height - 10);
      if (i == 0) {
        line.moveTo(x, y);
        area.moveTo(x, size.height - 2);
        area.lineTo(x, y);
      } else {
        final prevX = (i - 1) * stepX;
        final prevY = size.height -
            4 -
            ((pts[i - 1] / maxV).clamp(0.0, 1.0)) * (size.height - 10);
        final cx = (prevX + x) / 2;
        line.cubicTo(cx, prevY, cx, y, x, y);
        area.cubicTo(cx, prevY, cx, y, x, y);
      }
    }

    area.lineTo(size.width, size.height - 2);
    area.close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.28),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _CloudflareWavePainter oldDelegate) => true;
}

class _LatencyStat extends StatelessWidget {
  final String label;
  final String value;
  final String unit;

  const _LatencyStat({
    required this.label,
    required this.value,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: SkynetTheme.display(
            size: 12.5,
            weight: FontWeight.w500,
            color: SkynetTheme.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: value,
                style: SkynetTheme.mono(
                  size: 20,
                  weight: FontWeight.w700,
                  color: SkynetTheme.textPrimary,
                ),
              ),
              TextSpan(
                text: ' $unit',
                style: SkynetTheme.mono(
                  size: 12,
                  color: SkynetTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QualityItem extends StatelessWidget {
  final String label;
  final String rating;

  const _QualityItem(this.label, this.rating);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: SkynetTheme.display(
            size: 13.5,
            weight: FontWeight.w500,
            color: SkynetTheme.textSecondary,
          ),
        ),
        Text(
          rating,
          style: SkynetTheme.mono(
            size: 13,
            weight: FontWeight.w700,
            color: SkynetTheme.cyan,
          ),
        ),
      ],
    );
  }
}
