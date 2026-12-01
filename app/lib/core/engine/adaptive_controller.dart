import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/connection_state.dart';
import '../models/diagnostic_error.dart';
import '../models/network_probe.dart';
import '../models/vpn_profile.dart';
import '../parsers/error_analyzer.dart';
import '../parsers/uri_parser.dart';
import '../theme/app_theme.dart';
import 'network_prober.dart';
import 'platform_tunnel.dart';
import 'singbox_config_builder.dart';
import 'speed_test_engine.dart';
import 'storage_service.dart';

const String _kBootstrapSubUrl =
    String.fromEnvironment('SKYNET_BOOTSTRAP_SUB', defaultValue: '');

class AdaptiveController extends ChangeNotifier {
  final StorageService _storage;
  final PlatformTunnel _tunnel;
  final SpeedTestEngine _speedEngine = SpeedTestEngine();

  List<VpnProfile> _profiles = [];
  String? _selectedProfileId;
  AppSettings _settings = const AppSettings();

  ShieldPhase _phase = ShieldPhase.disconnected;
  String _statusHeadline = 'Unprotected';
  String _statusDetail = 'Campus Wi-Fi can monitor & throttle your traffic';
  SkynetError? _lastError;
  NetworkProbeReport _probeReport = NetworkProbeReport.initial();
  SpeedTestSnapshot _speedSnapshot = const SpeedTestSnapshot();

  DateTime? _connectedAt;
  Duration _uptime = Duration.zero;
  int? _verifiedPingMs;
  int _mutationCount = 0;
  bool _coreInstalled = false;
  bool _isDownloadingCore = false;
  String _coreStatusText = 'Checking engine...';
  bool _zeroTraceMode = true;

  final List<TrafficPoint> _trafficHistory = [];
  final List<LogEntry> _logs = [];
  double _currentDownKbps = 0;
  double _currentUpKbps = 0;
  int _totalDownBytes = 0;
  int _totalUpBytes = 0;

  Timer? _uptimeTimer;
  Timer? _watchdogTimer;
  StreamSubscription<String>? _trafficSub;
  HttpClient? _trafficClient;

  static const List<String> uTlsFingerprints = [
    'chrome',
    'firefox',
    'safari',
    'edge',
    'ios',
    'randomized',
  ];

  static const List<String> stealthSniPresets = [
    'docs.aws.amazon.com',
    'd1.awsstatic.com',
    'www.microsoft.com',
    'dl.google.com',
    'cdn.jsdelivr.net',
  ];

  static const List<int> cloudflareTlsPorts = [
    443,
    8443,
    2053,
    2083,
    2087,
    2096,
  ];

  AdaptiveController({
    StorageService? storage,
    PlatformTunnel? tunnel,
  })  : _storage = storage ?? StorageService(),
        _tunnel = tunnel ?? PlatformTunnel();

  List<VpnProfile> get profiles => List.unmodifiable(_profiles);
  AppSettings get settings => _settings;
  ShieldPhase get phase => _phase;
  String get statusHeadline => _statusHeadline;
  String get statusDetail => _statusDetail;
  SkynetError? get lastError => _lastError;
  NetworkProbeReport get probeReport => _probeReport;
  SpeedTestSnapshot get speedSnapshot => _speedSnapshot;
  Duration get uptime => _uptime;
  int? get verifiedPingMs => _verifiedPingMs;
  int get mutationCount => _mutationCount;
  bool get coreInstalled => _coreInstalled;
  bool get isDownloadingCore => _isDownloadingCore;
  String get coreStatusText => _coreStatusText;
  bool get zeroTraceMode => _zeroTraceMode;
  List<TrafficPoint> get trafficHistory => List.unmodifiable(_trafficHistory);
  List<LogEntry> get logs => List.unmodifiable(_logs);
  double get currentDownKbps => _currentDownKbps;
  double get currentUpKbps => _currentUpKbps;
  int get totalDownBytes => _totalDownBytes;
  int get totalUpBytes => _totalUpBytes;

  bool get isConnected => _phase == ShieldPhase.connected;
  bool get isBusy =>
      _phase == ShieldPhase.probing ||
      _phase == ShieldPhase.connecting ||
      _phase == ShieldPhase.mutating;

  VpnProfile? get selectedProfile {
    if (_profiles.isEmpty) return null;
    return _profiles.firstWhere(
      (p) => p.id == _selectedProfileId,
      orElse: () => _profiles.first,
    );
  }

  VpnStrategy? get activeStrategy => selectedProfile?.activeStrategy;

  Future<void> initialize() async {
    _settings = await _storage.loadSettings();
    SkynetTheme.applyPreset(_settings.themePreset);

    _profiles = await _storage.loadProfiles();
    _selectedProfileId = await _storage.loadSelectedProfileId();
    if (_selectedProfileId == null && _profiles.isNotEmpty) {
      _selectedProfileId = _profiles.first.id;
    }

    final now = DateTime.now();
    _trafficHistory.clear();
    for (int i = 24; i >= 0; i--) {
      _trafficHistory.add(
        TrafficPoint(
          time: now.subtract(Duration(seconds: i)),
          downKbps: 0,
          upKbps: 0,
        ),
      );
    }

    await refreshCoreStatus();

    if (_profiles.isEmpty && _kBootstrapSubUrl.trim().isNotEmpty) {
      try {
        await importFromSubscriptionUrl(_kBootstrapSubUrl.trim());
      } catch (_) {}
    }

    _addLog(LogLevel.info, 'INIT', 'Skynet Shield ready.');
    notifyListeners();
  }

  Future<void> startSpeedTest() async {
    if (_speedSnapshot.isRunning) return;
    await _speedEngine.run(
      useLocalProxy: isConnected && _tunnel.isDesktop,
      mixedPort: _settings.mixedPort,
      onUpdate: (snap) {
        _speedSnapshot = snap;
        notifyListeners();
      },
    );
  }

  void stopSpeedTest() {
    _speedEngine.cancel();
    _speedSnapshot = _speedSnapshot.copyWith(phase: SpeedTestPhase.idle);
    notifyListeners();
  }

  Future<void> refreshCoreStatus() async {
    final path = await _tunnel.locateCoreBinary();
    _coreInstalled = path != null;
    if (_tunnel.isAndroid) {
      _coreStatusText = 'Android native tunnel ready';
    } else if (_coreInstalled) {
      _coreStatusText = 'sing-box ready ($path)';
    } else {
      _coreStatusText = 'Auto-downloads automatically on first connect';
    }
    notifyListeners();
  }

  Future<void> downloadCoreEngine() async {
    if (_isDownloadingCore) return;
    _isDownloadingCore = true;
    _lastError = null;
    notifyListeners();
    try {
      final path = await _tunnel.downloadCoreBinary(
        onProgress: (msg) {
          _coreStatusText = msg;
          _statusDetail = msg;
          _addLog(LogLevel.info, 'CORE', msg);
          notifyListeners();
        },
      );
      _coreInstalled = true;
      _coreStatusText = 'sing-box ready ($path)';
      _addLog(LogLevel.success, 'CORE', 'Installed sing-box engine.');
    } catch (e) {
      _lastError = ErrorAnalyzer.analyze('sing-box download error: $e');
      _addLog(LogLevel.error, 'CORE', 'Auto-download failed: $e');
    } finally {
      _isDownloadingCore = false;
      notifyListeners();
    }
  }

  Future<void> toggleShield() async {
    if (isConnected || isBusy) {
      await disconnect();
    } else {
      await connectAdaptive();
    }
  }

  Future<void> syncRemotePassIfAvailable({bool silent = true}) async {
    final profile = selectedProfile;
    final subUrl = profile?.remoteSubscriptionUrl;
    if (profile == null || subUrl == null || subUrl.trim().isEmpty) return;

    try {
      if (!silent) {
        _statusDetail = 'Checking for updated routes...';
        notifyListeners();
      }
      final resp = await http
          .get(Uri.parse(subUrl.trim()))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200 && resp.body.trim().isNotEmpty) {
        final parsed = UriParser.parseInput(resp.body.trim());
        if (parsed.isNotEmpty && parsed.first.strategies.isNotEmpty) {
          final refreshed = profile.copyWith(
            strategies: parsed.first.strategies,
            activeStrategyIndex: 0,
          );
          await _replaceProfile(refreshed);
          _addLog(
            LogLevel.success,
            'SYNC',
            'Synced ${refreshed.strategies.length} route(s) from pass.',
          );
        }
      }
    } catch (_) {}
  }

  Future<void> connectAdaptive() async {
    var profile = selectedProfile;
    if (profile == null || profile.strategies.isEmpty) {
      _phase = ShieldPhase.error;
      _statusHeadline = 'No Pass Added';
      _statusDetail = 'Paste an Access Pass below or set up your own server';
      _lastError = SkynetError(
        code: SkynetErrorCode.noProfileSelected,
        severity: ErrorSeverity.warning,
        title: 'Add an Access Pass First',
        plainExplanation:
            'Copy the Access Pass link from your host and tap "Paste Access Pass", or open Self-Host to spin up your own server.',
        technicalCode: 'SKY-PASS-000',
        rootCauseHint: 'No server profile loaded yet',
        rawLog: 'No VpnProfile loaded in AdaptiveController.',
        recommendedFix: SkynetFixAction.openSetupWizard,
        fixButtonLabel: 'Open Self-Host / Passes',
      );
      notifyListeners();
      return;
    }

    _lastError = null;
    _mutationCount = 0;
    _phase = ShieldPhase.probing;
    _statusHeadline = 'Connecting...';
    _statusDetail = 'Checking best route through 802.1X campus Wi-Fi';
    notifyListeners();

    if (_tunnel.isDesktop && !_coreInstalled) {
      _statusHeadline = 'Setting up engine...';
      _statusDetail = 'One-time download of sing-box core';
      notifyListeners();
      await downloadCoreEngine();
      if (!_coreInstalled) {
        _phase = ShieldPhase.error;
        _statusHeadline = _lastError?.title ?? 'Engine Download Blocked';
        _statusDetail = 'Use the pre-bundled installer from GitHub Releases';
        notifyListeners();
        return;
      }
    }

    profile = selectedProfile!;
    final candidates = <int>[];
    for (int offset = 0; offset < profile.strategies.length; offset++) {
      final idx =
          (profile.activeStrategyIndex + offset) % profile.strategies.length;
      if (profile.blockUdpStrategies && profile.strategies[idx].isUdp) continue;
      candidates.add(idx);
    }
    if (candidates.isEmpty) candidates.add(0);

    SkynetError? finalError;

    for (int attempt = 0; attempt < candidates.length; attempt++) {
      final stratIdx = candidates[attempt];
      final updatedProfile = profile!.copyWith(activeStrategyIndex: stratIdx);
      await _replaceProfile(updatedProfile);
      profile = updatedProfile;
      final strategy = updatedProfile.activeStrategy;

      if (attempt > 0) {
        _mutationCount++;
        _phase = ShieldPhase.mutating;
        _statusHeadline = 'Switching route (#$_mutationCount)...';
        _statusDetail = _settings.operatorMode
            ? 'Trying ${strategy.label}'
            : 'Previous port was blocked — trying backup route';
        _addLog(
          LogLevel.mutation,
          'ADAPT',
          'Switching to [${strategy.protocolBadge}] ${strategy.address}:${strategy.port}',
        );
      } else {
        _phase = ShieldPhase.connecting;
        _statusHeadline = 'Connecting...';
        _statusDetail = _settings.operatorMode
            ? '${strategy.protocolBadge} • ${strategy.address}:${strategy.port}'
            : 'Establishing encrypted HTTPS tunnel';
        _addLog(
          LogLevel.info,
          'CONNECT',
          'Starting [${strategy.protocolBadge}] -> ${strategy.address}:${strategy.port}',
        );
      }
      notifyListeners();

      try {
        final configJson = SingboxConfigBuilder.buildPrettyJson(
          strategy: strategy,
          settings: _settings,
          isAndroid: _tunnel.isAndroid,
        );

        await _tunnel.startTunnel(
          configJson: configJson,
          settings: _settings,
          onLog: (line, isErr) {
            _addLog(isErr ? LogLevel.warn : LogLevel.info, 'CORE', line);
          },
          onUnexpectedExit: (code, lastErr) {
            if (_phase == ShieldPhase.connected) {
              _handleUnexpectedDrop(code, lastErr);
            }
          },
        );

        if (_tunnel.isDesktop) {
          _statusDetail = 'Verifying connection...';
          notifyListeners();
          _verifiedPingMs =
              await _tunnel.verifyTunnelEgress(_settings.mixedPort);
        } else {
          _verifiedPingMs = await NetworkProber.measureTcpLatency(
            strategy.address,
            strategy.port,
          );
        }

        _phase = ShieldPhase.connected;
        _connectedAt = DateTime.now();
        _uptime = Duration.zero;
        _lastError = null;
        _statusHeadline = 'Protected';
        _statusDetail = _settings.operatorMode
            ? '${strategy.protocolBadge} • uTLS ${strategy.fingerprint.toUpperCase()}${strategy.tlsFragment ? " • FRAG" : ""}'
            : 'Encrypted • Hidden from campus Wi-Fi';
        _addLog(
          LogLevel.success,
          'SHIELD',
          'Connected (${_verifiedPingMs ?? "--"}ms). DNS encrypted via DoH.',
        );
        _startTimersAndTelemetry();
        notifyListeners();
        return;
      } catch (e) {
        final analyzed =
            ErrorAnalyzer.analyze(e.toString(), strategy: strategy);
        finalError = analyzed;
        _addLog(
          LogLevel.error,
          analyzed.technicalCode,
          '${analyzed.title}: ${e.toString()}',
        );
        await _tunnel.stopTunnel();

        if (analyzed.code == SkynetErrorCode.coreBinaryMissing ||
            analyzed.code == SkynetErrorCode.permissionDenied ||
            analyzed.code == SkynetErrorCode.authFailed ||
            !_settings.autoMutateOnBlock) {
          break;
        }
      }
    }

    if (profile?.remoteSubscriptionUrl != null) {
      await syncRemotePassIfAvailable(silent: false);
    }

    _phase = ShieldPhase.error;
    _lastError = finalError ??
        ErrorAnalyzer.analyze('All routes in this pass were blocked.');
    _statusHeadline = _lastError!.title;
    _statusDetail = _lastError!.plainExplanation;
    notifyListeners();
  }

  Future<void> panicMutateRoute() async {
    var profile = selectedProfile;
    if (profile == null || profile.strategies.isEmpty) return;

    _addLog(LogLevel.mutation, 'SWITCH', 'Switching route & packet disguise...');
    await _tunnel.stopTunnel();
    _stopTimersAndTelemetry();

    await syncRemotePassIfAvailable(silent: true);
    profile = selectedProfile!;

    final nextIdx =
        (profile.activeStrategyIndex + 1) % profile.strategies.length;
    final nextFp = uTlsFingerprints[
        (uTlsFingerprints.indexOf(profile.overrideFingerprint ?? 'chrome') +
                1) %
            uTlsFingerprints.length];

    final mutated = profile.copyWith(
      activeStrategyIndex: nextIdx,
      forceTlsFragment: true,
      overrideFingerprint: nextFp,
    );
    await _replaceProfile(mutated);
    await connectAdaptive();
  }

  Future<void> executeErrorFix(SkynetFixAction action) async {
    final profile = selectedProfile;
    switch (action) {
      case SkynetFixAction.downloadCoreBinary:
        await downloadCoreEngine();
        if (_coreInstalled && profile != null) {
          await connectAdaptive();
        }
        break;
      case SkynetFixAction.enableTlsFragment:
        if (profile != null) {
          await _replaceProfile(profile.copyWith(forceTlsFragment: true));
          await connectAdaptive();
        }
        break;
      case SkynetFixAction.switchToTcpOnly:
        if (profile != null) {
          final tcpIdx = profile.strategies.indexWhere((s) => !s.isUdp);
          await _replaceProfile(
            profile.copyWith(
              blockUdpStrategies: true,
              activeStrategyIndex: tcpIdx >= 0 ? tcpIdx : 0,
            ),
          );
          await connectAdaptive();
        }
        break;
      case SkynetFixAction.rotateFingerprint:
        if (profile != null) {
          final current =
              profile.overrideFingerprint ?? profile.activeStrategy.fingerprint;
          final nextFp = uTlsFingerprints[
              (uTlsFingerprints.indexOf(current) + 1) %
                  uTlsFingerprints.length];
          await _replaceProfile(
            profile.copyWith(
              overrideFingerprint: nextFp,
              forceTlsFragment: true,
            ),
          );
          await connectAdaptive();
        }
        break;
      case SkynetFixAction.switchToProxyMode:
        await updateSettings(
          _settings.copyWith(tunnelMode: TunnelDriverMode.systemProxy),
        );
        await connectAdaptive();
        break;
      case SkynetFixAction.mutateStrategy:
        await panicMutateRoute();
        break;
      case SkynetFixAction.runDiagnostics:
        await runNetworkProbe();
        break;
      case SkynetFixAction.retryConnection:
        await connectAdaptive();
        break;
      case SkynetFixAction.openCaptivePortal:
      case SkynetFixAction.openSetupWizard:
        break;
    }
  }

  Future<void> disconnect() async {
    _stopTimersAndTelemetry();
    await _tunnel.stopTunnel();
    _phase = ShieldPhase.disconnected;
    _connectedAt = null;
    _uptime = Duration.zero;
    _verifiedPingMs = null;
    _currentDownKbps = 0;
    _currentUpKbps = 0;
    _statusHeadline = 'Unprotected';
    _statusDetail = 'Disconnected cleanly';

    if (_zeroTraceMode) {
      _logs.clear();
    }
    notifyListeners();
  }

  Future<void> runNetworkProbe() async {
    _addLog(LogLevel.info, 'SCAN', 'Scanning 802.1X campus Wi-Fi...');
    await NetworkProber.runFullProbe(
      activeStrategy: activeStrategy,
      onUpdate: (report) {
        _probeReport = report;
        notifyListeners();
      },
    );
  }

  Future<int> activateAccessPass(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return importFromSubscriptionUrl(trimmed);
    }
    return importFromText(trimmed);
  }

  Future<int> importFromText(String rawText, {String? remoteUrl}) async {
    final imported = UriParser.parseInput(rawText).map((p) {
      return remoteUrl != null
          ? p.copyWith(remoteSubscriptionUrl: remoteUrl)
          : p;
    }).toList();
    _profiles = [...imported, ..._profiles];
    _selectedProfileId = imported.first.id;
    await _storage.saveProfiles(_profiles);
    await _storage.saveSelectedProfileId(_selectedProfileId);
    _lastError = null;
    if (_phase == ShieldPhase.error) {
      _phase = ShieldPhase.disconnected;
      _statusHeadline = 'Pass Ready';
      _statusDetail = 'Tap the lock above to connect';
    }
    notifyListeners();
    return imported.length;
  }

  Future<int> importFromSubscriptionUrl(String url) async {
    final cleanUrl = url.trim();
    final resp =
        await http.get(Uri.parse(cleanUrl)).timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw Exception('Pass server returned HTTP ${resp.statusCode}');
    }
    return importFromText(resp.body, remoteUrl: cleanUrl);
  }

  Future<void> addCloudflareWorkerProfile({
    required String workerDomain,
    required String userUuid,
    String? name,
  }) async {
    final profile = UriParser.buildCloudflareWorkerProfile(
      workerDomain: workerDomain,
      userUuid: userUuid,
      customName: name,
    );
    _profiles = [profile, ..._profiles];
    _selectedProfileId = profile.id;
    await _storage.saveProfiles(_profiles);
    await _storage.saveSelectedProfileId(_selectedProfileId);
    notifyListeners();
  }

  Future<void> selectProfile(String id) async {
    _selectedProfileId = id;
    await _storage.saveSelectedProfileId(id);
    notifyListeners();
  }

  Future<void> selectStrategyIndex(int index) async {
    final profile = selectedProfile;
    if (profile == null) return;
    await _replaceProfile(profile.copyWith(activeStrategyIndex: index));
    if (isConnected) {
      await connectAdaptive();
    }
  }

  Future<void> deleteProfile(String id) async {
    if (_selectedProfileId == id && isConnected) {
      await disconnect();
    }
    _profiles.removeWhere((p) => p.id == id);
    if (_selectedProfileId == id) {
      _selectedProfileId = _profiles.isNotEmpty ? _profiles.first.id : null;
      await _storage.saveSelectedProfileId(_selectedProfileId);
    }
    await _storage.saveProfiles(_profiles);
    notifyListeners();
  }

  Future<void> updateActiveProfileMutations({
    bool? forceTlsFragment,
    String? overrideFingerprint,
    bool clearFingerprint = false,
    String? overrideSni,
    bool clearSni = false,
    int? overridePort,
    bool clearPort = false,
    bool? blockUdpStrategies,
    bool reconnectIfActive = true,
  }) async {
    final profile = selectedProfile;
    if (profile == null) return;
    final updated = profile.copyWith(
      forceTlsFragment: forceTlsFragment,
      overrideFingerprint: overrideFingerprint,
      clearOverrideFingerprint: clearFingerprint,
      overrideSni: overrideSni,
      clearOverrideSni: clearSni,
      overridePort: overridePort,
      clearOverridePort: clearPort,
      blockUdpStrategies: blockUdpStrategies,
    );
    await _replaceProfile(updated);
    if (reconnectIfActive && isConnected) {
      await connectAdaptive();
    }
  }

  Future<void> pingAllStrategiesInSelectedProfile() async {
    final profile = selectedProfile;
    if (profile == null) return;
    final updated = <VpnStrategy>[];
    for (final s in profile.strategies) {
      final ms = s.isUdp
          ? null
          : await NetworkProber.measureTcpLatency(s.address, s.port);
      updated.add(s.copyWith(latencyMs: ms ?? -1));
    }
    await _replaceProfile(profile.copyWith(strategies: updated));
  }

  Future<void> updateSettings(AppSettings next) async {
    _settings = next;
    SkynetTheme.applyPreset(next.themePreset);
    await _storage.saveSettings(next);
    notifyListeners();
  }

  Future<void> setThemePreset(SkynetThemePreset preset) async {
    await updateSettings(_settings.copyWith(themePreset: preset));
  }

  void setZeroTraceMode(bool enabled) {
    _zeroTraceMode = enabled;
    notifyListeners();
  }

  void clearLogs() {
    _logs.clear();
    notifyListeners();
  }

  void clearError() {
    _lastError = null;
    if (_phase == ShieldPhase.error) {
      _phase = ShieldPhase.disconnected;
      _statusHeadline = 'Unprotected';
      _statusDetail = 'Tap the lock above to connect';
    }
    notifyListeners();
  }

  Future<void> _replaceProfile(VpnProfile updated) async {
    final idx = _profiles.indexWhere((p) => p.id == updated.id);
    if (idx >= 0) {
      _profiles[idx] = updated;
      await _storage.saveProfiles(_profiles);
      notifyListeners();
    }
  }

  void _handleUnexpectedDrop(int code, String lastErr) {
    _stopTimersAndTelemetry();
    if (_settings.autoMutateOnBlock && _mutationCount < 4) {
      panicMutateRoute();
    } else {
      _phase = ShieldPhase.error;
      _lastError = ErrorAnalyzer.analyze(lastErr, strategy: activeStrategy);
      _statusHeadline = _lastError!.title;
      _statusDetail = _lastError!.plainExplanation;
      notifyListeners();
    }
  }

  void _startTimersAndTelemetry() {
    _stopTimersAndTelemetry();

    _uptimeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_connectedAt != null) {
        _uptime = DateTime.now().difference(_connectedAt!);
        notifyListeners();
      }
    });

    _connectClashTrafficStream();

    _watchdogTimer = Timer.periodic(const Duration(seconds: 25), (_) async {
      if (_phase != ShieldPhase.connected || !_tunnel.isDesktop) return;
      try {
        final ms = await _tunnel.verifyTunnelEgress(_settings.mixedPort);
        _verifiedPingMs = ms;
        notifyListeners();
      } catch (_) {
        if (_settings.autoMutateOnBlock) {
          await panicMutateRoute();
        }
      }
    });
  }

  Future<void> _connectClashTrafficStream() async {
    try {
      _trafficClient = HttpClient();
      final req = await _trafficClient!.getUrl(
        Uri.parse('http://127.0.0.1:${_settings.clashApiPort}/traffic'),
      );
      final resp = await req.close();
      _trafficSub = resp
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          if (line.trim().isEmpty) return;
          try {
            final map = jsonDecode(line) as Map<String, dynamic>;
            final downBytesSec = (map['down'] as num?)?.toDouble() ?? 0;
            final upBytesSec = (map['up'] as num?)?.toDouble() ?? 0;
            _totalDownBytes += downBytesSec.round();
            _totalUpBytes += upBytesSec.round();
            _currentDownKbps = downBytesSec / 1024.0;
            _currentUpKbps = upBytesSec / 1024.0;
            _trafficHistory.add(
              TrafficPoint(
                time: DateTime.now(),
                downKbps: _currentDownKbps,
                upKbps: _currentUpKbps,
              ),
            );
            if (_trafficHistory.length > 36) {
              _trafficHistory.removeAt(0);
            }
            notifyListeners();
          } catch (_) {}
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _stopTimersAndTelemetry() {
    _uptimeTimer?.cancel();
    _uptimeTimer = null;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _trafficSub?.cancel();
    _trafficSub = null;
    _trafficClient?.close(force: true);
    _trafficClient = null;
  }

  void _addLog(LogLevel level, String tag, String message) {
    _logs.insert(0, LogEntry(level: level, tag: tag, message: message));
    if (_logs.length > 250) {
      _logs.removeLast();
    }
  }

  @override
  void dispose() {
    _speedEngine.cancel();
    _stopTimersAndTelemetry();
    _tunnel.stopTunnel();
    super.dispose();
  }
}
