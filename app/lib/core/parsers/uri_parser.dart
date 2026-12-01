import 'dart:convert';
import 'package:uuid/uuid.dart';
import '../models/vpn_profile.dart';

/// Parses `skynet://`, `vless://`, `trojan://`, `hysteria2://`, `hy2://`,
/// `vmess://`, `ss://`, and base64-encoded subscription payloads into
/// adaptive [VpnProfile] objects.
class UriParser {
  static const _uuid = Uuid();

  /// Parses either a single URI or a multi-line / base64 subscription list.
  static List<VpnProfile> parseInput(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Paste a skynet://, vless://, trojan://, hysteria2://, vmess://, or ss:// link.');
    }

    // Check if the entire string is a base64-encoded subscription list
    String expanded = trimmed;
    if (!trimmed.contains('://')) {
      try {
        final decoded = _decodeBase64Flexible(trimmed);
        if (decoded.contains('://')) {
          expanded = decoded;
        }
      } catch (_) {
        // Fall through to normal error handling
      }
    }

    final lines = expanded
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();

    final profiles = <VpnProfile>[];
    final singleStrategies = <VpnStrategy>[];

    for (final line in lines) {
      if (line.startsWith('skynet://')) {
        profiles.add(_parseSkynetBundle(line));
      } else if (line.startsWith('vless://')) {
        singleStrategies.add(_parseVless(line));
      } else if (line.startsWith('trojan://')) {
        singleStrategies.add(_parseTrojan(line));
      } else if (line.startsWith('hysteria2://') || line.startsWith('hy2://')) {
        singleStrategies.add(_parseHysteria2(line));
      } else if (line.startsWith('vmess://')) {
        singleStrategies.add(_parseVmess(line));
      } else if (line.startsWith('ss://')) {
        singleStrategies.add(_parseShadowsocks(line));
      }
    }

    if (singleStrategies.length == 1) {
      final base = singleStrategies.first;
      profiles.add(
        VpnProfile(
          id: _uuid.v4(),
          name: base.label,
          provider: _inferProvider(base),
          strategies: _buildAdaptiveFallbacks(base),
          sourceUri: lines.first,
          createdAt: DateTime.now(),
        ),
      );
    } else if (singleStrategies.length > 1) {
      // Combine imported multi-link subscription into one smart adaptive bundle
      profiles.add(
        VpnProfile(
          id: _uuid.v4(),
          name: 'Adaptive Bundle (${singleStrategies.length} Routes)',
          provider: 'Imported Subscription',
          strategies: singleStrategies,
          sourceUri: lines.first,
          createdAt: DateTime.now(),
        ),
      );
    }

    if (profiles.isEmpty) {
      throw const FormatException(
        'Unrecognized link format. Supported schemes: skynet://, vless://, trojan://, hysteria2://, hy2://, vmess://, ss://',
      );
    }
    return profiles;
  }

  /// Creates an adaptive Cloudflare Worker bundle directly from a worker domain + UUID.
  static VpnProfile buildCloudflareWorkerProfile({
    required String workerDomain,
    required String userUuid,
    String? customName,
  }) {
    final host = workerDomain
        .trim()
        .replaceFirst(RegExp(r'^https?://'), '')
        .split('/')
        .first;
    final cleanUuid = userUuid.trim();
    if (host.isEmpty || !host.contains('.')) {
      throw const FormatException('Enter a valid Cloudflare Worker domain (e.g. my-edge.workers.dev).');
    }
    if (cleanUuid.length < 16) {
      throw const FormatException('Enter a valid UUID v4.');
    }

    final strategies = <VpnStrategy>[
      VpnStrategy(
        id: 'cf-443-chrome',
        label: 'Primary Edge • WS+TLS 443 (Chrome)',
        protocol: VpnProtocol.vless,
        address: host,
        port: 443,
        uuid: cleanUuid,
        transport: TransportType.ws,
        path: '/?ed=2048',
        hostHeader: host,
        sni: host,
        tls: true,
        fingerprint: 'chrome',
        priority: 1,
      ),
      VpnStrategy(
        id: 'cf-8443-firefox',
        label: 'Alt Port • WS+TLS 8443 (Firefox)',
        protocol: VpnProtocol.vless,
        address: host,
        port: 8443,
        uuid: cleanUuid,
        transport: TransportType.ws,
        path: '/?ed=2048',
        hostHeader: host,
        sni: host,
        tls: true,
        fingerprint: 'firefox',
        priority: 2,
      ),
      VpnStrategy(
        id: 'cf-cleanip-frag',
        label: 'Anti-DPI Clean IP • TLS Fragment (Safari)',
        protocol: VpnProtocol.vless,
        address: '104.16.132.229',
        port: 443,
        uuid: cleanUuid,
        transport: TransportType.ws,
        path: '/?ed=2048',
        hostHeader: host,
        sni: host,
        tls: true,
        fingerprint: 'safari',
        tlsFragment: true,
        priority: 3,
      ),
      VpnStrategy(
        id: 'cf-2053-random',
        label: 'Stealth Port 2053 • Randomized uTLS',
        protocol: VpnProtocol.vless,
        address: host,
        port: 2053,
        uuid: cleanUuid,
        transport: TransportType.ws,
        path: '/?ed=2048',
        hostHeader: host,
        sni: host,
        tls: true,
        fingerprint: 'randomized',
        tlsFragment: true,
        priority: 4,
      ),
      VpnStrategy(
        id: 'cf-2083-edge2',
        label: 'Backup Edge IP • Port 2083 + Fragment',
        protocol: VpnProtocol.vless,
        address: '104.17.148.22',
        port: 2083,
        uuid: cleanUuid,
        transport: TransportType.ws,
        path: '/?ed=2048',
        hostHeader: host,
        sni: host,
        tls: true,
        fingerprint: 'chrome',
        tlsFragment: true,
        priority: 5,
      ),
    ];

    return VpnProfile(
      id: _uuid.v4(),
      name: (customName != null && customName.trim().isNotEmpty)
          ? customName.trim()
          : 'CF Edge (${host.split('.').first})',
      provider: 'Cloudflare Workers Free',
      strategies: strategies,
      remoteSubscriptionUrl: 'https://$host/$cleanUuid/bundle',
      createdAt: DateTime.now(),
    );
  }

  /// Automatically enriches any single imported URI with TLS fragmentation and
  /// alternate uTLS fingerprint strategies so the Chameleon Engine can adapt immediately.
  static List<VpnStrategy> _buildAdaptiveFallbacks(VpnStrategy primary) {
    if (primary.isUdp || !primary.tls) {
      return [primary];
    }
    return [
      primary.copyWith(priority: 1),
      primary.copyWith(
        id: '${primary.id}-frag-ff',
        label: '${primary.label} • Anti-DPI Fragment (Firefox)',
        fingerprint: primary.fingerprint == 'firefox' ? 'safari' : 'firefox',
        tlsFragment: true,
        priority: 2,
      ),
      primary.copyWith(
        id: '${primary.id}-frag-rand',
        label: '${primary.label} • Stealth Randomized uTLS',
        fingerprint: 'randomized',
        tlsFragment: true,
        priority: 3,
      ),
    ];
  }

  static VpnProfile _parseSkynetBundle(String raw) {
    final encoded = raw.substring('skynet://'.length).trim();
    final jsonStr = _decodeBase64Flexible(encoded);
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid skynet:// bundle JSON payload.');
    }
    final list = (decoded['strategies'] as List<dynamic>? ?? [])
        .map((e) => VpnStrategy.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (list.isEmpty) {
      throw const FormatException('skynet:// bundle contains zero strategies.');
    }
    return VpnProfile(
      id: _uuid.v4(),
      name: decoded['name'] as String? ?? 'Skynet Adaptive Pass',
      provider: decoded['provider'] as String? ?? 'Hosted Shield',
      strategies: list,
      sourceUri: raw,
      remoteSubscriptionUrl: decoded['subUrl'] as String?,
      createdAt: DateTime.now(),
    );
  }

  static VpnStrategy _parseVless(String raw) {
    final uri = Uri.parse(raw);
    final q = uri.queryParameters;
    final security = (q['security'] ?? 'tls').toLowerCase();
    final typeStr = (q['type'] ?? 'tcp').toLowerCase();
    final transport = _mapTransport(typeStr);
    final label = uri.fragment.isNotEmpty
        ? Uri.decodeComponent(uri.fragment)
        : 'VLESS ${uri.host}:${uri.port == 0 ? 443 : uri.port}';

    return VpnStrategy(
      id: _uuid.v4(),
      label: label,
      protocol: VpnProtocol.vless,
      address: uri.host,
      port: uri.hasPort ? uri.port : 443,
      uuid: Uri.decodeComponent(uri.userInfo),
      flow: q['flow'],
      transport: transport,
      path: q['path'],
      hostHeader: q['host'],
      serviceName: q['serviceName'],
      tls: security == 'tls' || security == 'reality',
      reality: security == 'reality',
      sni: q['sni'] ?? q['host'] ?? uri.host,
      publicKey: q['pbk'],
      shortId: q['sid'],
      fingerprint: (q['fp']?.isNotEmpty ?? false) ? q['fp']! : 'chrome',
      insecure: q['allowInsecure'] == '1' || q['insecure'] == '1',
    );
  }

  static VpnStrategy _parseTrojan(String raw) {
    final uri = Uri.parse(raw);
    final q = uri.queryParameters;
    final transport = _mapTransport((q['type'] ?? 'tcp').toLowerCase());
    final label = uri.fragment.isNotEmpty
        ? Uri.decodeComponent(uri.fragment)
        : 'Trojan ${uri.host}:${uri.hasPort ? uri.port : 443}';

    return VpnStrategy(
      id: _uuid.v4(),
      label: label,
      protocol: VpnProtocol.trojan,
      address: uri.host,
      port: uri.hasPort ? uri.port : 443,
      password: Uri.decodeComponent(uri.userInfo),
      transport: transport,
      path: q['path'],
      hostHeader: q['host'],
      serviceName: q['serviceName'],
      tls: true,
      sni: q['sni'] ?? q['peer'] ?? uri.host,
      fingerprint: (q['fp']?.isNotEmpty ?? false) ? q['fp']! : 'chrome',
      insecure: q['allowInsecure'] == '1' || q['insecure'] == '1',
    );
  }

  static VpnStrategy _parseHysteria2(String raw) {
    final normalized = raw.startsWith('hy2://')
        ? raw.replaceFirst('hy2://', 'hysteria2://')
        : raw;
    final uri = Uri.parse(normalized);
    final q = uri.queryParameters;
    final label = uri.fragment.isNotEmpty
        ? Uri.decodeComponent(uri.fragment)
        : 'Hysteria2 ${uri.host}:${uri.hasPort ? uri.port : 443}';

    return VpnStrategy(
      id: _uuid.v4(),
      label: label,
      protocol: VpnProtocol.hysteria2,
      address: uri.host,
      port: uri.hasPort ? uri.port : 443,
      password: Uri.decodeComponent(uri.userInfo),
      transport: TransportType.quic,
      tls: true,
      sni: q['sni'] ?? uri.host,
      obfs: q['obfs'],
      obfsPassword: q['obfs-password'],
      insecure: q['insecure'] == '1',
    );
  }

  static VpnStrategy _parseVmess(String raw) {
    final encoded = raw.substring('vmess://'.length).trim();
    final jsonMap = jsonDecode(_decodeBase64Flexible(encoded)) as Map<String, dynamic>;
    final net = (jsonMap['net'] as String? ?? 'tcp').toLowerCase();
    final tls = (jsonMap['tls'] as String? ?? '').toLowerCase() == 'tls';
    return VpnStrategy(
      id: _uuid.v4(),
      label: (jsonMap['ps'] as String?)?.isNotEmpty == true
          ? jsonMap['ps'] as String
          : 'VMess ${jsonMap['add']}',
      protocol: VpnProtocol.vmess,
      address: jsonMap['add'] as String? ?? '',
      port: int.tryParse('${jsonMap['port']}') ?? 443,
      uuid: jsonMap['id'] as String? ?? '',
      method: jsonMap['scy'] as String? ?? 'auto',
      transport: _mapTransport(net),
      path: jsonMap['path'] as String?,
      hostHeader: jsonMap['host'] as String?,
      tls: tls,
      sni: (jsonMap['sni'] as String?)?.isNotEmpty == true
          ? jsonMap['sni'] as String
          : (jsonMap['host'] as String?),
      fingerprint: (jsonMap['fp'] as String?)?.isNotEmpty == true
          ? jsonMap['fp'] as String
          : 'chrome',
    );
  }

  static VpnStrategy _parseShadowsocks(String raw) {
    final uri = Uri.parse(raw);
    String method = 'aes-256-gcm';
    String password = '';
    String host = uri.host;
    int port = uri.hasPort ? uri.port : 8388;

    if (uri.userInfo.isNotEmpty) {
      String creds = Uri.decodeComponent(uri.userInfo);
      if (!creds.contains(':')) {
        creds = _decodeBase64Flexible(creds);
      }
      final sep = creds.indexOf(':');
      if (sep > 0) {
        method = creds.substring(0, sep);
        password = creds.substring(sep + 1);
      }
    } else {
      // Legacy ss://base64(method:password@host:port)#name
      final withoutScheme = raw.substring('ss://'.length).split('#').first;
      final decoded = _decodeBase64Flexible(withoutScheme);
      final parsed = Uri.parse('ss://$decoded');
      final sep = parsed.userInfo.indexOf(':');
      if (sep > 0) {
        method = parsed.userInfo.substring(0, sep);
        password = parsed.userInfo.substring(sep + 1);
      }
      host = parsed.host;
      port = parsed.hasPort ? parsed.port : 8388;
    }

    final label = uri.fragment.isNotEmpty
        ? Uri.decodeComponent(uri.fragment)
        : 'Shadowsocks $host:$port';

    return VpnStrategy(
      id: _uuid.v4(),
      label: label,
      protocol: VpnProtocol.shadowsocks,
      address: host,
      port: port,
      method: method,
      password: password,
      transport: TransportType.tcp,
      tls: false,
    );
  }

  static TransportType _mapTransport(String raw) {
    switch (raw) {
      case 'ws':
      case 'websocket':
        return TransportType.ws;
      case 'grpc':
        return TransportType.grpc;
      case 'httpupgrade':
        return TransportType.httpupgrade;
      case 'quic':
        return TransportType.quic;
      default:
        return TransportType.tcp;
    }
  }

  static String _inferProvider(VpnStrategy s) {
    if (s.address.endsWith('.workers.dev') || s.address.endsWith('.pages.dev')) {
      return 'Cloudflare Workers Free';
    }
    if (s.reality) return 'REALITY Stealth Node';
    if (s.protocol == VpnProtocol.hysteria2) return 'Hysteria2 QUIC Node';
    return 'Imported URI';
  }

  static String _decodeBase64Flexible(String input) {
    var normalized = input.trim().replaceAll('-', '+').replaceAll('_', '/');
    while (normalized.length % 4 != 0) {
      normalized += '=';
    }
    return utf8.decode(base64.decode(normalized));
  }
}
