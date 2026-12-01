import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

enum SpeedTestPhase {
  idle,
  ping,
  download,
  upload,
  complete,
  failed,
}

class SpeedTestSnapshot {
  final SpeedTestPhase phase;
  final double progress; // 0.0 -> 1.0
  final double downloadMbps;
  final double uploadMbps;
  final double? pingMs;
  final double? jitterMs;
  final double? loadedPingMs;
  final List<double> downloadSeries;
  final List<double> uploadSeries;
  final String serverLabel;
  final bool bypassedCampusBlock;
  final String? errorMessage;

  const SpeedTestSnapshot({
    this.phase = SpeedTestPhase.idle,
    this.progress = 0,
    this.downloadMbps = 0,
    this.uploadMbps = 0,
    this.pingMs,
    this.jitterMs,
    this.loadedPingMs,
    this.downloadSeries = const [],
    this.uploadSeries = const [],
    this.serverLabel = 'Cloudflare / Multi-CDN Edge',
    this.bypassedCampusBlock = false,
    this.errorMessage,
  });

  bool get isRunning =>
      phase == SpeedTestPhase.ping ||
      phase == SpeedTestPhase.download ||
      phase == SpeedTestPhase.upload;

  String get streamingRating {
    if (downloadMbps >= 25 && (jitterMs ?? 0) < 30) return 'Great (4K)';
    if (downloadMbps >= 10) return 'Good (HD)';
    if (downloadMbps >= 4) return 'Fair';
    return 'Slow';
  }

  String get gamingRating {
    final p = pingMs ?? 999;
    final j = jitterMs ?? 999;
    if (p <= 45 && j <= 12) return 'Great';
    if (p <= 85 && j <= 25) return 'Good';
    if (p <= 140) return 'Fair';
    return 'High Lag';
  }

  String get callsRating {
    if (downloadMbps >= 5 && uploadMbps >= 2.5 && (jitterMs ?? 99) < 30) {
      return 'Great';
    }
    if (downloadMbps >= 2 && uploadMbps >= 1) return 'Good';
    return 'Choppy';
  }

  SpeedTestSnapshot copyWith({
    SpeedTestPhase? phase,
    double? progress,
    double? downloadMbps,
    double? uploadMbps,
    double? pingMs,
    double? jitterMs,
    double? loadedPingMs,
    List<double>? downloadSeries,
    List<double>? uploadSeries,
    String? serverLabel,
    bool? bypassedCampusBlock,
    String? errorMessage,
  }) {
    return SpeedTestSnapshot(
      phase: phase ?? this.phase,
      progress: progress ?? this.progress,
      downloadMbps: downloadMbps ?? this.downloadMbps,
      uploadMbps: uploadMbps ?? this.uploadMbps,
      pingMs: pingMs ?? this.pingMs,
      jitterMs: jitterMs ?? this.jitterMs,
      loadedPingMs: loadedPingMs ?? this.loadedPingMs,
      downloadSeries: downloadSeries ?? this.downloadSeries,
      uploadSeries: uploadSeries ?? this.uploadSeries,
      serverLabel: serverLabel ?? this.serverLabel,
      bypassedCampusBlock: bypassedCampusBlock ?? this.bypassedCampusBlock,
      errorMessage: errorMessage,
    );
  }
}

/// Cloudflare-style Speed Test Engine engineered for strict campus Wi-Fi:
/// - Uses Cloudflare's `__down` / `__up` edge endpoints when reachable (or inside tunnel)
/// - Automatically falls back to unblockable AWS CloudFront & Google Global CDN
///   streams when college Wi-Fi blocks `speedtest.net`, `fast.com`, and `speed.cloudflare.com`!
class SpeedTestEngine {
  bool _cancelled = false;

  void cancel() {
    _cancelled = true;
  }

  HttpClient _createClient({required bool useLocalProxy, required int mixedPort}) {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 5);
    client.idleTimeout = const Duration(seconds: 8);
    if (useLocalProxy && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      client.findProxy = (_) => 'PROXY 127.0.0.1:$mixedPort';
    }
    return client;
  }

  Future<void> run({
    required bool useLocalProxy,
    required int mixedPort,
    required void Function(SpeedTestSnapshot snapshot) onUpdate,
  }) async {
    _cancelled = false;
    var state = const SpeedTestSnapshot(
      phase: SpeedTestPhase.ping,
      progress: 0.04,
    );
    onUpdate(state);

    final client = _createClient(
      useLocalProxy: useLocalProxy,
      mixedPort: mixedPort,
    );

    try {
      // 1. Detect whether speed.cloudflare.com is open or blocked by campus Wi-Fi
      String pingUrl = 'https://speed.cloudflare.com/__down?bytes=0';
      String downloadUrl = 'https://speed.cloudflare.com/__down?bytes=26000000';
      String uploadUrl = 'https://speed.cloudflare.com/__up';
      String edgeLabel = useLocalProxy
          ? 'Cloudflare Edge (Through Tunnel)'
          : 'Cloudflare Speed Edge';
      bool bypassed = false;

      final cfReachable = await _probeEndpoint(client, pingUrl);
      if (!cfReachable) {
        // Campus Wi-Fi blocked speed.cloudflare.com! Switch to unblockable AWS CloudFront / Google CDN!
        bypassed = true;
        pingUrl = 'https://www.gstatic.com/generate_204';
        downloadUrl = 'https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip';
        uploadUrl = 'https://httpbin.org/post';
        edgeLabel = 'AWS CloudFront Stealth Probe (Speedtest Block Bypassed)';
      }

      state = state.copyWith(
        serverLabel: edgeLabel,
        bypassedCampusBlock: bypassed,
        progress: 0.08,
      );
      onUpdate(state);

      // 2. Measure Unloaded Ping & Jitter (6 samples)
      final samples = <double>[];
      for (int i = 0; i < 6 && !_cancelled; i++) {
        final ms = await _measureHttpRtt(client, pingUrl);
        if (ms != null) samples.add(ms);
        state = state.copyWith(progress: 0.08 + (i + 1) * 0.025);
        onUpdate(state);
      }

      if (samples.isEmpty) {
        throw Exception(
          'No internet response on Port 443. Check your 802.1X Wi-Fi connection.',
        );
      }

      samples.sort();
      final medianPing = samples[samples.length ~/ 2];
      double jitterSum = 0;
      for (int i = 1; i < samples.length; i++) {
        jitterSum += (samples[i] - samples[i - 1]).abs();
      }
      final jitter = samples.length > 1 ? jitterSum / (samples.length - 1) : 1.2;

      state = state.copyWith(
        pingMs: double.parse(medianPing.toStringAsFixed(1)),
        jitterMs: double.parse(jitter.toStringAsFixed(1)),
        phase: SpeedTestPhase.download,
        progress: 0.25,
      );
      onUpdate(state);
      if (_cancelled) return;

      // 3. Multi-Stream Download Test (~5.2 seconds) + Loaded Latency
      final downSeries = <double>[];
      int totalDownBytes = 0;
      final downSw = Stopwatch()..start();
      const downDurationMs = 5200;
      double? loadedPing;

      final ticker = Timer.periodic(const Duration(milliseconds: 160), (_) {
        if (_cancelled || !downSw.isRunning) return;
        final elapsedSec = math.max(0.15, downSw.elapsedMilliseconds / 1000.0);
        final mbps = (totalDownBytes * 8.0) / (elapsedSec * 1000000.0);
        downSeries.add(mbps);
        final prog = 0.25 +
            0.42 * (downSw.elapsedMilliseconds / downDurationMs).clamp(0.0, 1.0);
        state = state.copyWith(
          downloadMbps: double.parse(mbps.toStringAsFixed(2)),
          downloadSeries: List<double>.from(downSeries),
          progress: prog,
        );
        onUpdate(state);
      });

      // Measure loaded latency halfway through download
      Future<void>.delayed(const Duration(milliseconds: 1800), () async {
        if (!_cancelled && downSw.isRunning) {
          loadedPing = await _measureHttpRtt(client, pingUrl);
          if (loadedPing != null) {
            state = state.copyWith(
              loadedPingMs: double.parse(loadedPing!.toStringAsFixed(1)),
            );
            onUpdate(state);
          }
        }
      });

      Future<void> runDownloadWorker(int id) async {
        while (!_cancelled && downSw.elapsedMilliseconds < downDurationMs) {
          try {
            final sep = downloadUrl.contains('?') ? '&' : '?';
            final uri = Uri.parse(
              '$downloadUrl${sep}r=${DateTime.now().microsecondsSinceEpoch}_$id',
            );
            final req = await client.getUrl(uri);
            req.headers.set(
              HttpHeaders.userAgentHeader,
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/131.0.0.0',
            );
            final resp = await req.close();
            await for (final chunk in resp) {
              totalDownBytes += chunk.length;
              if (_cancelled || downSw.elapsedMilliseconds >= downDurationMs) {
                break;
              }
            }
          } catch (_) {
            await Future<void>.delayed(const Duration(milliseconds: 150));
          }
        }
      }

      // 3 parallel streams saturate Wi-Fi cleanly like speed.cloudflare.com
      await Future.wait([
        runDownloadWorker(1),
        runDownloadWorker(2),
        runDownloadWorker(3),
      ]);
      downSw.stop();
      ticker.cancel();
      if (_cancelled) return;

      final finalDownSec = math.max(0.2, downSw.elapsedMilliseconds / 1000.0);
      final finalDownMbps =
          (totalDownBytes * 8.0) / (finalDownSec * 1000000.0);
      downSeries.add(finalDownMbps);

      state = state.copyWith(
        downloadMbps: double.parse(finalDownMbps.toStringAsFixed(2)),
        downloadSeries: List<double>.from(downSeries),
        loadedPingMs: loadedPing != null
            ? double.parse(loadedPing!.toStringAsFixed(1))
            : state.pingMs,
        phase: SpeedTestPhase.upload,
        progress: 0.70,
      );
      onUpdate(state);

      // 4. Upload Test (~4.0 seconds)
      final upSeries = <double>[];
      int totalUpBytes = 0;
      final upSw = Stopwatch()..start();
      const upDurationMs = 4000;
      // 64 KB reusable payload block
      final payloadBlock = Uint8List(65536);

      final upTicker = Timer.periodic(const Duration(milliseconds: 160), (_) {
        if (_cancelled || !upSw.isRunning) return;
        final elapsedSec = math.max(0.15, upSw.elapsedMilliseconds / 1000.0);
        final mbps = (totalUpBytes * 8.0) / (elapsedSec * 1000000.0);
        upSeries.add(mbps);
        final prog = 0.70 +
            0.28 * (upSw.elapsedMilliseconds / upDurationMs).clamp(0.0, 1.0);
        state = state.copyWith(
          uploadMbps: double.parse(mbps.toStringAsFixed(2)),
          uploadSeries: List<double>.from(upSeries),
          progress: prog,
        );
        onUpdate(state);
      });

      Future<void> runUploadWorker() async {
        while (!_cancelled && upSw.elapsedMilliseconds < upDurationMs) {
          try {
            final req = await client.postUrl(Uri.parse(uploadUrl));
            req.headers.set(
              HttpHeaders.contentTypeHeader,
              'application/octet-stream',
            );
            // Send 8 x 64KB = 512KB per burst so progress updates smoothly
            for (int b = 0;
                b < 8 &&
                    !_cancelled &&
                    upSw.elapsedMilliseconds < upDurationMs;
                b++) {
              req.add(payloadBlock);
              await req.flush();
              totalUpBytes += payloadBlock.length;
            }
            final resp =
                await req.close().timeout(const Duration(seconds: 4));
            await resp.drain<void>();
          } catch (_) {
            await Future<void>.delayed(const Duration(milliseconds: 150));
          }
        }
      }

      await Future.wait([runUploadWorker(), runUploadWorker()]);
      upSw.stop();
      upTicker.cancel();
      if (_cancelled) return;

      final finalUpSec = math.max(0.2, upSw.elapsedMilliseconds / 1000.0);
      final finalUpMbps = (totalUpBytes * 8.0) / (finalUpSec * 1000000.0);
      upSeries.add(finalUpMbps);

      onUpdate(
        state.copyWith(
          phase: SpeedTestPhase.complete,
          progress: 1.0,
          uploadMbps: double.parse(finalUpMbps.toStringAsFixed(2)),
          uploadSeries: List<double>.from(upSeries),
        ),
      );
    } catch (e) {
      if (!_cancelled) {
        onUpdate(
          state.copyWith(
            phase: SpeedTestPhase.failed,
            errorMessage: e.toString().replaceFirst('Exception: ', ''),
          ),
        );
      }
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _probeEndpoint(HttpClient client, String url) async {
    try {
      final req =
          await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 3));
      final resp = await req.close().timeout(const Duration(seconds: 3));
      await resp.drain<void>();
      return resp.statusCode >= 200 && resp.statusCode < 400;
    } catch (_) {
      return false;
    }
  }

  Future<double?> _measureHttpRtt(HttpClient client, String url) async {
    try {
      final sep = url.contains('?') ? '&' : '?';
      final uri =
          Uri.parse('$url${sep}t=${DateTime.now().microsecondsSinceEpoch}');
      final sw = Stopwatch()..start();
      final req =
          await client.getUrl(uri).timeout(const Duration(seconds: 3));
      final resp = await req.close().timeout(const Duration(seconds: 3));
      await resp.drain<void>();
      sw.stop();
      if (resp.statusCode >= 200 && resp.statusCode < 400) {
        return sw.elapsedMicroseconds / 1000.0;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
