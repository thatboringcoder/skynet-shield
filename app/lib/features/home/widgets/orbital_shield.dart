import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/models/connection_state.dart';
import '../../../core/theme/app_theme.dart';

/// 60fps Animated Orbital Shield power button with concentric counter-rotating
/// rings, radar sweep while probing/mutating, breathing emerald halo when
/// shielded, and spring tap feedback.
class OrbitalShieldButton extends StatefulWidget {
  final ShieldPhase phase;
  final VoidCallback onTap;

  const OrbitalShieldButton({
    super.key,
    required this.phase,
    required this.onTap,
  });

  @override
  State<OrbitalShieldButton> createState() => _OrbitalShieldButtonState();
}

class _OrbitalShieldButtonState extends State<OrbitalShieldButton>
    with TickerProviderStateMixin {
  late final AnimationController _orbitController;
  late final AnimationController _pulseController;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _orbitController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Color _accentFor(ShieldPhase phase) {
    switch (phase) {
      case ShieldPhase.connected:
        return SkynetTheme.emerald;
      case ShieldPhase.probing:
      case ShieldPhase.connecting:
        return SkynetTheme.cyan;
      case ShieldPhase.mutating:
        return SkynetTheme.amber;
      case ShieldPhase.error:
        return SkynetTheme.crimson;
      case ShieldPhase.disconnected:
        return SkynetTheme.cyan;
    }
  }

  IconData _iconFor(ShieldPhase phase) {
    switch (phase) {
      case ShieldPhase.connected:
        return Icons.verified_user_rounded;
      case ShieldPhase.mutating:
        return Icons.shuffle_rounded;
      case ShieldPhase.probing:
      case ShieldPhase.connecting:
        return Icons.radar_rounded;
      case ShieldPhase.error:
        return Icons.gpp_bad_rounded;
      case ShieldPhase.disconnected:
        return Icons.power_settings_new_rounded;
    }
  }

  String _actionHint(ShieldPhase phase) {
    switch (phase) {
      case ShieldPhase.connected:
        return 'PROTECTED';
      case ShieldPhase.probing:
        return 'PROBING';
      case ShieldPhase.connecting:
        return 'CONNECTING';
      case ShieldPhase.mutating:
        return 'MUTATING';
      case ShieldPhase.error:
        return 'RETRY';
      case ShieldPhase.disconnected:
        return 'ENGAGE';
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentFor(widget.phase);
    final isActive = widget.phase == ShieldPhase.connected;
    final isBusy = widget.phase == ShieldPhase.probing ||
        widget.phase == ShieldPhase.connecting ||
        widget.phase == ShieldPhase.mutating;

    return GestureDetector(
      onTapDown: (_) {
        setState(() => _pressed = true);
        HapticFeedback.lightImpact();
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        child: SizedBox(
          width: 248,
          height: 248,
          child: AnimatedBuilder(
            animation: Listenable.merge([_orbitController, _pulseController]),
            builder: (context, child) {
              return CustomPaint(
                painter: _OrbitalPainter(
                  orbitProgress: _orbitController.value,
                  pulseProgress: _pulseController.value,
                  accent: accent,
                  isActive: isActive,
                  isBusy: isBusy,
                ),
                child: child,
              );
            },
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accent.withValues(alpha: isActive ? 0.24 : 0.14),
                      SkynetTheme.bgCard,
                    ],
                    stops: const [0.0, 0.92],
                  ),
                  border: Border.all(
                    color: accent.withValues(alpha: isActive ? 0.9 : 0.45),
                    width: isActive ? 2.2 : 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: isActive ? 0.35 : 0.14),
                      blurRadius: isActive ? 34 : 18,
                      spreadRadius: isActive ? 3 : 0,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (c, anim) =>
                          ScaleTransition(scale: anim, child: c),
                      child: Icon(
                        _iconFor(widget.phase),
                        key: ValueKey(widget.phase),
                        size: 46,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _actionHint(widget.phase),
                      style: SkynetTheme.mono(
                        size: 11,
                        weight: FontWeight.w700,
                        color: accent,
                        letterSpacing: 1.8,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrbitalPainter extends CustomPainter {
  final double orbitProgress;
  final double pulseProgress;
  final Color accent;
  final bool isActive;
  final bool isBusy;

  _OrbitalPainter({
    required this.orbitProgress,
    required this.pulseProgress,
    required this.accent,
    required this.isActive,
    required this.isBusy,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2;

    // Breathing outer ambient aura
    final auraRadius = maxR * (0.82 + 0.08 * pulseProgress);
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withValues(alpha: isActive ? 0.18 : (isBusy ? 0.14 : 0.06)),
          accent.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: auraRadius));
    canvas.drawCircle(center, auraRadius, auraPaint);

    // Radar sweep cone when probing / connecting / mutating
    if (isBusy) {
      final sweepAngle = orbitProgress * math.pi * 4;
      final radarPaint = Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: math.pi * 2,
          colors: [
            accent.withValues(alpha: 0.0),
            accent.withValues(alpha: 0.0),
            accent.withValues(alpha: 0.28),
          ],
          stops: const [0.0, 0.72, 1.0],
          transform: GradientRotation(sweepAngle),
        ).createShader(Rect.fromCircle(center: center, radius: maxR - 14));
      canvas.drawCircle(center, maxR - 14, radarPaint);
    }

    // Outer subtle track ring
    canvas.drawCircle(
      center,
      maxR - 14,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = SkynetTheme.borderGlow.withValues(alpha: 0.5),
    );

    // Rotating luminous outer orbital arcs
    final speedMultiplier = isBusy ? 3.0 : (isActive ? 1.5 : 0.6);
    final rot1 = orbitProgress * math.pi * 2 * speedMultiplier;
    final outerRect = Rect.fromCircle(center: center, radius: maxR - 14);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = accent.withValues(alpha: isActive || isBusy ? 0.9 : 0.4);

    canvas.drawArc(outerRect, rot1, math.pi * 0.42, false, arcPaint);
    canvas.drawArc(outerRect, rot1 + math.pi, math.pi * 0.42, false, arcPaint);

    // Counter-rotating dashed inner ring
    final innerR = maxR - 30;
    final rot2 = -orbitProgress * math.pi * 2 * (isBusy ? 2.0 : 1.0);
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = accent.withValues(alpha: 0.35);

    const segments = 18;
    const step = (math.pi * 2) / segments;
    for (int i = 0; i < segments; i++) {
      final start = rot2 + i * step;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: innerR),
        start,
        step * 0.42,
        false,
        dashPaint,
      );
    }

    // Orbiting telemetry node dot
    final dotAngle = rot1 + math.pi * 0.42;
    final dotPos = Offset(
      center.dx + (maxR - 14) * math.cos(dotAngle),
      center.dy + (maxR - 14) * math.sin(dotAngle),
    );
    canvas.drawCircle(
      dotPos,
      4.0,
      Paint()..color = accent,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbitalPainter oldDelegate) => true;
}
