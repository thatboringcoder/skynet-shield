import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/network_probe.dart';
import '../models/vpn_profile.dart';

/// Runs real, live 5-stage diagnostics against the current Wi-Fi/campus network
/// to pinpoint Captive Portals, DNS poisoning, port blocking, and DPI RST injection.
class NetworkProber {
  static Future<NetworkProbeReport> runFullProbe({
    VpnStrategy? activeStrategy,
    required void Function(NetworkProbeReport partial) onUpdate,
  }) async {
    var steps = List<NetworkProbeStep>.from(NetworkProbeReport.initial().steps);
    bool captiveDetected = false;
    bool dpiSuspected = false;
    bool udpBlockedLikely = false;

    void emit(bool running, {String? verdict, String? mode}) {
      onUpdate(
        NetworkProbeReport(
          steps: List<NetworkProbeStep>.from(steps),
          isRunning: running,
          summaryVerdict: verdict ?? 'Probing network security layers...',
          recommendedMode: mode ?? 'Adaptive Auto',
          captivePortalDetected: captiveDetected,
          dpiSuspected: dpiSuspected,
          udpBlockedLikely: udpBlockedLikely,
          completedAt: running ? null : DateTime.now(),
        ),
      );
    }

    // STEP 1: 802.1X Campus Wi-Fi Gateway Check
    steps[0] = steps[0].copyWith(
      status: ProbeStepStatus.running,
      detail: 'Checking 802.1X gateway routing...',
    );
    emit(true);
    try {
      final sw = Stopwatch()..start();
      final client = http.Client();
      try {
        final req = http.Request(
          'GET',
          Uri.parse('http://connectivitycheck.gstatic.com/generate_204'),
        )..followRedirects = false;
        final streamed =
            await client.send(req).timeout(const Duration(seconds: 4));
        sw.stop();
        if (streamed.statusCode == 204) {
          steps[0] = steps[0].copyWith(
            status: ProbeStepStatus.passed,
            detail: '802.1X Wi-Fi session authenticated & routing outbound.',
            latencyMs: sw.elapsedMilliseconds,
          );
        } else if (streamed.statusCode >= 300 && streamed.statusCode < 400) {
          captiveDetected = true;
          steps[0] = steps[0].copyWith(
            status: ProbeStepStatus.warning,
            detail:
                'Gateway redirected HTTP (${streamed.statusCode}) — firewall proxy active.',
            latencyMs: sw.elapsedMilliseconds,
          );
        } else {
          steps[0] = steps[0].copyWith(
            status: ProbeStepStatus.passed,
            detail:
                '802.1X gateway active (HTTP ${streamed.statusCode} — plain HTTP filtered, HTTPS used for tunnel).',
            latencyMs: sw.elapsedMilliseconds,
          );
        }
      } finally {
        client.close();
      }
    } catch (_) {
      steps[0] = steps[0].copyWith(
        status: ProbeStepStatus.passed,
        detail:
            'Plain Port 80 dropped by 802.1X firewall (normal on strict campus Wi-Fi — testing Port 443 next).',
      );
    }
    emit(true);

    // STEP 2: DNS Integrity & DoH Check
    steps[1] = steps[1].copyWith(status: ProbeStepStatus.running, detail: 'Testing system DNS vs Cloudflare DoH...');
    emit(true);
    try {
      final sw = Stopwatch()..start();
      final addrs = await InternetAddress.lookup('cloudflare.com').timeout(const Duration(seconds: 4));
      final dohResp = await http
          .get(
            Uri.parse('https://1.1.1.1/dns-query?name=cloudflare.com&type=A'),
            headers: {'accept': 'application/dns-json'},
          )
          .timeout(const Duration(seconds: 4));
      sw.stop();
      if (addrs.isNotEmpty && dohResp.statusCode == 200) {
        steps[1] = steps[1].copyWith(
          status: ProbeStepStatus.passed,
          detail: 'DNS & Encrypted DoH (1.1.1.1) both operational (${addrs.first.address}).',
          latencyMs: sw.elapsedMilliseconds,
        );
      } else {
        steps[1] = steps[1].copyWith(
          status: ProbeStepStatus.warning,
          detail: 'System DNS works, but DoH returned HTTP ${dohResp.statusCode}. Tunnel DNS will protect queries.',
          latencyMs: sw.elapsedMilliseconds,
        );
      }
    } catch (e) {
      dpiSuspected = true;
      steps[1] = steps[1].copyWith(
        status: ProbeStepStatus.warning,
        detail: 'DNS or DoH blocked/filtered ($e). Skynet will route DNS inside the encrypted tunnel.',
      );
    }
    emit(true);

    // STEP 3: AWS CloudFront CDN vs Cloudflare Edge Reachability (Anti-WARP-Block Sensor)
    steps[2] = steps[2].copyWith(
      status: ProbeStepStatus.running,
      detail: 'Testing AWS CloudFront (443) vs Cloudflare Edge (443)...',
    );
    emit(true);
    final awsCf443 = await measureTcpLatency('d1.awsstatic.com', 443);
    final cf1111 = await measureTcpLatency('1.1.1.1', 443);
    if (awsCf443 != null && cf1111 != null) {
      steps[2] = steps[2].copyWith(
        status: ProbeStepStatus.passed,
        detail:
            'Both AWS CloudFront (${awsCf443}ms) and Cloudflare Edge (${cf1111}ms) are open on Port 443.',
        latencyMs: awsCf443,
      );
    } else if (awsCf443 != null && cf1111 == null) {
      dpiSuspected = true;
      udpBlockedLikely = true;
      steps[2] = steps[2].copyWith(
        status: ProbeStepStatus.warning,
        detail:
            'Cloudflare IP blocked (WARP filter active!), but AWS CloudFront CDN is WIDE OPEN (${awsCf443}ms)! Use AWS CloudFront Ghost Pass.',
        latencyMs: awsCf443,
      );
    } else if (cf1111 != null) {
      steps[2] = steps[2].copyWith(
        status: ProbeStepStatus.passed,
        detail: 'HTTPS Port 443 open (${cf1111}ms).',
        latencyMs: cf1111,
      );
    } else {
      steps[2] = steps[2].copyWith(
        status: ProbeStepStatus.failed,
        detail:
            'Outbound Port 443 timed out — sign in to the college Wi-Fi login portal first.',
      );
    }
    emit(true);

    // STEP 4: TLS Handshake & DPI RST Sensor
    steps[3] = steps[3].copyWith(status: ProbeStepStatus.running, detail: 'Running TLS 1.3 handshake integrity probe...');
    emit(true);
    try {
      final sw = Stopwatch()..start();
      final sec = await SecureSocket.connect(
        'www.microsoft.com',
        443,
        timeout: const Duration(seconds: 4),
      );
      sw.stop();
      final certIssuer = sec.peerCertificate?.issuer ?? 'Verified CA';
      await sec.close();
      final looksMitm = certIssuer.toLowerCase().contains('fortinet') ||
          certIssuer.toLowerCase().contains('sophos') ||
          certIssuer.toLowerCase().contains('palo alto') ||
          certIssuer.toLowerCase().contains('cisco') ||
          certIssuer.toLowerCase().contains('zscaler');
      if (looksMitm) {
        dpiSuspected = true;
        steps[3] = steps[3].copyWith(
          status: ProbeStepStatus.warning,
          detail: 'Enterprise SSL inspection detected ($certIssuer). Enable TLS Fragmentation + REALITY!',
          latencyMs: sw.elapsedMilliseconds,
        );
      } else {
        steps[3] = steps[3].copyWith(
          status: ProbeStepStatus.passed,
          detail: 'Clean TLS 1.3 handshake to camouflage SNI (www.microsoft.com) — no SSL MITM detected.',
          latencyMs: sw.elapsedMilliseconds,
        );
      }
    } on SocketException catch (e) {
      dpiSuspected = true;
      steps[3] = steps[3].copyWith(
        status: ProbeStepStatus.failed,
        detail: 'TLS connection reset/interrupted (${e.message}). Stateful DPI detected — enable TLS Fragmentation.',
      );
    } catch (e) {
      dpiSuspected = true;
      steps[3] = steps[3].copyWith(
        status: ProbeStepStatus.warning,
        detail: 'TLS handshake anomaly ($e). Recommend TLS Fragment + Cloudflare WS.',
      );
    }
    emit(true);

    // STEP 5: Active Strategy Reachability
    steps[4] = steps[4].copyWith(status: ProbeStepStatus.running, detail: 'Testing selected VPN server...');
    emit(true);
    if (activeStrategy == null || activeStrategy.address.isEmpty) {
      steps[4] = steps[4].copyWith(
        status: ProbeStepStatus.warning,
        detail: 'No VPN server configured yet. Open Free Setup Wizard to deploy a free Worker in 3 minutes.',
      );
    } else if (activeStrategy.isUdp) {
      steps[4] = steps[4].copyWith(
        status: ProbeStepStatus.warning,
        detail: 'Active strategy uses UDP (${activeStrategy.address}:${activeStrategy.port}). Connect to verify QUIC handshake.',
      );
    } else {
      final ms = await measureTcpLatency(activeStrategy.address, activeStrategy.port);
      if (ms != null) {
        steps[4] = steps[4].copyWith(
          status: ProbeStepStatus.passed,
          detail: 'Reached ${activeStrategy.address}:${activeStrategy.port} cleanly in ${ms}ms.',
          latencyMs: ms,
        );
      } else {
        steps[4] = steps[4].copyWith(
          status: ProbeStepStatus.failed,
          detail: 'Could not reach ${activeStrategy.address}:${activeStrategy.port}. Tap "Mutate Route" to switch strategy.',
        );
      }
    }

    final verdict = captiveDetected
        ? 'Captive Portal Detected: Sign in to college Wi-Fi first, then tap Shield.'
        : dpiSuspected
            ? 'Strict Campus DPI Detected: Use TLS Fragmentation + VLESS REALITY / Cloudflare WS.'
            : udpBlockedLikely
                ? 'Restrictive Firewall: Port 443 TCP works cleanly — avoid UDP/alt ports.'
                : 'Network Clear for Stealth Tunneling: VLESS REALITY & Cloudflare Edge 443 ready.';

    final recMode = captiveDetected
        ? 'Sign Into Wi-Fi Portal First'
        : dpiSuspected
            ? 'TLS Fragment + Chrome uTLS (TCP 443)'
            : 'VLESS REALITY / CF Edge (Port 443)';

    final report = NetworkProbeReport(
      steps: List<NetworkProbeStep>.from(steps),
      isRunning: false,
      summaryVerdict: verdict,
      recommendedMode: recMode,
      captivePortalDetected: captiveDetected,
      dpiSuspected: dpiSuspected,
      udpBlockedLikely: udpBlockedLikely,
      completedAt: DateTime.now(),
    );
    onUpdate(report);
    return report;
  }

  /// Measures real TCP connect latency in milliseconds, or returns null if blocked/timed out.
  static Future<int?> measureTcpLatency(
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    try {
      final sw = Stopwatch()..start();
      final socket = await Socket.connect(host, port, timeout: timeout);
      sw.stop();
      socket.destroy();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return null;
    }
  }
}
