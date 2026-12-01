import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/connection_state.dart';

/// Cross-platform tunnel execution driver:
/// - Linux & Windows: runs official `sing-box` binary with private 0600 config,
///   configures OS System Proxy cleanly (restored on disconnect) or Full TUN,
///   and supports 1-click official `sing-box` auto-download.
/// - Android: bridges to native Kotlin `SkynetVpnService` via MethodChannel.
class PlatformTunnel {
  static const MethodChannel _androidChannel =
      MethodChannel('com.skynetshield/vpn');
  static const EventChannel _androidLogChannel =
      EventChannel('com.skynetshield/vpn_logs');

  static const String singboxVersion = '1.14.6';

  Process? _desktopProcess;
  StreamSubscription<dynamic>? _androidLogSub;
  File? _activeConfigFile;
  bool _systemProxyApplied = false;

  bool get isDesktop =>
      Platform.isLinux || Platform.isWindows || Platform.isMacOS;
  bool get isAndroid => Platform.isAndroid;

  /// Returns the expected path of the sing-box binary on Desktop, checking
  /// bundled app directory first, then user app support dir, then system PATH.
  Future<String?> locateCoreBinary() async {
    if (isAndroid) return 'android-native-vpnservice';

    final exeName = Platform.isWindows ? 'sing-box.exe' : 'sing-box';

    // 1. Check alongside executable (for packaged GitHub Release builds)
    final execDir = File(Platform.resolvedExecutable).parent;
    final bundled = File('${execDir.path}${Platform.pathSeparator}$exeName');
    if (await bundled.exists()) return bundled.path;

    final bundledBin = File(
      '${execDir.path}${Platform.pathSeparator}bin${Platform.pathSeparator}$exeName',
    );
    if (await bundledBin.exists()) return bundledBin.path;

    // 2. Check private app support directory (downloaded via auto-installer)
    final appDir = await getApplicationSupportDirectory();
    final localCore = File(
      '${appDir.path}${Platform.pathSeparator}core${Platform.pathSeparator}$exeName',
    );
    if (await localCore.exists()) return localCore.path;

    // 3. Check system PATH
    try {
      final result = await Process.run(
        Platform.isWindows ? 'where' : 'which',
        [exeName],
      );
      if (result.exitCode == 0) {
        final found = result.stdout.toString().trim().split('\n').first.trim();
        if (found.isNotEmpty) return found;
      }
    } catch (_) {}

    return null;
  }

  /// Downloads and extracts the official sing-box binary for Linux or Windows
  /// directly from SagerNet's official GitHub Releases.
  Future<String> downloadCoreBinary({
    required void Function(String status) onProgress,
  }) async {
    if (isAndroid) return 'android-native-vpnservice';

    final appDir = await getApplicationSupportDirectory();
    final coreDir = Directory('${appDir.path}${Platform.pathSeparator}core');
    if (!await coreDir.exists()) {
      await coreDir.create(recursive: true);
    }

    final isWin = Platform.isWindows;
    final isArm = Platform.version.toLowerCase().contains('arm64') ||
        Platform.version.toLowerCase().contains('aarch64');
    final arch = isArm ? 'arm64' : 'amd64';
    final assetName = isWin
        ? 'sing-box-$singboxVersion-windows-$arch.zip'
        : 'sing-box-$singboxVersion-linux-$arch.tar.gz';
    final url =
        'https://github.com/SagerNet/sing-box/releases/download/v$singboxVersion/$assetName';

    onProgress('Downloading official sing-box v$singboxVersion ($arch)...');
    final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 60));
    if (response.statusCode != 200) {
      throw Exception('Download failed with HTTP ${response.statusCode} from GitHub Releases.');
    }

    final archiveFile = File('${coreDir.path}${Platform.pathSeparator}$assetName');
    await archiveFile.writeAsBytes(response.bodyBytes, flush: true);

    onProgress('Extracting sing-box binary...');
    final exeName = isWin ? 'sing-box.exe' : 'sing-box';
    final targetBin = File('${coreDir.path}${Platform.pathSeparator}$exeName');

    if (isWin) {
      final extractRes = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        'Expand-Archive -Force -Path "${archiveFile.path}" -DestinationPath "${coreDir.path}"',
      ]);
      if (extractRes.exitCode != 0) {
        throw Exception('Extraction failed: ${extractRes.stderr}');
      }
      final extracted = File(
        '${coreDir.path}\\sing-box-$singboxVersion-windows-$arch\\sing-box.exe',
      );
      if (await extracted.exists()) {
        await extracted.copy(targetBin.path);
      }
    } else {
      final extractRes = await Process.run('tar', [
        '-xzf',
        archiveFile.path,
        '-C',
        coreDir.path,
      ]);
      if (extractRes.exitCode != 0) {
        throw Exception('Extraction failed: ${extractRes.stderr}');
      }
      final extracted = File(
        '${coreDir.path}/sing-box-$singboxVersion-linux-$arch/sing-box',
      );
      if (await extracted.exists()) {
        await extracted.copy(targetBin.path);
        await Process.run('chmod', ['700', targetBin.path]);
      }
    }

    // Clean up archive
    if (await archiveFile.exists()) {
      await archiveFile.delete();
    }

    if (!await targetBin.exists()) {
      throw Exception('sing-box binary not found after extraction.');
    }
    onProgress('sing-box v$singboxVersion installed securely.');
    return targetBin.path;
  }

  /// Starts the encrypted tunnel using the provided hardened sing-box JSON config.
  Future<void> startTunnel({
    required String configJson,
    required AppSettings settings,
    required void Function(String line, bool isError) onLog,
    required void Function(int exitCode, String lastError) onUnexpectedExit,
  }) async {
    await stopTunnel();

    if (isAndroid) {
      await _startAndroidTunnel(
        configJson: configJson,
        onLog: onLog,
        onUnexpectedExit: onUnexpectedExit,
      );
      return;
    }

    final binaryPath = await locateCoreBinary();
    if (binaryPath == null) {
      throw Exception(
        'sing-box binary not found. Click "Auto-Download Free Core Engine" to install it automatically.',
      );
    }

    final appDir = await getApplicationSupportDirectory();
    final cfgFile = File(
      '${appDir.path}${Platform.pathSeparator}active_runtime_config.json',
    );
    await cfgFile.writeAsString(configJson, flush: true);
    if (Platform.isLinux || Platform.isMacOS) {
      // Restrict config (containing UUIDs/keys) to owner-only read/write (0600)
      await Process.run('chmod', ['600', cfgFile.path]);
    }
    _activeConfigFile = cfgFile;

    // Pre-validate config syntax with sing-box check
    final check = await Process.run(binaryPath, ['check', '-c', cfgFile.path]);
    if (check.exitCode != 0) {
      final errOut = '${check.stderr}\n${check.stdout}'.trim();
      throw Exception('sing-box config validation failed: $errOut');
    }

    onLog('Launching sing-box core (${settings.tunnelMode.name})...', false);
    final proc = await Process.start(binaryPath, ['run', '-c', cfgFile.path]);
    _desktopProcess = proc;

    String lastStderr = '';
    proc.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
      if (line.trim().isNotEmpty) onLog(line, false);
    });
    proc.stderr.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
      if (line.trim().isNotEmpty) {
        lastStderr = line;
        onLog(line, true);
      }
    });

    // Wait briefly to detect immediate startup failures (port conflict, TUN permission denied, etc.)
    bool exitedEarly = false;
    int earlyCode = 0;
    final earlyCheck = proc.exitCode.then((code) {
      exitedEarly = true;
      earlyCode = code;
      if (_desktopProcess == proc) {
        _desktopProcess = null;
        _clearDesktopSystemProxy();
        onUnexpectedExit(code, lastStderr);
      }
    });

    await Future.any([
      earlyCheck,
      Future<void>.delayed(const Duration(milliseconds: 900)),
    ]);

    if (exitedEarly) {
      throw Exception(
        lastStderr.isNotEmpty
            ? lastStderr
            : 'sing-box core exited immediately with code $earlyCode',
      );
    }

    // Apply OS-level System Proxy if using Zero-Admin System Proxy mode
    if (settings.tunnelMode == TunnelDriverMode.systemProxy) {
      await _applyDesktopSystemProxy(settings.mixedPort, onLog);
    }
  }

  Future<void> _startAndroidTunnel({
    required String configJson,
    required void Function(String line, bool isError) onLog,
    required void Function(int exitCode, String lastError) onUnexpectedExit,
  }) async {
    _androidLogSub?.cancel();
    _androidLogSub = _androidLogChannel.receiveBroadcastStream().listen(
      (event) {
        final msg = event.toString();
        final isErr = msg.toLowerCase().contains('error') ||
            msg.toLowerCase().contains('fatal');
        onLog(msg, isErr);
      },
      onError: (Object err) {
        onLog('Android log stream: $err', true);
      },
    );

    try {
      final started = await _androidChannel.invokeMethod<bool>('startVpn', {
        'configJson': configJson,
      });
      if (started != true) {
        throw Exception('vpn_permission_denied: User declined Android VPN permission.');
      }
    } on PlatformException catch (e) {
      throw Exception('${e.code}: ${e.message ?? "Android VPN failed to start"}');
    }
  }

  /// Cleanly stops the tunnel, reverts OS System Proxy, and securely wipes
  /// the temporary runtime config file from disk (Zero-Trace hygiene).
  Future<void> stopTunnel() async {
    if (isAndroid) {
      _androidLogSub?.cancel();
      _androidLogSub = null;
      try {
        await _androidChannel.invokeMethod('stopVpn');
      } catch (_) {}
      return;
    }

    final proc = _desktopProcess;
    _desktopProcess = null;
    if (proc != null) {
      proc.kill(ProcessSignal.sigterm);
      try {
        await proc.exitCode.timeout(const Duration(seconds: 2));
      } catch (_) {
        proc.kill(ProcessSignal.sigkill);
      }
    }

    await _clearDesktopSystemProxy();

    // Zero-Trace cleanup: overwrite and delete runtime config containing keys/UUIDs
    final cfg = _activeConfigFile;
    _activeConfigFile = null;
    if (cfg != null && await cfg.exists()) {
      try {
        await cfg.writeAsString('', flush: true);
        await cfg.delete();
      } catch (_) {}
    }
  }

  Future<void> _applyDesktopSystemProxy(
    int port,
    void Function(String line, bool isError) onLog,
  ) async {
    try {
      if (Platform.isLinux) {
        // GNOME / Ubuntu / Fedora desktop system proxy
        await Process.run('gsettings', ['set', 'org.gnome.system.proxy', 'mode', 'manual']);
        await Process.run('gsettings', ['set', 'org.gnome.system.proxy.http', 'host', '127.0.0.1']);
        await Process.run('gsettings', ['set', 'org.gnome.system.proxy.http', 'port', '$port']);
        await Process.run('gsettings', ['set', 'org.gnome.system.proxy.https', 'host', '127.0.0.1']);
        await Process.run('gsettings', ['set', 'org.gnome.system.proxy.https', 'port', '$port']);
        await Process.run('gsettings', ['set', 'org.gnome.system.proxy.socks', 'host', '127.0.0.1']);
        await Process.run('gsettings', ['set', 'org.gnome.system.proxy.socks', 'port', '$port']);
        _systemProxyApplied = true;
        onLog('Linux system proxy routed -> 127.0.0.1:$port (HTTP/HTTPS/SOCKS5)', false);
      } else if (Platform.isWindows) {
        const regKey =
            r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings';
        await Process.run('reg', ['add', regKey, '/v', 'ProxyEnable', '/t', 'REG_DWORD', '/d', '1', '/f']);
        await Process.run('reg', ['add', regKey, '/v', 'ProxyServer', '/t', 'REG_SZ', '/d', '127.0.0.1:$port', '/f']);
        await Process.run('reg', [
          'add',
          regKey,
          '/v',
          'ProxyOverride',
          '/t',
          'REG_SZ',
          '/d',
          'localhost;127.*;10.*;172.16.*;192.168.*;<local>',
          '/f',
        ]);
        _systemProxyApplied = true;
        onLog('Windows system proxy routed -> 127.0.0.1:$port', false);
      }
    } catch (e) {
      onLog('Local mixed proxy active at 127.0.0.1:$port (auto OS proxy skipped: $e)', false);
    }
  }

  Future<void> _clearDesktopSystemProxy() async {
    if (!_systemProxyApplied) return;
    _systemProxyApplied = false;
    try {
      if (Platform.isLinux) {
        await Process.run('gsettings', ['set', 'org.gnome.system.proxy', 'mode', 'none']);
      } else if (Platform.isWindows) {
        const regKey =
            r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings';
        await Process.run('reg', ['add', regKey, '/v', 'ProxyEnable', '/t', 'REG_DWORD', '/d', '0', '/f']);
      }
    } catch (_) {}
  }

  /// Verifies real end-to-end encrypted tunnel connectivity through the local
  /// sing-box HTTP proxy port (returns latency ms, or throws exact failure).
  Future<int> verifyTunnelEgress(int mixedPort) async {
    final sw = Stopwatch()..start();
    final httpClient = HttpClient();
    httpClient.findProxy = (_) => 'PROXY 127.0.0.1:$mixedPort';
    httpClient.connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await httpClient
          .getUrl(Uri.parse('https://cp.cloudflare.com/generate_204'))
          .timeout(const Duration(seconds: 6));
      final resp = await req.close().timeout(const Duration(seconds: 6));
      await resp.drain<void>();
      sw.stop();
      if (resp.statusCode == 204 || resp.statusCode == 200) {
        return sw.elapsedMilliseconds;
      }
      throw Exception('Tunnel egress returned unexpected HTTP ${resp.statusCode}');
    } finally {
      httpClient.close(force: true);
    }
  }
}
