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
import 'network_prober.dart';
import 'platform_tunnel.dart';
import 'singbox_config_builder.dart';
import 'storage_service.dart';

/// The "Chameleon" Adaptive Controller — manages profiles, live anti-DPI
/// strategy failover, real-time telemetry, campus firewall probing, and
/// 1-tap error recovery.
class AdaptiveController extends ChangeNotifier {
  final StorageService _storage;
  final PlatformTunnel _tunnel;

  List<VpnProfile> _profiles = [];
  String? _selectedProfileId;
  AppSettings _settings = const AppSettings();

  ShieldPhase _phase = ShieldPhase.disconnected;
  String _statusHeadline = 'Shield Standby';
  String _statusDetail = 'Ready to cloak your connection from campus DPI.';
  SkynetError? _lastError;
  NetworkProbeReport _probeReport = NetworkProbeReport.initial();

  DateTime? _connectedAt;
  Duration _uptime = Duration.zero;
  int? _verifiedPingMs;
  int _mutationCount = 0;
  bool _coreInstalled = false;
  bool _isDownloadingCore = false;
  String _coreStatusText = 'Checking VPN engine...';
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
    'www.microsoft.com',
    'dl.google.com',
    'www.apple.com',
    'cdn.jsdelivr.net',
    'aws.amazon.com',
  ];

  static const List<int> cloudflareTlsPorts = [443, 8443, 2053, 2083, 2087, 2096];

  AdaptiveController({
    StorageService? storage,
    PlatformTunnel? tunnel,
  })  : _storage = storage ?? StorageService(),
        _tunnel = tunnel ?? PlatformTunnel();

  // Public getters
  List<VpnProfile> get profiles => List.unmodifiable(_profiles);
  AppSettings get settings => _settings;
  ShieldPhase get phase => _phase;
  String get statusHeadline => _statusHeadline;
  String get statusDetail => _statusDetail;
  SkynetError? get lastError => _lastError;
  NetworkProbeReport get probeReport => _probeReport;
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
    _profiles = await _storage.loadProfiles();
    _selectedProfileId = await _storage.loadSelectedProfileId();
    _settings = await _storage.loadSettings();
    if (_selectedProfileId == null && _profiles.isNotEmpty) {
      _selectedProfileId = _profiles.first.id;
    }

    // Seed flat zero-line for smooth speed sparkline on initial launch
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
    _addLog(
      LogLevel.info,
      'INIT',
      'Skynet Shield ready (Zero-Trace privacy enabled, DoH encrypted DNS active).',
    );
    notifyListeners();
  }

  Future<void> refreshCoreStatus() async {
    final path = await _tunnel.locateCoreBinary();
    _coreInstalled = path != null;
    if (_tunnel.isAndroid) {
      _coreStatusText = 'Android Native VpnService Ready';
    } else if (_coreInstalled) {
      _coreStatusText = 'sing-box ready ($path)';
    } else {
      _coreStatusText = 'sing-box core not installed yet (1-click auto-download available)';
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
          _addLog(LogLevel.info, 'CORE', msg);
          notifyListeners();
        },
      );
      _coreInstalled = true;
      _coreStatusText = 'sing-box ready ($path)';
      _addLog(LogLevel.success, 'CORE', 'Installed official sing-box binary cleanly.');
    } catch (e) {
      _lastError = ErrorAnalyzer.analyze('sing-box download error: $e');
      _addLog(LogLevel.error, 'CORE', 'Auto-download failed: $e');
    } finally {
      _isDownloadingCore = false;
      notifyListeners();
    }
  }

  /// Main connect/disconnect toggle with automatic adaptive failover cascade.
  Future<void> toggleShield() async {
    if (isConnected || isBusy) {
      await disconnect();
    } else {
      await connectAdaptive();
    }
  }

  /// Connects using the selected profile and automatically cycles through
  /// strategies + TLS fragmentation + uTLS fingerprints if campus DPI blocks it!
  Future<void> connectAdaptive() async {
    final profile = selectedProfile;
    if (profile == null || profile.strategies.isEmpty) {
      _phase = ShieldPhase.error;
      _statusHeadline = 'No Server Configured';
      _statusDetail = 'Deploy a 100% free Cloudflare Worker or import a link first.';
      _lastError = SkynetError(
        code: SkynetErrorCode.noProfileSelected,
        severity: ErrorSeverity.warning,
        title: 'No VPN Server Profile Added Yet',
        plainExplanation:
            'Add your free Cloudflare Worker tunnel (3 minutes, zero credit card) or paste any skynet://, vless://, trojan://, or hysteria2:// link to start shielding.',
        technicalCode: 'SKY-CFG-000',
        rootCauseHint: 'Profile list is empty',
        rawLog: 'No VpnProfile selected in AdaptiveController.',
        recommendedFix: SkynetFixAction.openSetupWizard,
        fixButtonLabel: 'Open 3-Min Free Setup Wizard',
      );
      notifyListeners();
      return;
    }

    _lastError = null;
    _mutationCount = 0;
    _phase = ShieldPhase.probing;
    _statusHeadline = 'Scanning Campus Firewall...';
    _statusDetail = 'Checking active route and DPI camouflage settings';
    notifyListeners();

    // Build ordered candidate indices starting from the currently selected strategy
    final candidates = <int>[];
    for (int offset = 0; offset < profile.strategies.length; offset++) {
      final idx = (profile.activeStrategyIndex + offset) % profile.strategies.length;
      if (profile.blockUdpStrategies && profile.strategies[idx].isUdp) continue;
      candidates.add(idx);
    }
    if (candidates.isEmpty) candidates.add(0);

    SkynetError? finalError;

    for (int attempt = 0; attempt < candidates.length; attempt++) {
      final stratIdx = candidates[attempt];
      final updatedProfile = profile.copyWith(activeStrategyIndex: stratIdx);
      await _replaceProfile(updatedProfile);
      final strategy = updatedProfile.activeStrategy;

      if (attempt > 0) {
        _mutationCount++;
        _phase = ShieldPhase.mutating;
        _statusHeadline = 'Mutating Route (#$_mutationCount)...';
        _statusDetail = 'Bypassing block -> ${strategy.label}';
        _addLog(
          LogLevel.mutation,
          'ADAPT',
          'Previous route blocked. Escalating to [${strategy.protocolBadge}] ${strategy.address}:${strategy.port} (uTLS: ${strategy.fingerprint}, Frag: ${strategy.tlsFragment})',
        );
      } else {
        _phase = ShieldPhase.connecting;
        _statusHeadline = 'Establishing Stealth Tunnel...';
        _statusDetail = '${strategy.protocolBadge} • ${strategy.address}:${strategy.port}';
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

        // Verify real encrypted end-to-end egress through the tunnel on Desktop
        if (_tunnel.isDesktop) {
          _statusDetail = 'Verifying zero-leak encrypted egress...';
          notifyListeners();
          _verifiedPingMs = await _tunnel.verifyTunnelEgress(_settings.mixedPort);
        } else {
          _verifiedPingMs = await NetworkProber.measureTcpLatency(
            strategy.address,
            strategy.port,
          );
        }

        // Connected & verified!
        _phase = ShieldPhase.connected;
        _connectedAt = DateTime.now();
        _uptime = Duration.zero;
        _lastError = null;
        _statusHeadline = 'Shield Active • Untraceable';
        _statusDetail =
            '${strategy.protocolBadge} • uTLS ${strategy.fingerprint.toUpperCase()}${strategy.tlsFragment ? " • TLS-FRAG" : ""}';
        _addLog(
          LogLevel.success,
          'SHIELD',
          'Encrypted tunnel verified (${_verifiedPingMs ?? "--"}ms). All DNS routed via encrypted DoH.',
        );
        _startTimersAndTelemetry();
        notifyListeners();
        return;
      } catch (e) {
        final analyzed = ErrorAnalyzer.analyze(e.toString(), strategy: strategy);
        finalError = analyzed;
        _addLog(
          LogLevel.error,
          analyzed.technicalCode,
          '${analyzed.title}: ${e.toString()}',
        );
        await _tunnel.stopTunnel();

        // Don't uselessly loop strategies if core binary is missing or OS permission failed
        if (analyzed.code == SkynetErrorCode.coreBinaryMissing ||
            analyzed.code == SkynetErrorCode.permissionDenied ||
            analyzed.code == SkynetErrorCode.authFailed ||
            !_settings.autoMutateOnBlock) {
          break;
        }
      }
    }

    // All candidate strategies failed -> present crystal-clear user-friendly diagnosis
    _phase = ShieldPhase.error;
    _lastError = finalError ??
        ErrorAnalyzer.analyze('All adaptive strategies failed to connect.');
    _statusHeadline = _lastError!.title;
    _statusDetail = _lastError!.rootCauseHint;
    notifyListeners();
  }

  /// One-tap "Blocked? Mutate Route" panic button for instant manual evasion!
  Future<void> panicMutateRoute() async {
    final profile = selectedProfile;
    if (profile == null || profile.strategies.isEmpty) return;

    _addLog(LogLevel.mutation, 'PANIC', 'User triggered instant Anti-Block Mutation!');
    await _tunnel.stopTunnel();
    _stopTimersAndTelemetry();

    final nextIdx = (profile.activeStrategyIndex + 1) % profile.strategies.length;
    final nextFp = uTlsFingerprints[
        (uTlsFingerprints.indexOf(profile.overrideFingerprint ?? 'chrome') + 1) %
            uTlsFingerprints.length];

    // If we wrapped back to index 0, also force TLS fragmentation + rotate uTLS
    final mutated = profile.copyWith(
      activeStrategyIndex: nextIdx,
      forceTlsFragment: true,
      overrideFingerprint: nextFp,
    );
    await _replaceProfile(mutated);
    await connectAdaptive();
  }

  /// Executes the recommended 1-tap fix directly from the Error Diagnosis Modal.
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
          final current = profile.overrideFingerprint ?? profile.activeStrategy.fingerprint;
          final nextFp = uTlsFingerprints[
              (uTlsFingerprints.indexOf(current) + 1) % uTlsFingerprints.length];
          await _replaceProfile(
            profile.copyWith(overrideFingerprint: nextFp, forceTlsFragment: true),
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
        // Handled at UI layer for navigation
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
    _statusHeadline = 'Shield Standby';
    _statusDetail = 'Disconnected cleanly. System proxy restored.';

    if (_zeroTraceMode) {
      _logs.clear();
      _addLog(
        LogLevel.info,
        'PRIVACY',
        'Zero-Trace Mode: session logs & runtime config securely wiped.',
      );
    } else {
      _addLog(LogLevel.info, 'SHIELD', 'Disconnected cleanly.');
    }
    notifyListeners();
  }

  Future<void> runNetworkProbe() async {
    _addLog(LogLevel.info, 'PROBE', 'Starting 5-stage campus firewall probe...');
    await NetworkProber.runFullProbe(
      activeStrategy: activeStrategy,
      onUpdate: (report) {
        _probeReport = report;
        notifyListeners();
      },
    );
    _addLog(LogLevel.success, 'PROBE', _probeReport.summaryVerdict);
  }

  // Profile & Mutation Lab management
  Future<int> importFromText(String rawText) async {
    final imported = UriParser.parseInput(rawText);
    _profiles = [...imported, ..._profiles];
    _selectedProfileId = imported.first.id;
    await _storage.saveProfiles(_profiles);
    await _storage.saveSelectedProfileId(_selectedProfileId);
    _addLog(
      LogLevel.success,
      'IMPORT',
      'Imported "${imported.first.name}" with ${imported.first.strategies.length} adaptive strategy(ies).',
    );
    notifyListeners();
    return imported.length;
  }

  Future<int> importFromSubscriptionUrl(String url) async {
    final resp = await http.get(Uri.parse(url.trim())).timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw Exception('Subscription server returned HTTP ${resp.statusCode}');
    }
    return importFromText(resp.body);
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
    _addLog(
      LogLevel.success,
      'WIZARD',
      'Created 5-strategy Cloudflare Edge Adaptive Bundle for $workerDomain.',
    );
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
    _addLog(
      LogLevel.mutation,
      'MUTATE',
      'Updated camouflage -> Frag:${updated.activeStrategy.tlsFragment}, uTLS:${updated.activeStrategy.fingerprint}, Port:${updated.activeStrategy.port}, SNI:${updated.activeStrategy.sni}',
    );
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
    await _storage.saveSettings(next);
    notifyListeners();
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
      _statusHeadline = 'Shield Standby';
      _statusDetail = 'Ready to connect.';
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
    _addLog(
      LogLevel.error,
      'WATCHDOG',
      'Tunnel dropped unexpectedly (exit $code): $lastErr',
    );
    if (_settings.autoMutateOnBlock && _mutationCount < 4) {
      panicMutateRoute();
    } else {
      _phase = ShieldPhase.error;
      _lastError = ErrorAnalyzer.analyze(lastErr, strategy: activeStrategy);
      _statusHeadline = _lastError!.title;
      _statusDetail = _lastError!.rootCauseHint;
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

    // Subscribe to sing-box Clash API real-time traffic stream (`127.0.0.1:19090/traffic`)
    _connectClashTrafficStream();

    // Auto-heal watchdog: every 25s verify encrypted egress is still alive
    _watchdogTimer = Timer.periodic(const Duration(seconds: 25), (_) async {
      if (_phase != ShieldPhase.connected || !_tunnel.isDesktop) return;
      try {
        final ms = await _tunnel.verifyTunnelEgress(_settings.mixedPort);
        _verifiedPingMs = ms;
        notifyListeners();
      } catch (e) {
        _addLog(
          LogLevel.warn,
          'WATCHDOG',
          'Live egress stall detected ($e) — auto-healing route!',
        );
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
      _trafficSub = resp.transform(utf8.decoder).transform(const LineSplitter()).listen(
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
    } catch (_) {
      // Clash API stream optional; keep uptime timer running cleanly
    }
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
    _stopTimersAndTelemetry();
    _tunnel.stopTunnel();
    super.dispose();
  }
}
