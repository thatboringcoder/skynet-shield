import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/models/connection_state.dart';
import '../../../core/theme/app_theme.dart';

/// Smooth cubic-bezier real-time throughput sparkline (Download + Upload).
class SpeedGraphCard extends StatelessWidget {
  final List<TrafficPoint> points;
  final double downKbps;
  final double upKbps;
  final int totalDownBytes;
  final int totalUpBytes;
  final bool isConnected;

  const SpeedGraphCard({
    super.key,
    required this.points,
    required this.downKbps,
    required this.upKbps,
    required this.totalDownBytes,
    required this.totalUpBytes,
    required this.isConnected,
  });

  String _formatRate(double kbps) {
    if (kbps >= 1024) {
      return '${(kbps / 1024).toStringAsFixed(2)} MB/s';
    }
    return '${kbps.toStringAsFixed(1)} KB/s';
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: SkynetTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _MetricBadge(
                icon: Icons.arrow_downward_rounded,
                color: SkynetTheme.emerald,
                label: 'DOWN',
                rate: _formatRate(downKbps),
                total: _formatBytes(totalDownBytes),
              ),
              const SizedBox(width: 16),
              _MetricBadge(
                icon: Icons.arrow_upward_rounded,
                color: SkynetTheme.cyan,
                label: 'UP',
                rate: _formatRate(upKbps),
                total: _formatBytes(totalUpBytes),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 76,
            width: double.infinity,
            child: CustomPaint(
              painter: _SparklinePainter(
                points: points,
                isConnected: isConnected,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String rate;
  final String total;

  const _MetricBadge({
    required this.icon,
    required this.color,
    required this.label,
    required this.rate,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$label • $total',
                  style: SkynetTheme.mono(
                    size: 10.5,
                    color: SkynetTheme.textMuted,
                    weight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  rate,
                  style: SkynetTheme.mono(
                    size: 14,
                    color: SkynetTheme.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<TrafficPoint> points;
  final bool isConnected;

  _SparklinePainter({required this.points, required this.isConnected});

  @override
  void paint(Canvas canvas, Size size) {
    // Horizontal subtle guide lines
    final gridPaint = Paint()
      ..color = SkynetTheme.borderSubtle.withValues(alpha: 0.55)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 2; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.length < 2) return;

    double maxVal = 64.0;
    for (final p in points) {
      maxVal = math.max(maxVal, math.max(p.downKbps, p.upKbps));
    }

    _drawSeries(
      canvas,
      size,
      points.map((p) => p.downKbps).toList(),
      maxVal,
      isConnected ? SkynetTheme.emerald : SkynetTheme.textMuted,
      fillAlpha: isConnected ? 0.22 : 0.06,
    );
    _drawSeries(
      canvas,
      size,
      points.map((p) => p.upKbps).toList(),
      maxVal,
      isConnected ? SkynetTheme.cyan : SkynetTheme.borderGlow,
      fillAlpha: 0.08,
    );
  }

  void _drawSeries(
    Canvas canvas,
    Size size,
    List<double> values,
    double maxVal,
    Color color, {
    required double fillAlpha,
  }) {
    final stepX = size.width / (values.length - 1);
    final path = Path();
    final fillPath = Path();

    for (int i = 0; i < values.length; i++) {
      final x = i * stepX;
      final norm = (values[i] / maxVal).clamp(0.0, 1.0);
      final y = size.height - 4 - norm * (size.height - 10);

      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        final prevX = (i - 1) * stepX;
        final prevNorm = (values[i - 1] / maxVal).clamp(0.0, 1.0);
        final prevY = size.height - 4 - prevNorm * (size.height - 10);
        final cpX = (prevX + x) / 2;
        path.cubicTo(cpX, prevY, cpX, y, x, y);
        fillPath.cubicTo(cpX, prevY, cpX, y, x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: fillAlpha),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) => true;
}
