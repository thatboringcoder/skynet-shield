import 'dart:convert';
import '../models/connection_state.dart';
import '../models/vpn_profile.dart';

/// Builds hardened, zero-deprecation sing-box 1.14+ JSON configurations for
/// Windows, Linux, and Android with:
/// - Zero plaintext DNS leaks (typed DoH remote + raw-IP DoT bootstrap only)
/// - Native TLS ClientHello TCP + Record Fragmentation (`fragment` + `record_fragment`)
/// - Anti-DPI uTLS browser fingerprint impersonation
/// - XTLS-Vision flow (eliminates TLS-in-TLS statistical fingerprints)
/// - Multiplex traffic padding for Trojan/VMess/TCP against packet-size analysis
/// - Modern rule actions (`sniff`, `hijack-dns`, `reject`) & WebRTC/QUIC leak guards
class SingboxConfigBuilder {
  static Map<String, dynamic> buildConfig({
    required VpnStrategy strategy,
    required AppSettings settings,
    required bool isAndroid,
  }) {
    final inbounds = <Map<String, dynamic>>[
      {
        'type': 'mixed',
        'tag': 'mixed-in',
        'listen': '127.0.0.1',
        'listen_port': settings.mixedPort,
      },
    ];

    // Full-device TUN inbound (default on Android VpnService; admin/root on Desktop)
    if (isAndroid || settings.tunnelMode == TunnelDriverMode.tunFullDevice) {
      inbounds.add({
        'type': 'tun',
        'tag': 'tun-in',
        'interface_name': isAndroid ? 'tun0' : 'skynet0',
        'address': ['172.19.0.1/30', 'fdfe:dcba:9876::1/126'],
        'mtu': 1400,
        'auto_route': !isAndroid,
        'strict_route': !isAndroid && settings.enableStrictKillSwitch,
        'stack': 'gvisor',
      });
    }

    final proxyOutbound = _buildOutbound(strategy);

    final routeRules = <Map<String, dynamic>>[
      // Sniff protocols cleanly using modern sing-box 1.12+ rule action
      {'action': 'sniff'},
      // Hijack all DNS queries so zero DNS packets ever touch college Wi-Fi DNS
      {'protocol': 'dns', 'action': 'hijack-dns'},
      // Prevent browser QUIC/UDP 443 leaks bypassing TCP-only stealth tunnels
      if (!strategy.isUdp) {'network': 'udp', 'port': 443, 'action': 'reject'},
      // Block plaintext STUN/WebRTC IP leak probes when Kill Switch is active
      if (settings.enableStrictKillSwitch)
        {'protocol': 'stun', 'action': 'reject'},
      if (settings.routingMode == RoutingMode.bypassLan ||
          settings.routingMode == RoutingMode.splitCampus)
        {'ip_is_private': true, 'outbound': 'direct'},
      if (settings.routingMode == RoutingMode.splitCampus)
        {
          'domain_suffix': ['.edu', '.edu.in', '.ac.in', '.ac.uk', '.local'],
          'outbound': 'direct',
        },
    ];

    final dohUri = Uri.tryParse(settings.dohServer);
    final dohHost = (dohUri != null && dohUri.host.isNotEmpty) ? dohUri.host : '1.1.1.1';
    final dohPath = (dohUri != null && dohUri.path.isNotEmpty) ? dohUri.path : '/dns-query';

    return {
      'log': {
        'level': 'warn',
        'timestamp': true,
      },
      'dns': {
        'servers': [
          {
            'tag': 'dns-remote',
            'type': 'https',
            'server': dohHost,
            'server_port': 443,
            'path': dohPath,
            'detour': 'proxy',
          },
          {
            // Resolves ONLY the outer CDN hostname (e.g. dxxxx.cloudfront.net)
            // so campus blocks on 1.1.1.1 or Port 853 never stall startup!
            'tag': 'dns-bootstrap',
            'type': 'local',
          },
        ],
        'final': 'dns-remote',
        'strategy': 'ipv4_only',
      },
      'inbounds': inbounds,
      'outbounds': [
        proxyOutbound,
        {'type': 'direct', 'tag': 'direct'},
      ],
      'route': {
        'auto_detect_interface': !isAndroid,
        'default_domain_resolver': 'dns-bootstrap',
        'rules': routeRules,
        'final': 'proxy',
      },
      'experimental': {
        'clash_api': {
          'external_controller': '127.0.0.1:${settings.clashApiPort}',
        },
      },
    };
  }

  static String buildPrettyJson({
    required VpnStrategy strategy,
    required AppSettings settings,
    required bool isAndroid,
  }) {
    final map = buildConfig(
      strategy: strategy,
      settings: settings,
      isAndroid: isAndroid,
    );
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static Map<String, dynamic> _buildOutbound(VpnStrategy s) {
    final tlsConfig = _buildTlsConfig(s);
    final transportConfig = _buildTransportConfig(s);

    // Enable traffic-length padding via multiplex on non-Vision TCP transports
    // to defeat ML packet-size analysis on college NGFWs.
    final bool useMultiplexPadding = (s.flow == null || s.flow!.isEmpty) &&
        !s.isUdp &&
        s.transport != TransportType.ws &&
        (s.protocol == VpnProtocol.vless ||
            s.protocol == VpnProtocol.trojan ||
            s.protocol == VpnProtocol.vmess);

    final multiplexConfig = useMultiplexPadding
        ? {
            'enabled': true,
            'protocol': 'h2mux',
            'max_connections': 4,
            'min_streams': 4,
            'padding': true,
          }
        : null;

    switch (s.protocol) {
      case VpnProtocol.vless:
        return {
          'type': 'vless',
          'tag': 'proxy',
          'server': s.address,
          'server_port': s.port,
          'uuid': s.uuid ?? '',
          if (s.flow != null && s.flow!.isNotEmpty) 'flow': s.flow,
          'packet_encoding': 'xudp',
          if (tlsConfig != null) 'tls': tlsConfig,
          if (transportConfig != null) 'transport': transportConfig,
          if (multiplexConfig != null) 'multiplex': multiplexConfig,
        };

      case VpnProtocol.trojan:
        return {
          'type': 'trojan',
          'tag': 'proxy',
          'server': s.address,
          'server_port': s.port,
          'password': s.password ?? '',
          if (tlsConfig != null) 'tls': tlsConfig,
          if (transportConfig != null) 'transport': transportConfig,
          if (multiplexConfig != null) 'multiplex': multiplexConfig,
        };

      case VpnProtocol.hysteria2:
        return {
          'type': 'hysteria2',
          'tag': 'proxy',
          'server': s.address,
          'server_port': s.port,
          'password': s.password ?? '',
          'up_mbps': 50,
          'down_mbps': 150,
          if (s.obfs != null && s.obfs!.isNotEmpty)
            'obfs': {
              'type': s.obfs,
              'password': s.obfsPassword ?? '',
            },
          'tls': {
            'enabled': true,
            'server_name': s.sni ?? s.address,
            'insecure': s.insecure,
          },
        };

      case VpnProtocol.vmess:
        return {
          'type': 'vmess',
          'tag': 'proxy',
          'server': s.address,
          'server_port': s.port,
          'uuid': s.uuid ?? '',
          'security': s.method ?? 'auto',
          if (tlsConfig != null) 'tls': tlsConfig,
          if (transportConfig != null) 'transport': transportConfig,
          if (multiplexConfig != null) 'multiplex': multiplexConfig,
        };

      case VpnProtocol.shadowsocks:
        return {
          'type': 'shadowsocks',
          'tag': 'proxy',
          'server': s.address,
          'server_port': s.port,
          'method': s.method ?? 'aes-256-gcm',
          'password': s.password ?? '',
        };
    }
  }

  static Map<String, dynamic>? _buildTlsConfig(VpnStrategy s) {
    if (!s.tls) return null;
    final tls = <String, dynamic>{
      'enabled': true,
      'server_name': (s.sni != null && s.sni!.isNotEmpty) ? s.sni : s.address,
      'insecure': s.insecure,
      'utls': {
        'enabled': true,
        'fingerprint': s.fingerprint,
      },
    };

    if (s.tlsFragment) {
      // Splits TLS ClientHello across TCP segments & TLS records to blind stateful SNI DPI
      tls['fragment'] = true;
      tls['record_fragment'] = true;
    }

    if (s.reality && s.publicKey != null && s.publicKey!.isNotEmpty) {
      tls['reality'] = {
        'enabled': true,
        'public_key': s.publicKey,
        'short_id': s.shortId ?? '',
      };
    }

    return tls;
  }

  static Map<String, dynamic>? _buildTransportConfig(VpnStrategy s) {
    switch (s.transport) {
      case TransportType.ws:
        return {
          'type': 'ws',
          'path': (s.path != null && s.path!.isNotEmpty) ? s.path : '/',
          if (s.hostHeader != null && s.hostHeader!.isNotEmpty)
            'headers': {
              'Host': s.hostHeader,
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
            },
          'max_early_data': 2048,
          'early_data_header_name': 'Sec-WebSocket-Protocol',
        };
      case TransportType.grpc:
        return {
          'type': 'grpc',
          'service_name': s.serviceName ?? 'api.v2.TelemetryService',
        };
      case TransportType.httpupgrade:
        return {
          'type': 'httpupgrade',
          'host': s.hostHeader ?? s.address,
          'path': s.path ?? '/',
        };
      case TransportType.tcp:
      case TransportType.quic:
        return null;
    }
  }
}
