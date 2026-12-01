import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/models/connection_state.dart';
import '../../../core/theme/app_theme.dart';

/// **NYX** — Skynet Shield's animated Stealth Chameleon companion.
/// Draws a crisp 60fps geometric cyber-mascot that reacts to connection states
/// (blinking eyes, radar visor sweep while dodging DPI, sleek cyber-shades when
/// Ghost Mode is active) alongside witty campus wordplay.
class NyxCompanionBanner extends StatefulWidget {
  final ShieldPhase phase;
  final String quip;
  final VoidCallback onTapQuip;

  const NyxCompanionBanner({
    super.key,
    required this.phase,
    required this.quip,
    required this.onTapQuip,
  });

  @override
  State<NyxCompanionBanner> createState() => _NyxCompanionBannerState();
}

class _NyxCompanionBannerState extends State<NyxCompanionBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  bool _bouncing = false;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Color _moodColor() {
    switch (widget.phase) {
      case ShieldPhase.connected:
        return SkynetTheme.emerald;
      case ShieldPhase.mutating:
        return SkynetTheme.amber;
      case ShieldPhase.error:
        return SkynetTheme.crimson;
      case ShieldPhase.probing:
      case ShieldPhase.connecting:
      case ShieldPhase.disconnected:
        return SkynetTheme.cyan;
    }
  }

  String _moodBadge() {
    switch (widget.phase) {
      case ShieldPhase.connected:
        return 'NYX • INCOGNITO';
      case ShieldPhase.mutating:
        return 'NYX • SHAPESHIFTING';
      case ShieldPhase.probing:
      case ShieldPhase.connecting:
        return 'NYX • SCOUTING';
      case ShieldPhase.error:
        return 'NYX • HEADS UP';
      case ShieldPhase.disconnected:
        return 'NYX • STANDBY';
    }
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    setState(() => _bouncing = true);
    widget.onTapQuip();
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _bouncing = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = _moodColor();

    return GestureDetector(
      onTap: _handleTap,
      child: AnimatedScale(
        scale: _bouncing ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: SkynetTheme.bgCard.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: color.withValues(alpha: 0.35),
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              // Animated Nyx Avatar
              AnimatedBuilder(
                animation: _anim,
                builder: (context, _) {
                  final hoverY = math.sin(_anim.value * math.pi * 2) * 2.2;
                  return Transform.translate(
                    offset: Offset(0, hoverY),
                    child: SizedBox(
                      width: 54,
                      height: 54,
                      child: CustomPaint(
                        painter: _NyxAvatarPainter(
                          t: _anim.value,
                          phase: widget.phase,
                          accent: color,
                          surfaceColor: SkynetTheme.bgVoid,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _moodBadge(),
                          style: SkynetTheme.mono(
                            size: 10,
                            weight: FontWeight.w700,
                            color: color,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'tap for quip',
                          style: SkynetTheme.mono(
                            size: 9.5,
                            color: SkynetTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      child: Text(
                        '"${widget.quip}"',
                        key: ValueKey(widget.quip),
                        style: SkynetTheme.display(
                          size: 13.2,
                          weight: FontWeight.w500,
                          color: SkynetTheme.textPrimary,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NyxAvatarPainter extends CustomPainter {
  final double t;
  final ShieldPhase phase;
  final Color accent;
  final Color surfaceColor;

  _NyxAvatarPainter({
    required this.t,
    required this.phase,
    required this.accent,
    required this.surfaceColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);

    // Subtle glowing hex/circle pod
    canvas.drawCircle(
      center,
      w * 0.47,
      Paint()..color = surfaceColor,
    );
    canvas.drawCircle(
      center,
      w * 0.47,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = accent.withValues(alpha: 0.55),
    );

    // Geometric Stealth Chameleon Crest / Cyber-Hood
    final headPath = Path()
      ..moveTo(w * 0.22, h * 0.58)
      ..lineTo(w * 0.18, h * 0.34)
      ..lineTo(w * 0.36, h * 0.22) // Left crest ridge
      ..lineTo(w * 0.50, h * 0.26)
      ..lineTo(w * 0.64, h * 0.22) // Right crest ridge
      ..lineTo(w * 0.82, h * 0.34)
      ..lineTo(w * 0.78, h * 0.58)
      ..lineTo(w * 0.64, h * 0.76)
      ..lineTo(w * 0.36, h * 0.76)
      ..close();

    canvas.drawPath(
      headPath,
      Paint()..color = accent.withValues(alpha: 0.16),
    );
    canvas.drawPath(
      headPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round
        ..color = accent.withValues(alpha: 0.85),
    );

    // Forehead stealth diamond sigil
    final sigil = Path()
      ..moveTo(w * 0.50, h * 0.31)
      ..lineTo(w * 0.54, h * 0.36)
      ..lineTo(w * 0.50, h * 0.41)
      ..lineTo(w * 0.46, h * 0.36)
      ..close();
    canvas.drawPath(sigil, Paint()..color = accent.withValues(alpha: 0.7));

    if (phase == ShieldPhase.connected) {
      // Cool angular Deal-With-It / Cyber Stealth Shades!
      final shades = Path()
        ..moveTo(w * 0.24, h * 0.45)
        ..lineTo(w * 0.76, h * 0.45)
        ..lineTo(w * 0.72, h * 0.56)
        ..lineTo(w * 0.54, h * 0.56)
        ..lineTo(w * 0.50, h * 0.50)
        ..lineTo(w * 0.46, h * 0.56)
        ..lineTo(w * 0.28, h * 0.56)
        ..close();

      canvas.drawPath(shades, Paint()..color = surfaceColor);
      canvas.drawPath(
        shades,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = accent,
      );

      // Animated neon glint sliding across shades
      final glintX = w * (0.30 + 0.38 * ((t * 1.5) % 1.0));
      canvas.drawLine(
        Offset(glintX, h * 0.46),
        Offset(glintX - 4, h * 0.55),
        Paint()
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.85),
      );

      // Confident subtle smirk
      final smirk = Path()
        ..moveTo(w * 0.42, h * 0.65)
        ..quadraticBezierTo(w * 0.51, h * 0.69, w * 0.59, h * 0.63);
      canvas.drawPath(
        smirk,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = accent,
      );
    } else if (phase == ShieldPhase.probing ||
        phase == ShieldPhase.connecting ||
        phase == ShieldPhase.mutating) {
      // Tactical scanning visor bar
      final visorRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.27, h * 0.46, w * 0.46, h * 0.10),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        visorRect,
        Paint()..color = accent.withValues(alpha: 0.22),
      );
      canvas.drawRRect(
        visorRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = accent,
      );
      final scanPos = 0.5 + 0.5 * math.sin(t * math.pi * 6);
      final dotX = w * (0.31 + 0.38 * scanPos);
      canvas.drawCircle(
        Offset(dotX, h * 0.51),
        3.0,
        Paint()..color = accent,
      );
    } else {
      // Expressive blinking cyber eyes (Disconnected or Error)
      final blinkWindow = (t % 1.0);
      final isBlinking = blinkWindow > 0.93;
      final eyeHeight = isBlinking ? 1.4 : (h * 0.085);

      final leftEye = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.38, h * 0.51),
          width: w * 0.12,
          height: eyeHeight,
        ),
        const Radius.circular(3),
      );
      final rightEye = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.62, h * 0.51),
          width: w * 0.12,
          height: eyeHeight,
        ),
        const Radius.circular(3),
      );
      canvas.drawRRect(leftEye, Paint()..color = accent);
      canvas.drawRRect(rightEye, Paint()..color = accent);

      if (phase == ShieldPhase.error) {
        // Alert angled brows
        final browPaint = Paint()
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.round
          ..color = accent;
        canvas.drawLine(
          Offset(w * 0.31, h * 0.42),
          Offset(w * 0.43, h * 0.45),
          browPaint,
        );
        canvas.drawLine(
          Offset(w * 0.69, h * 0.42),
          Offset(w * 0.57, h * 0.45),
          browPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _NyxAvatarPainter oldDelegate) => true;
}
