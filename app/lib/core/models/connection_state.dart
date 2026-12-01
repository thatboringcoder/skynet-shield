import '../theme/app_theme.dart';

enum ShieldPhase {
  disconnected,
  probing,
  connecting,
  mutating,
  connected,
  error,
}

enum RoutingMode {
  global,
  bypassLan,
  splitCampus,
}

enum TunnelDriverMode {
  systemProxy, // Zero-admin friction on Windows/Linux
  tunFullDevice, // Full system TUN interface (default on Android VpnService)
}

class TrafficPoint {
  final DateTime time;
  final double downKbps;
  final double upKbps;

  const TrafficPoint({
    required this.time,
    required this.downKbps,
    required this.upKbps,
  });
}

enum LogLevel { info, success, warn, error, mutation }

class LogEntry {
  final DateTime timestamp;
  final LogLevel level;
  final String tag;
  final String message;

  LogEntry({
    DateTime? timestamp,
    required this.level,
    required this.tag,
    required this.message,
  }) : timestamp = timestamp ?? DateTime.now();
}

class AppSettings {
  final SkynetThemePreset themePreset;
  final bool operatorMode; // False by default for non-technical end users; true unlocks Host/Admin tools
  final bool showCompanionMascot; // Enables Nyx the Stealth Chameleon + witty campus wordplay
  final RoutingMode routingMode;
  final TunnelDriverMode tunnelMode;
  final bool autoMutateOnBlock;
  final bool autoFragmentOnDpi;
  final String dohServer;
  final int mixedPort;
  final int clashApiPort;
  final bool enableStrictKillSwitch;

  const AppSettings({
    this.themePreset = SkynetThemePreset.matrixGhost,
    this.operatorMode = false,
    this.showCompanionMascot = true,
    this.routingMode = RoutingMode.bypassLan,
    this.tunnelMode = TunnelDriverMode.systemProxy,
    this.autoMutateOnBlock = true,
    this.autoFragmentOnDpi = true,
    this.dohServer = 'https://9.9.9.9/dns-query',
    this.mixedPort = 10808,
    this.clashApiPort = 19090,
    this.enableStrictKillSwitch = false,
  });

  AppSettings copyWith({
    SkynetThemePreset? themePreset,
    bool? operatorMode,
    bool? showCompanionMascot,
    RoutingMode? routingMode,
    TunnelDriverMode? tunnelMode,
    bool? autoMutateOnBlock,
    bool? autoFragmentOnDpi,
    String? dohServer,
    int? mixedPort,
    int? clashApiPort,
    bool? enableStrictKillSwitch,
  }) {
    return AppSettings(
      themePreset: themePreset ?? this.themePreset,
      operatorMode: operatorMode ?? this.operatorMode,
      showCompanionMascot: showCompanionMascot ?? this.showCompanionMascot,
      routingMode: routingMode ?? this.routingMode,
      tunnelMode: tunnelMode ?? this.tunnelMode,
      autoMutateOnBlock: autoMutateOnBlock ?? this.autoMutateOnBlock,
      autoFragmentOnDpi: autoFragmentOnDpi ?? this.autoFragmentOnDpi,
      dohServer: dohServer ?? this.dohServer,
      mixedPort: mixedPort ?? this.mixedPort,
      clashApiPort: clashApiPort ?? this.clashApiPort,
      enableStrictKillSwitch:
          enableStrictKillSwitch ?? this.enableStrictKillSwitch,
    );
  }

  Map<String, dynamic> toJson() => {
        'themePreset': themePreset.name,
        'operatorMode': operatorMode,
        'showCompanionMascot': showCompanionMascot,
        'routingMode': routingMode.name,
        'tunnelMode': tunnelMode.name,
        'autoMutateOnBlock': autoMutateOnBlock,
        'autoFragmentOnDpi': autoFragmentOnDpi,
        'dohServer': dohServer,
        'mixedPort': mixedPort,
        'clashApiPort': clashApiPort,
        'enableStrictKillSwitch': enableStrictKillSwitch,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      themePreset: SkynetThemePreset.values.firstWhere(
        (e) => e.name == json['themePreset'],
        orElse: () => SkynetThemePreset.matrixGhost,
      ),
      operatorMode: json['operatorMode'] as bool? ?? false,
      showCompanionMascot: json['showCompanionMascot'] as bool? ?? true,
      routingMode: RoutingMode.values.firstWhere(
        (e) => e.name == json['routingMode'],
        orElse: () => RoutingMode.bypassLan,
      ),
      tunnelMode: TunnelDriverMode.values.firstWhere(
        (e) => e.name == json['tunnelMode'],
        orElse: () => TunnelDriverMode.systemProxy,
      ),
      autoMutateOnBlock: json['autoMutateOnBlock'] as bool? ?? true,
      autoFragmentOnDpi: json['autoFragmentOnDpi'] as bool? ?? true,
      dohServer: json['dohServer'] as String? ?? 'https://1.1.1.1/dns-query',
      mixedPort: (json['mixedPort'] as num?)?.toInt() ?? 10808,
      clashApiPort: (json['clashApiPort'] as num?)?.toInt() ?? 19090,
      enableStrictKillSwitch: json['enableStrictKillSwitch'] as bool? ?? false,
    );
  }
}
