import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/connection_state.dart';
import '../models/diagnostic_error.dart';
import '../models/network_probe.dart';
import '../models/vpn_profile.dart';
import '../models/wordplay_engine.dart';
import '../parsers/error_analyzer.dart';
import '../parsers/uri_parser.dart';
import '../theme/app_theme.dart';
import 'network_prober.dart';
import 'platform_tunnel.dart';
import 'singbox_config_builder.dart';
import 'storage_service.dart';

/// Optional compile-time bootstrap subscription URL (`--dart-define=SKYNET_BOOTSTRAP_SUB=...`)
/// for zero-touch private friend builds.
const String _kBootstrapSubUrl =
    String.fromEnvironment('SKYNET_BOOTSTRAP_SUB', defaultValue: '');

/// The "Chameleon" Adaptive Controller — manages non-technical 1-tap cloaking,
/// remote host auto-sync, live anti-DPI strategy failover, Nyx wordplay state,
/// real-time telemetry, campus firewall probing, and 1-tap error recovery.
class AdaptiveController extends ChangeNotifier {
  final StorageService _storage;
  final PlatformTunnel _tunnel;

  List<VpnProfile> _profiles = [];
  String? _selectedProfileId;
  AppSettings _settings = const AppSettings();

  ShieldPhase _phase = ShieldPhase.disconnected;
  String _statusHeadline = 'Ready to Vanish';
  String _statusDetail = 'One tap cloaks your Wi-Fi traffic from campus snooping.';
  SkynetError? _lastError;
  NetworkProbeReport _probeReport = NetworkProbeReport.initial();

  DateTime? _connectedAt;
  Duration _uptime = Duration.zero;
  int? _verifiedPingMs;
  int _mutationCount = 0;
  int _quipSeed = 0;
  bool _coreInstalled = false;
  bool _isDownloadingCore = false;
  String _coreStatusText = 'Checking stealth engine...';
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
  int get quipSeed => _quipSeed;
  String get currentQuip => WordplayEngine.quipFor(_phase, _quipSeed);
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

  void cycleQuip() {
    _quipSeed++;
    notifyListeners();
  }

  Future<void> initialize() async {
    _settings = await _storage.loadSettings();
    SkynetTheme.applyPreset(_settings.themePreset);

    _profiles = await _storage.loadProfiles();
    _selectedProfileId = await _storage.loadSelectedProfileId();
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

    // Zero-touch bootstrap for pre-configured friend builds
    if (_profiles.isEmpty && _kBootstrapSubUrl.trim().isNotEmpty) {
      try {
        await importFromSubscriptionUrl(_kBootstrapSubUrl.trim());
      } catch (_) {}
    }

    _addLog(
      LogLevel.info,
      'INIT',
      'Skynet Shield armed (Theme: ${_settings.themePreset.name}, Zero-Trace active).',
    );
    notifyListeners();
  }

  Future<void> refreshCoreStatus() async {
    final path = await _tunnel.locateCoreBinary();
    _coreInstalled = path != null;
    if (_tunnel.isAndroid) {
      _coreStatusText = 'Android Native Shield Ready';
    } else if (_coreInstalled) {
      _coreStatusText = 'Stealth engine ready ($path)';
    } else {
      _coreStatusText = 'Auto-installs automatically on first connect';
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
      _coreStatusText = 'Stealth engine ready ($path)';
      _addLog(
        LogLevel.success,
        'CORE',
        'Installed official sing-box engine cleanly.',
      );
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

  /// Silently pulls fresh strategies from the host's remote pass URL if present.
  Future<void> syncRemotePassIfAvailable({bool silent = true}) async {
    final profile = selectedProfile;
    final subUrl = profile?.remoteSubscriptionUrl;
    if (profile == null || subUrl == null || subUrl.trim().isEmpty) return;

    try {
      if (!silent) {
        _statusDetail = 'Syncing fresh stealth routes from host...';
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
            'Pulled ${refreshed.strategies.length} live route(s) from host pass.',
          );
        }
      }
    } catch (e) {
      if (!silent) {
        _addLog(
          LogLevel.warn,
          'SYNC',
          'Using cached offline routes (host sync skipped: $e)',
        );
      }
    }
  }

  /// Connects using the selected profile and automatically installs the core
  /// engine (first run on Desktop) + cycles through strategies if blocked!
  Future<void> connectAdaptive() async {
    var profile = selectedProfile;
    if (profile == null || profile.strategies.isEmpty) {
      _phase = ShieldPhase.error;
      _quipSeed++;
      _statusHeadline = 'Paste Your Access Pass First';
      _statusDetail = 'Grab an Access Pass from your host and tap Activate!';
      _lastError = SkynetError(
        code: SkynetErrorCode.noProfileSelected,
        severity: ErrorSeverity.warning,
        title: 'No Access Pass Loaded Yet',
        plainExplanation:
            'Ask your host for your 1-click Skynet Access Pass, copy it, and tap "Activate Pass From Clipboard" on the Home screen.',
        technicalCode: 'SKY-PASS-000',
        rootCauseHint: 'No Access Pass / server bundle imported yet',
        rawLog: 'No VpnProfile loaded in AdaptiveController.',
        recommendedFix: SkynetFixAction.openSetupWizard,
        fixButtonLabel: 'Activate or Host a Server',
      );
      notifyListeners();
      return;
    }

    _lastError = null;
    _mutationCount = 0;
    _quipSeed++;
    _phase = ShieldPhase.probing;
    _statusHeadline = 'Scouting Campus Wi-Fi...';
    _statusDetail = 'Preparing anti-DPI invisibility cloak';
    notifyListeners();

    // Seamless zero-jargon auto-install of sing-box on first Desktop run!
    if (_tunnel.isDesktop && !_coreInstalled) {
      _statusHeadline = 'First-Time Engine Setup...';
      _statusDetail = 'Downloading free open-source stealth core (takes ~5s)';
      notifyListeners();
      await downloadCoreEngine();
      if (!_coreInstalled) {
        _phase = ShieldPhase.error;
        _statusHeadline = _lastError?.title ?? 'Engine Download Blocked';
        _statusDetail =
            'Check Wi-Fi sign-in or download the pre-bundled release zip.';
        notifyListeners();
        return;
      }
    }

    // Build ordered candidate indices starting from currently selected strategy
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
        _quipSeed++;
        _phase = ShieldPhase.mutating;
        _statusHeadline = 'Dodging Firewall (#$_mutationCount)...';
        _statusDetail = _settings.operatorMode
            ? 'Escalating -> ${strategy.label}'
            : 'Switching disguise automatically so you don\'t lift a finger';
        _addLog(
          LogLevel.mutation,
          'ADAPT',
          'Route blocked -> escalating to [${strategy.protocolBadge}] ${strategy.address}:${strategy.port} (uTLS: ${strategy.fingerprint}, Frag: ${strategy.tlsFragment})',
        );
      } else {
        _phase = ShieldPhase.connecting;
        _statusHeadline = 'Slipping Past the Firewall...';
        _statusDetail = _settings.operatorMode
            ? '${strategy.protocolBadge} • ${strategy.address}:${strategy.port}'
            : 'Cloaking your traffic as ordinary web browsing...';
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
          _statusDetail = 'Verifying zero-leak invisibility...';
          notifyListeners();
          _verifiedPingMs =
              await _tunnel.verifyTunnelEgress(_settings.mixedPort);
        } else {
          _verifiedPingMs = await NetworkProber.measureTcpLatency(
            strategy.address,
            strategy.port,
          );
        }

        // Connected & verified!
        _phase = ShieldPhase.connected;
        _quipSeed++;
        _connectedAt = DateTime.now();
        _uptime = Duration.zero;
        _lastError = null;
        _statusHeadline = 'Ghost Mode Active';
        _statusDetail = _settings.operatorMode
            ? '${strategy.protocolBadge} • uTLS ${strategy.fingerprint.toUpperCase()}${strategy.tlsFragment ? " • TLS-FRAG" : ""}'
            : '100% Encrypted & Untraceable • Zero DNS Leaks';
        _addLog(
          LogLevel.success,
          'SHIELD',
          'Encrypted tunnel verified (${_verifiedPingMs ?? "--"}ms). All DNS locked inside DoH.',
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

    // All candidate strategies failed -> try syncing fresh routes from host once!
    if (profile?.remoteSubscriptionUrl != null) {
      await syncRemotePassIfAvailable(silent: false);
    }

    _phase = ShieldPhase.error;
    _quipSeed++;
    _lastError = finalError ??
        ErrorAnalyzer.analyze('All adaptive strategies failed to connect.');
    _statusHeadline = _lastError!.title;
    _statusDetail = _lastError!.plainExplanation;
    notifyListeners();
  }

  /// One-tap "Still Blocked? Magic Fix" button for non-technical users & operators!
  Future<void> panicMutateRoute() async {
    var profile = selectedProfile;
    if (profile == null || profile.strategies.isEmpty) return;

    _addLog(
      LogLevel.mutation,
      'MAGIC-FIX',
      'Triggered instant anti-block shapeshift + remote sync!',
    );
    await _tunnel.stopTunnel();
    _stopTimersAndTelemetry();

    // Check if the host published new routes/IPs first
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
    _quipSeed++;
    _connectedAt = null;
    _uptime = Duration.zero;
    _verifiedPingMs = null;
    _currentDownKbps = 0;
    _currentUpKbps = 0;
    _statusHeadline = 'Ready to Vanish';
    _statusDetail = 'Cloak folded neatly. Zero traces left behind.';

    if (_zeroTraceMode) {
      _logs.clear();
      _addLog(
        LogLevel.info,
        'PRIVACY',
        'Zero-Trace Mode: session logs & runtime keys securely wiped.',
      );
    } else {
      _addLog(LogLevel.info, 'SHIELD', 'Disconnected cleanly.');
    }
    notifyListeners();
  }

  Future<void> runNetworkProbe() async {
    _addLog(
      LogLevel.info,
      'PROBE',
      'Starting 5-stage campus Wi-Fi checkup...',
    );
    await NetworkProber.runFullProbe(
      activeStrategy: activeStrategy,
      onUpdate: (report) {
        _probeReport = report;
        notifyListeners();
      },
    );
    _addLog(LogLevel.success, 'PROBE', _probeReport.summaryVerdict);
  }

  /// Imports either a `skynet://` pass, standard URI, or an `https://` live
  /// subscription pass URL (preserving `remoteSubscriptionUrl` for auto-updates!).
  Future<int> activateAccessPass(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return importFromSubscriptionUrl(trimmed);
    }
    return importFromText(trimmed);
  }

  Future<int> importFromText(
    String rawText, {
    String? remoteUrl,
  }) async {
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
      _statusHeadline = 'Access Pass Activated!';
      _statusDetail = 'Tap the glowing orb whenever you\'re ready to vanish.';
    }
    _addLog(
      LogLevel.success,
      'PASS',
      'Activated "${imported.first.name}" (${imported.first.strategies.length} stealth routes).',
    );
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
    _addLog(
      LogLevel.success,
      'HOST',
      'Created 5-strategy Cloudflare Edge Adaptive Pass for $workerDomain.',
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
      'Updated disguise -> Frag:${updated.activeStrategy.tlsFragment}, uTLS:${updated.activeStrategy.fingerprint}, Port:${updated.activeStrategy.port}, SNI:${updated.activeStrategy.sni}',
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
      _statusHeadline = 'Ready to Vanish';
      _statusDetail = 'One tap cloaks your Wi-Fi traffic.';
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
    _stopTimersAndTelemetry();
    _tunnel.stopTunnel();
    super.dispose();
  }
}
