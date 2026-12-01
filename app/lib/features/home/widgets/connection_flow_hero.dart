import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/models/connection_state.dart';
import '../../../core/theme/app_theme.dart';

/// Spacious, Cloudflare-WARP / Speed-inspired interactive path animation based
/// directly on the user's sketch:
///
///   Unconnected:  [Campus Wi-Fi]  - - -  [ RED LOCK ]  - - -  [You @ PC]
///   Connected:    [Campus Wi-Fi]  - - -  [ APP ICON ]  - - -  [You @ PC]
///
/// Tapping the center Lock / Shield toggles the tunnel with smooth spring physics.
class ConnectionFlowHero extends StatefulWidget {
  final ShieldPhase phase;
  final VoidCallback onTap;

  const ConnectionFlowHero({
    super.key,
    required this.phase,
    required this.onTap,
  });

  @override
  State<ConnectionFlowHero> createState() => _ConnectionFlowHeroState();
}

class _ConnectionFlowHeroState extends State<ConnectionFlowHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flowCtrl;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _flowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _flowCtrl.dispose();
    super.dispose();
  }

  Color _centerAccent() {
    switch (widget.phase) {
      case ShieldPhase.connected:
        return SkynetTheme.cyan; // Matrix Green by default!
      case ShieldPhase.probing:
      case ShieldPhase.connecting:
      case ShieldPhase.mutating:
        return SkynetTheme.amber;
      case ShieldPhase.disconnected:
      case ShieldPhase.error:
        return SkynetTheme.crimson; // Glowing Red Lock while unconnected!
    }
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = widget.phase == ShieldPhase.connected;
    final isBusy = widget.phase == ShieldPhase.probing ||
        widget.phase == ShieldPhase.connecting ||
        widget.phase == ShieldPhase.mutating;
    final accent = _centerAccent();

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 128,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // LEFT NODE: Campus Wi-Fi
                  _EndpointNode(
                    label: 'Campus Wi-Fi',
                    child: CustomPaint(
                      size: const Size(44, 44),
                      painter: _WifiIconPainter(
                        color: isConnected
                            ? SkynetTheme.textPrimary
                            : SkynetTheme.textSecondary,
                        accent: accent,
                        connected: isConnected,
                      ),
                    ),
                  ),

                  // LEFT DASHED STREAM: Wi-Fi - - - > Center
                  Expanded(
                    child: AnimatedBuilder(
                      animation: _flowCtrl,
                      builder: (_, __) => CustomPaint(
                        size: const Size(double.infinity, 48),
                        painter: _DashedConduitPainter(
                          progress: _flowCtrl.value,
                          phase: widget.phase,
                          accent: accent,
                          mutedColor: SkynetTheme.borderGlow,
                          isRightHalf: false,
                        ),
                      ),
                    ),
                  ),

                  // CENTER INTERACTIVE CORE: Red Lock (Unconnected) <-> Skynet App Shield (Connected)
                  GestureDetector(
                    onTapDown: (_) {
                      setState(() => _pressed = true);
                      HapticFeedback.lightImpact();
                    },
                    onTapUp: (_) {
                      setState(() => _pressed = false);
                      widget.onTap();
                    },
                    onTapCancel: () => setState(() => _pressed = false),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: AnimatedScale(
                        scale: _pressed ? 0.93 : 1.0,
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOutBack,
                        child: AnimatedBuilder(
                          animation: _flowCtrl,
                          builder: (context, child) {
                            final pulse =
                                0.5 + 0.5 * math.sin(_flowCtrl.value * math.pi * 2);
                            return Container(
                              width: 104,
                              height: 104,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: SkynetTheme.bgCard,
                                border: Border.all(
                                  color: accent.withValues(
                                    alpha: isConnected ? 0.85 : 0.65,
                                  ),
                                  width: 2.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: accent.withValues(
                                      alpha: (isConnected ? 0.28 : 0.18) +
                                          0.10 * pulse,
                                    ),
                                    blurRadius: 28 + 10 * pulse,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (isBusy)
                                    SizedBox(
                                      width: 92,
                                      height: 92,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: accent,
                                      ),
                                    ),
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 320),
                                    transitionBuilder: (c, anim) =>
                                        ScaleTransition(
                                      scale: CurvedAnimation(
                                        parent: anim,
                                        curve: Curves.easeOutBack,
                                      ),
                                      child: FadeTransition(
                                        opacity: anim,
                                        child: c,
                                      ),
                                    ),
                                    child: isConnected
                                        ? CustomPaint(
                                            key: const ValueKey('skynet-emblem'),
                                            size: const Size(48, 48),
                                            painter: _SkynetAppEmblemPainter(
                                              color: accent,
                                              bgColor: SkynetTheme.bgVoid,
                                            ),
                                          )
                                        : isBusy
                                            ? Icon(
                                                Icons.sync_lock_rounded,
                                                key: const ValueKey('busy-lock'),
                                                size: 40,
                                                color: accent,
                                              )
                                            : Icon(
                                                Icons.lock_rounded,
                                                key: const ValueKey('red-lock'),
                                                size: 40,
                                                color: accent,
                                              ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  // RIGHT DASHED STREAM: Center - - - > You @ PC
                  Expanded(
                    child: AnimatedBuilder(
                      animation: _flowCtrl,
                      builder: (_, __) => CustomPaint(
                        size: const Size(double.infinity, 48),
                        painter: _DashedConduitPainter(
                          progress: _flowCtrl.value,
                          phase: widget.phase,
                          accent: accent,
                          mutedColor: SkynetTheme.borderGlow,
                          isRightHalf: true,
                        ),
                      ),
                    ),
                  ),

                  // RIGHT NODE: User at PC / Workstation
                  _EndpointNode(
                    label: 'Your Device',
                    child: CustomPaint(
                      size: const Size(48, 44),
                      painter: _UserAtPcPainter(
                        color: isConnected
                            ? SkynetTheme.textPrimary
                            : SkynetTheme.textSecondary,
                        screenAccent: isConnected ? accent : SkynetTheme.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isConnected
                  ? 'Tap shield to disconnect'
                  : (isBusy ? 'Tap to cancel' : 'Tap lock to connect'),
              style: SkynetTheme.mono(
                size: 11.5,
                color: SkynetTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EndpointNode extends StatelessWidget {
  final String label;
  final Widget child;

  const _EndpointNode({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 82,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 62,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: SkynetTheme.bgSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: SkynetTheme.borderSubtle),
            ),
            child: child,
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: SkynetTheme.display(
              size: 11.5,
              weight: FontWeight.w500,
              color: SkynetTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Animated dashed packet line (`- - - -`) between nodes.
class _DashedConduitPainter extends CustomPainter {
  final double progress;
  final ShieldPhase phase;
  final Color accent;
  final Color mutedColor;
  final bool isRightHalf;

  _DashedConduitPainter({
    required this.progress,
    required this.phase,
    required this.accent,
    required this.mutedColor,
    required this.isRightHalf,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2 - 10; // Align with center of endpoint pods
    const dashLen = 7.0;
    const gapLen = 7.0;
    const period = dashLen + gapLen;
    final pad = 10.0;
    final startX = pad;
    final endX = size.width - pad;
    if (endX <= startX) return;

    final isConnected = phase == ShieldPhase.connected;
    final isBusy = phase == ShieldPhase.probing ||
        phase == ShieldPhase.connecting ||
        phase == ShieldPhase.mutating;

    // Speed & direction of marching dashes
    final shift = (isConnected || isBusy)
        ? (progress * period * (isBusy ? 4 : 2)) % period
        : 0.0;

    final basePaint = Paint()
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = isConnected
          ? accent.withValues(alpha: 0.65)
          : (isBusy
              ? accent.withValues(alpha: 0.5)
              : (isRightHalf
                  ? mutedColor.withValues(alpha: 0.35)
                  : accent.withValues(alpha: 0.42)));

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(startX, y - 12, endX, y + 12));

    for (double x = startX - period + shift; x < endX + period; x += period) {
      final x1 = math.max(startX, x);
      final x2 = math.min(endX, x + dashLen);
      if (x2 > x1) {
        canvas.drawLine(Offset(x1, y), Offset(x2, y), basePaint);
      }
    }

    // Flowing luminous packet droplet when connected or connecting!
    if (isConnected || isBusy) {
      final p = isRightHalf ? ((progress + 0.5) % 1.0) : progress;
      final px = startX + (endX - startX) * p;
      canvas.drawCircle(
        Offset(px, y),
        5.5,
        Paint()..color = accent.withValues(alpha: 0.25),
      );
      canvas.drawCircle(
        Offset(px, y),
        2.8,
        Paint()..color = accent,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DashedConduitPainter oldDelegate) => true;
}

/// Crisp Wi-Fi waves icon (Left node in sketch).
class _WifiIconPainter extends CustomPainter {
  final Color color;
  final Color accent;
  final bool connected;

  _WifiIconPainter({
    required this.color,
    required this.accent,
    required this.connected,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final base = Offset(size.width / 2, size.height * 0.76);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = color;

    for (int i = 1; i <= 3; i++) {
      final r = i * 7.8;
      canvas.drawArc(
        Rect.fromCircle(center: base, radius: r),
        -math.pi * 0.76,
        math.pi * 0.52,
        false,
        stroke,
      );
    }

    canvas.drawCircle(
      base,
      2.8,
      Paint()..color = connected ? accent : color,
    );
  }

  @override
  bool shouldRepaint(covariant _WifiIconPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.accent != accent ||
      oldDelegate.connected != connected;
}

/// Sleek geometric person at PC/monitor desk icon (Right node in sketch).
class _UserAtPcPainter extends CustomPainter {
  final Color color;
  final Color screenAccent;

  _UserAtPcPainter({required this.color, required this.screenAccent});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    // Person head (left side of desk)
    canvas.drawCircle(Offset(w * 0.27, h * 0.32), 5.2, stroke);

    // Subtle headphones arc
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.27, h * 0.32), radius: 7.4),
      -math.pi * 0.9,
      math.pi * 0.8,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = screenAccent,
    );

    // Person torso + arm reaching to keyboard
    final body = Path()
      ..moveTo(w * 0.15, h * 0.80)
      ..quadraticBezierTo(w * 0.18, h * 0.50, w * 0.28, h * 0.50)
      ..lineTo(w * 0.48, h * 0.66);
    canvas.drawPath(body, stroke);

    // Monitor on right side of desk
    final monitor = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.54, h * 0.22, w * 0.34, h * 0.34),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(
      monitor,
      Paint()..color = screenAccent.withValues(alpha: 0.16),
    );
    canvas.drawRRect(monitor, stroke);

    // Monitor stand + desk surface
    canvas.drawLine(
      Offset(w * 0.71, h * 0.56),
      Offset(w * 0.71, h * 0.68),
      stroke,
    );
    canvas.drawLine(
      Offset(w * 0.42, h * 0.68),
      Offset(w * 0.90, h * 0.68),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _UserAtPcPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.screenAccent != screenAccent;
}

/// Custom Skynet Shield App Icon Emblem (Center node when Connected!).
class _SkynetAppEmblemPainter extends CustomPainter {
  final Color color;
  final Color bgColor;

  _SkynetAppEmblemPainter({required this.color, required this.bgColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final shield = Path()
      ..moveTo(w * 0.50, h * 0.08)
      ..lineTo(w * 0.86, h * 0.22)
      ..lineTo(w * 0.84, h * 0.54)
      ..quadraticBezierTo(w * 0.80, h * 0.80, w * 0.50, h * 0.93)
      ..quadraticBezierTo(w * 0.20, h * 0.80, w * 0.16, h * 0.54)
      ..lineTo(w * 0.14, h * 0.22)
      ..close();

    canvas.drawPath(
      shield,
      Paint()..color = color.withValues(alpha: 0.20),
    );
    canvas.drawPath(
      shield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );

    // Crisp check/bolt core inside the shield
    final check = Path()
      ..moveTo(w * 0.35, h * 0.51)
      ..lineTo(w * 0.46, h * 0.62)
      ..lineTo(w * 0.67, h * 0.39);
    canvas.drawPath(
      check,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _SkynetAppEmblemPainter oldDelegate) =>
      oldDelegate.color != color;
}
