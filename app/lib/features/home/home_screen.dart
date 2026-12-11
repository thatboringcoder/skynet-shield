import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/engine/adaptive_controller.dart';

/// Consumer-facing home. Configuration and diagnostics live outside this view.
class HomeScreen extends StatelessWidget {
  final VoidCallback onOpenSelfHost;
  final VoidCallback onOpenSpeedAndCheck;

  const HomeScreen({
    super.key,
    required this.onOpenSelfHost,
    required this.onOpenSpeedAndCheck,
  });

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AdaptiveController>();
    final connected = ctrl.isConnected;
    final busy = ctrl.isBusy;
    final ready = ctrl.selectedProfile != null;
    final failed = ctrl.lastError != null && !connected && !busy;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final duration = reduceMotion ? Duration.zero : const Duration(milliseconds: 850);
    final headline = connected ? 'Connected' : busy ? 'Connecting' : failed ? 'Connection unavailable' : 'Ready when you are';
    final detail = connected
        ? 'Your VPN connection is active.'
        : busy
            ? 'Establishing a secure connection.'
            : !ready
                ? 'A service profile is required before you can connect.'
                : failed
                    ? 'Check your connection and try again.'
                    : 'Connect to your VPN with one tap.';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('skynet.', style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w600, letterSpacing: -1.4,
              )),
              const SizedBox(height: 6),
              Text('Private connectivity', style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 30),
              Semantics(
                excludeSemantics: true,
                child: RepaintBoundary(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: SizedBox(
                      height: 255,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: connected ? 1 : busy ? .5 : 0),
                        duration: duration,
                        curve: Curves.easeInOutCubic,
                        builder: (context, progress, child) => CustomPaint(
                          painter: _CloudscapePainter(progress),
                          child: child,
                        ),
                        child: Center(child: Icon(
                          connected ? Icons.lock_outline_rounded : Icons.cloud_outlined,
                          color: const Color(0xff263949), size: 45,
                        )),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Semantics(
                liveRegion: true,
                child: Column(
                  children: [
                    AnimatedSwitcher(
                      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
                      child: Text(headline, key: ValueKey(headline),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w600, letterSpacing: -.6,
                        )),
                    ),
                    const SizedBox(height: 8),
                    Text(detail, textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(58),
                  backgroundColor: const Color(0xffb9d9e6),
                  foregroundColor: const Color(0xff162b38),
                  shape: const StadiumBorder(),
                ),
                onPressed: busy || (!ready && !connected) ? null : ctrl.toggleShield,
                child: Text(busy ? 'Connecting…' : connected ? 'Disconnect' : 'Connect',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 22),
              if (ready)
                Row(
                  children: [
                    const Icon(Icons.public_rounded, size: 20),
                    const SizedBox(width: 12),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('VPN service'),
                        Text(connected ? 'Active' : 'Not connected',
                          style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    )),
                    if (connected && ctrl.verifiedPingMs != null)
                      Text('${ctrl.verifiedPingMs} ms'),
                  ],
                ),
              if (!ready)
                Text('Service not configured. Advanced configuration is available under Profiles.',
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 12),
              TextButton(
                onPressed: onOpenSpeedAndCheck,
                child: const Text('Connection details'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Original, asset-free cloud transition. Progress reflects real tunnel state,
/// not an animation timer; reduced-motion users receive an immediate transition.
class _CloudscapePainter extends CustomPainter {
  final double progress;
  const _CloudscapePainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final top = Color.lerp(const Color(0xffb1c0cf), const Color(0xff85b5d8), progress)!;
    final bottom = Color.lerp(const Color(0xffe4e8ec), const Color(0xfff4e4cf), progress)!;
    canvas.drawRect(rect, Paint()..shader = LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [top, bottom],
    ).createShader(rect));
    for (var layer = 0; layer < 3; layer++) {
      final y = size.height * (.56 + layer * .18) + (1 - progress) * 18;
      final drift = (progress - .5) * (layer.isEven ? 54 : -38);
      final color = Color.lerp(const Color(0xfff0f3f6), const Color(0xfffffaf0), progress)!;
      final paint = Paint()..color = color.withValues(alpha: .42 + layer * .18);
      final cloud = Path()..moveTo(-90, size.height + 60)..lineTo(-90, y);
      for (var i = 0; i < 6; i++) {
        final x = -90 + i * (size.width + 180) / 6 + drift;
        final next = x + (size.width + 180) / 6;
        cloud.cubicTo(x + 12, y - 40 - (i % 2) * 16, next - 22, y - 36, next, y);
      }
      cloud.lineTo(size.width + 100, size.height + 60);
      cloud.close();
      canvas.drawPath(cloud, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CloudscapePainter oldDelegate) => oldDelegate.progress != progress;
}
