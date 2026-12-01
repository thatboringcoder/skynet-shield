import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:skynet_shield/core/engine/singbox_config_builder.dart';
import 'package:skynet_shield/core/models/connection_state.dart';
import 'package:skynet_shield/core/models/diagnostic_error.dart';
import 'package:skynet_shield/core/models/vpn_profile.dart';
import 'package:skynet_shield/core/parsers/error_analyzer.dart';
import 'package:skynet_shield/core/parsers/uri_parser.dart';
import 'package:skynet_shield/main.dart';

void main() {
  group('UriParser — Multi-Protocol & Adaptive Bundles', () {
    test('parses VLESS REALITY URI and auto-synthesizes anti-DPI fallbacks', () {
      const uri =
          'vless://d342d11e-d424-4583-b36e-524ab1f0afa4@203.0.113.10:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.microsoft.com&fp=chrome&pbk=TEST_PBK&sid=a1b2c3d4&type=tcp#Campus-Stealth';
      final profiles = UriParser.parseInput(uri);

      expect(profiles, hasLength(1));
      final p = profiles.first;
      expect(p.name, 'Campus-Stealth');
      // Primary + 2 synthesized TLS-fragment fallbacks
      expect(p.strategies.length, 3);
      expect(p.strategies.first.reality, isTrue);
      expect(p.strategies.first.flow, 'xtls-rprx-vision');
      expect(p.strategies.first.publicKey, 'TEST_PBK');
      expect(p.strategies[1].tlsFragment, isTrue);
      expect(p.strategies[2].fingerprint, 'randomized');
    });

    test('parses Hysteria2 Salamander URI accurately', () {
      const uri =
          'hy2://supersecret@198.51.100.5:443?obfs=salamander&obfs-password=obfs123&sni=www.microsoft.com&insecure=1#Turbo-QUIC';
      final profiles = UriParser.parseInput(uri);
      expect(profiles, hasLength(1));
      final s = profiles.first.activeStrategy;
      expect(s.protocol, VpnProtocol.hysteria2);
      expect(s.isUdp, isTrue);
      expect(s.obfs, 'salamander');
      expect(s.obfsPassword, 'obfs123');
      expect(s.password, 'supersecret');
    });

    test('builds and round-trips skynet:// Adaptive Bundle URI', () {
      final cfProfile = UriParser.buildCloudflareWorkerProfile(
        workerDomain: 'my-edge.workers.dev',
        userUuid: 'd342d11e-d424-4583-b36e-524ab1f0afa4',
      );
      expect(cfProfile.strategies.length, 5);
      final exported = cfProfile.toSkynetUri();
      expect(exported.startsWith('skynet://'), isTrue);

      final reimported = UriParser.parseInput(exported);
      expect(reimported, hasLength(1));
      expect(reimported.first.strategies.length, 5);
      expect(reimported.first.strategies[2].tlsFragment, isTrue);
    });
  });

  group('SingboxConfigBuilder — Stealth & Zero-Leak Hardening', () {
    test('generates hardened zero-plaintext-DNS config with uTLS & TLS fragment', () {
      final profile = UriParser.buildCloudflareWorkerProfile(
        workerDomain: 'edge.example.workers.dev',
        userUuid: 'd342d11e-d424-4583-b36e-524ab1f0afa4',
      );
      final mutated = profile.copyWith(
        forceTlsFragment: true,
        overrideFingerprint: 'firefox',
      );
      final cfg = SingboxConfigBuilder.buildConfig(
        strategy: mutated.activeStrategy,
        settings: const AppSettings(enableStrictKillSwitch: true),
        isAndroid: false,
      );

      final jsonStr = jsonEncode(cfg);
      // Encrypted DoH & DoT bootstrap — never plaintext UDP 53
      expect(jsonStr, contains('"type":"https"'));
      expect(jsonStr, contains('"type":"tls"'));
      expect(jsonStr, contains('"action":"hijack-dns"'));
      // Native TLS TCP + record fragmentation + Firefox uTLS spoofing
      expect(jsonStr, contains('"fragment":true'));
      expect(jsonStr, contains('"record_fragment":true'));
      expect(jsonStr, contains('"fingerprint":"firefox"'));
      // Strict STUN/WebRTC leak guard using modern rule action
      expect(jsonStr, contains('"protocol":"stun","action":"reject"'));
    });
  });

  group('ErrorAnalyzer — User-Friendly Exact Diagnostics', () {
    test('identifies campus DPI TCP RST and recommends TLS Fragmentation', () {
      final err = ErrorAnalyzer.analyze(
        'read tcp 10.12.1.5:54120->104.16.132.229:443: read: connection reset by peer',
      );
      expect(err.code, SkynetErrorCode.dpiReset);
      expect(err.technicalCode, 'SKY-DPI-RST');
      expect(err.recommendedFix, SkynetFixAction.enableTlsFragment);
    });

    test('identifies UDP block for Hysteria2 and recommends TCP-only stealth', () {
      const hy2 = VpnStrategy(
        id: '1',
        label: 'HY2',
        protocol: VpnProtocol.hysteria2,
        address: '1.2.3.4',
        port: 443,
        transport: TransportType.quic,
      );
      final err = ErrorAnalyzer.analyze('i/o timeout waiting for QUIC handshake', strategy: hy2);
      expect(err.code, SkynetErrorCode.udpBlocked);
      expect(err.recommendedFix, SkynetFixAction.switchToTcpOnly);
    });

    test('identifies missing sing-box binary and offers 1-click auto-download', () {
      final err = ErrorAnalyzer.analyze('Exception: sing-box binary not found');
      expect(err.code, SkynetErrorCode.coreBinaryMissing);
      expect(err.recommendedFix, SkynetFixAction.downloadCoreBinary);
    });

    test('identifies OS TUN permission failure and recommends Zero-Admin Proxy Mode', () {
      final err = ErrorAnalyzer.analyze('FATAL: tun create failed: operation not permitted');
      expect(err.code, SkynetErrorCode.permissionDenied);
      expect(err.recommendedFix, SkynetFixAction.switchToProxyMode);
    });
  });

  group('SkynetShieldApp Widget Smoke Test', () {
    testWidgets('renders Obsidian Home Dashboard with Shield and navigation', (tester) async {
      await tester.pumpWidget(const SkynetShieldApp());
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('SKYNET SHIELD'), findsOneWidget);
      expect(find.text('Shield'), findsOneWidget);
      expect(find.text('Free Setup'), findsAtLeastNWidgets(1));
      expect(find.text('ENGAGE'), findsOneWidget);
    });
  });
}
