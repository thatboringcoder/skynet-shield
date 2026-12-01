import 'dart:convert';

enum VpnProtocol {
  vless,
  trojan,
  hysteria2,
  vmess,
  shadowsocks,
}

enum TransportType {
  tcp,
  ws,
  grpc,
  httpupgrade,
  quic,
}

/// A single concrete transport strategy inside an adaptive Skynet profile.
/// Multiple strategies allow Skynet Shield to automatically evade strict college
/// firewalls (e.g., failing over from REALITY TCP 443 -> CF CDN WS -> Hysteria2).
class VpnStrategy {
  final String id;
  final String label;
  final VpnProtocol protocol;
  final String address;
  final int port;

  // Authentication
  final String? uuid;
  final String? password;
  final String? method; // Shadowsocks cipher or VMess security
  final String? flow; // e.g. xtls-rprx-vision

  // Transport & Camouflage
  final TransportType transport;
  final String? path;
  final String? hostHeader;
  final String? serviceName; // gRPC
  final bool tls;
  final bool reality;
  final String? sni;
  final String? publicKey; // REALITY pbk
  final String? shortId; // REALITY sid
  final String fingerprint; // uTLS: chrome, firefox, safari, edge, randomized
  final bool insecure;

  // Anti-DPI / Adaptive options
  final bool tlsFragment;
  final String? obfs; // e.g. salamander for Hysteria2
  final String? obfsPassword;
  final int priority;

  // Runtime metrics
  final int? latencyMs;

  const VpnStrategy({
    required this.id,
    required this.label,
    required this.protocol,
    required this.address,
    required this.port,
    this.uuid,
    this.password,
    this.method,
    this.flow,
    this.transport = TransportType.tcp,
    this.path,
    this.hostHeader,
    this.serviceName,
    this.tls = true,
    this.reality = false,
    this.sni,
    this.publicKey,
    this.shortId,
    this.fingerprint = 'chrome',
    this.insecure = false,
    this.tlsFragment = false,
    this.obfs,
    this.obfsPassword,
    this.priority = 1,
    this.latencyMs,
  });

  bool get isUdp => protocol == VpnProtocol.hysteria2 || transport == TransportType.quic;

  String get protocolBadge {
    switch (protocol) {
      case VpnProtocol.vless:
        if (reality) return 'VLESS • REALITY';
        if (transport == TransportType.ws) return 'VLESS • WS+TLS';
        if (transport == TransportType.grpc) return 'VLESS • gRPC';
        return 'VLESS • TLS';
      case VpnProtocol.trojan:
        return transport == TransportType.ws ? 'TROJAN • WS' : 'TROJAN • TLS';
      case VpnProtocol.hysteria2:
        return obfs != null ? 'HYSTERIA2 • OBFS' : 'HYSTERIA2 • QUIC';
      case VpnProtocol.vmess:
        return 'VMESS • ${transport.name.toUpperCase()}';
      case VpnProtocol.shadowsocks:
        return 'SHADOWSOCKS';
    }
  }

  VpnStrategy copyWith({
    String? id,
    String? label,
    VpnProtocol? protocol,
    String? address,
    int? port,
    String? uuid,
    String? password,
    String? method,
    String? flow,
    TransportType? transport,
    String? path,
    String? hostHeader,
    String? serviceName,
    bool? tls,
    bool? reality,
    String? sni,
    String? publicKey,
    String? shortId,
    String? fingerprint,
    bool? insecure,
    bool? tlsFragment,
    String? obfs,
    String? obfsPassword,
    int? priority,
    int? latencyMs,
  }) {
    return VpnStrategy(
      id: id ?? this.id,
      label: label ?? this.label,
      protocol: protocol ?? this.protocol,
      address: address ?? this.address,
      port: port ?? this.port,
      uuid: uuid ?? this.uuid,
      password: password ?? this.password,
      method: method ?? this.method,
      flow: flow ?? this.flow,
      transport: transport ?? this.transport,
      path: path ?? this.path,
      hostHeader: hostHeader ?? this.hostHeader,
      serviceName: serviceName ?? this.serviceName,
      tls: tls ?? this.tls,
      reality: reality ?? this.reality,
      sni: sni ?? this.sni,
      publicKey: publicKey ?? this.publicKey,
      shortId: shortId ?? this.shortId,
      fingerprint: fingerprint ?? this.fingerprint,
      insecure: insecure ?? this.insecure,
      tlsFragment: tlsFragment ?? this.tlsFragment,
      obfs: obfs ?? this.obfs,
      obfsPassword: obfsPassword ?? this.obfsPassword,
      priority: priority ?? this.priority,
      latencyMs: latencyMs ?? this.latencyMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'protocol': protocol.name,
        'address': address,
        'port': port,
        if (uuid != null) 'uuid': uuid,
        if (password != null) 'password': password,
        if (method != null) 'method': method,
        if (flow != null) 'flow': flow,
        'transport': transport.name,
        if (path != null) 'path': path,
        if (hostHeader != null) 'hostHeader': hostHeader,
        if (serviceName != null) 'serviceName': serviceName,
        'tls': tls,
        'reality': reality,
        if (sni != null) 'sni': sni,
        if (publicKey != null) 'publicKey': publicKey,
        if (shortId != null) 'shortId': shortId,
        'fingerprint': fingerprint,
        'insecure': insecure,
        'tlsFragment': tlsFragment,
        if (obfs != null) 'obfs': obfs,
        if (obfsPassword != null) 'obfsPassword': obfsPassword,
        'priority': priority,
        if (latencyMs != null) 'latencyMs': latencyMs,
      };

  factory VpnStrategy.fromJson(Map<String, dynamic> json) {
    final protoStr = (json['protocol'] as String? ?? 'vless').toLowerCase();
    final proto = VpnProtocol.values.firstWhere(
      (p) => p.name == protoStr,
      orElse: () => VpnProtocol.vless,
    );
    final transStr = (json['transport'] as String? ?? 'tcp').toLowerCase();
    final trans = TransportType.values.firstWhere(
      (t) => t.name == transStr,
      orElse: () => TransportType.tcp,
    );
    return VpnStrategy(
      id: json['id'] as String? ?? 'strat-${json['address']}-${json['port']}',
      label: json['label'] as String? ?? '${proto.name.toUpperCase()} :${json['port']}',
      protocol: proto,
      address: json['address'] as String? ?? '',
      port: (json['port'] as num?)?.toInt() ?? 443,
      uuid: json['uuid'] as String?,
      password: json['password'] as String?,
      method: json['method'] as String?,
      flow: json['flow'] as String?,
      transport: trans,
      path: json['path'] as String?,
      hostHeader: json['hostHeader'] as String?,
      serviceName: json['serviceName'] as String?,
      tls: json['tls'] as bool? ?? true,
      reality: json['reality'] as bool? ?? false,
      sni: json['sni'] as String?,
      publicKey: json['publicKey'] as String?,
      shortId: json['shortId'] as String?,
      fingerprint: json['fingerprint'] as String? ?? 'chrome',
      insecure: json['insecure'] as bool? ?? false,
      tlsFragment: json['tlsFragment'] as bool? ?? false,
      obfs: json['obfs'] as String?,
      obfsPassword: json['obfsPassword'] as String?,
      priority: (json['priority'] as num?)?.toInt() ?? 1,
      latencyMs: (json['latencyMs'] as num?)?.toInt(),
    );
  }
}

/// An adaptive server profile (either an imported single URI automatically
/// enriched with mutation fallbacks, or a full `skynet://` multi-protocol bundle).
class VpnProfile {
  final String id;
  final String name;
  final String provider;
  final List<VpnStrategy> strategies;
  final int activeStrategyIndex;
  final String? sourceUri;
  final String? remoteSubscriptionUrl; // Auto-syncs new Clean IPs/ports from the host!
  final DateTime createdAt;

  // User-tunable live anti-block overrides ("Mutation Lab")
  final bool forceTlsFragment;
  final String? overrideFingerprint;
  final String? overrideSni;
  final int? overridePort;
  final bool blockUdpStrategies;

  const VpnProfile({
    required this.id,
    required this.name,
    required this.provider,
    required this.strategies,
    this.activeStrategyIndex = 0,
    this.sourceUri,
    this.remoteSubscriptionUrl,
    required this.createdAt,
    this.forceTlsFragment = false,
    this.overrideFingerprint,
    this.overrideSni,
    this.overridePort,
    this.blockUdpStrategies = false,
  });

  VpnStrategy get activeStrategy {
    final idx = activeStrategyIndex.clamp(0, strategies.length - 1);
    final base = strategies[idx];
    return base.copyWith(
      tlsFragment: forceTlsFragment || base.tlsFragment,
      fingerprint: overrideFingerprint ?? base.fingerprint,
      sni: (overrideSni != null && overrideSni!.trim().isNotEmpty) ? overrideSni!.trim() : base.sni,
      port: overridePort ?? base.port,
    );
  }

  /// Exports this profile as a shareable `skynet://` adaptive bundle URI.
  String toSkynetUri() {
    final payload = {
      'v': 1,
      'name': name,
      'provider': provider,
      'adaptive': true,
      if (remoteSubscriptionUrl != null) 'subUrl': remoteSubscriptionUrl,
      'strategies': strategies.map((s) => s.toJson()).toList(),
    };
    final encoded = base64Url.encode(utf8.encode(jsonEncode(payload))).replaceAll('=', '');
    return 'skynet://$encoded';
  }

  VpnProfile copyWith({
    String? id,
    String? name,
    String? provider,
    List<VpnStrategy>? strategies,
    int? activeStrategyIndex,
    String? sourceUri,
    String? remoteSubscriptionUrl,
    DateTime? createdAt,
    bool? forceTlsFragment,
    String? overrideFingerprint,
    bool clearOverrideFingerprint = false,
    String? overrideSni,
    bool clearOverrideSni = false,
    int? overridePort,
    bool clearOverridePort = false,
    bool? blockUdpStrategies,
  }) {
    return VpnProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      provider: provider ?? this.provider,
      strategies: strategies ?? this.strategies,
      activeStrategyIndex: activeStrategyIndex ?? this.activeStrategyIndex,
      sourceUri: sourceUri ?? this.sourceUri,
      remoteSubscriptionUrl:
          remoteSubscriptionUrl ?? this.remoteSubscriptionUrl,
      createdAt: createdAt ?? this.createdAt,
      forceTlsFragment: forceTlsFragment ?? this.forceTlsFragment,
      overrideFingerprint: clearOverrideFingerprint ? null : (overrideFingerprint ?? this.overrideFingerprint),
      overrideSni: clearOverrideSni ? null : (overrideSni ?? this.overrideSni),
      overridePort: clearOverridePort ? null : (overridePort ?? this.overridePort),
      blockUdpStrategies: blockUdpStrategies ?? this.blockUdpStrategies,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'provider': provider,
        'strategies': strategies.map((s) => s.toJson()).toList(),
        'activeStrategyIndex': activeStrategyIndex,
        if (sourceUri != null) 'sourceUri': sourceUri,
        if (remoteSubscriptionUrl != null)
          'remoteSubscriptionUrl': remoteSubscriptionUrl,
        'createdAt': createdAt.toIso8601String(),
        'forceTlsFragment': forceTlsFragment,
        if (overrideFingerprint != null) 'overrideFingerprint': overrideFingerprint,
        if (overrideSni != null) 'overrideSni': overrideSni,
        if (overridePort != null) 'overridePort': overridePort,
        'blockUdpStrategies': blockUdpStrategies,
      };

  factory VpnProfile.fromJson(Map<String, dynamic> json) {
    final rawStrategies = (json['strategies'] as List<dynamic>? ?? [])
        .map((e) => VpnStrategy.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return VpnProfile(
      id: json['id'] as String? ?? 'profile-default',
      name: json['name'] as String? ?? 'Unnamed Profile',
      provider: json['provider'] as String? ?? 'Custom',
      strategies: rawStrategies,
      activeStrategyIndex: (json['activeStrategyIndex'] as num?)?.toInt() ?? 0,
      sourceUri: json['sourceUri'] as String?,
      remoteSubscriptionUrl: json['remoteSubscriptionUrl'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      forceTlsFragment: json['forceTlsFragment'] as bool? ?? false,
      overrideFingerprint: json['overrideFingerprint'] as String?,
      overrideSni: json['overrideSni'] as String?,
      overridePort: (json['overridePort'] as num?)?.toInt(),
      blockUdpStrategies: json['blockUdpStrategies'] as bool? ?? false,
    );
  }
}
