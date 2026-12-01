import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:skynet_shield/core/engine/singbox_config_builder.dart';
import 'package:skynet_shield/core/models/connection_state.dart';
import 'package:skynet_shield/core/models/diagnostic_error.dart';
import 'package:skynet_shield/core/models/vpn_profile.dart';
import 'package:skynet_shield/core/parsers/error_analyzer.dart';
import 'package:skynet_shield/core/parsers/uri_parser.dart';
import 'package:skynet_shield/core/theme/app_theme.dart';
import 'package:skynet_shield/main.dart';

void main() {
  group('Theme System — Matrix Ghost Black & Green Default', () {
    test('defaults to Pitch-Black & Electric Green (Matrix Ghost) and switches cleanly', () {
      const settings = AppSettings();
      expect(settings.themePreset, SkynetThemePreset.matrixGhost);
      expect(settings.operatorMode, isFalse); // Simple mode for non-technical friends by default

      SkynetTheme.applyPreset(SkynetThemePreset.matrixGhost);
      expect(SkynetTheme.cyan.toARGB32(), 0xFF00FF88);
      expect(SkynetTheme.bgVoid.toARGB32(), 0xFF030604);

      SkynetTheme.applyPreset(SkynetThemePreset.cyberObsidian);
      expect(SkynetTheme.cyan.toARGB32(), 0xFF00F0FF);

      // Restore default
      SkynetTheme.applyPreset(SkynetThemePreset.matrixGhost);
    });
  });

  group('UriParser — Multi-Protocol & Auto-Sync Friend Passes', () {
    test('parses VLESS REALITY URI and auto-synthesizes anti-DPI fallbacks', () {
      const uri =
          'vless://d342d11e-d424-4583-b36e-524ab1f0afa4@203.0.113.10:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.microsoft.com&fp=chrome&pbk=TEST_PBK&sid=a1b2c3d4&type=tcp#Campus-Stealth';
      final profiles = UriParser.parseInput(uri);

      expect(profiles, hasLength(1));
      final p = profiles.first;
      expect(p.name, 'Campus-Stealth');
      expect(p.strategies.length, 3);
      expect(p.strategies.first.reality, isTrue);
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
    });

    test('round-trips skynet:// Adaptive Pass with embedded auto-sync subUrl', () {
      final cfProfile = UriParser.buildCloudflareWorkerProfile(
        workerDomain: 'my-edge.workers.dev',
        userUuid: 'd342d11e-d424-4583-b36e-524ab1f0afa4',
      );
      expect(cfProfile.strategies.length, 5);
      expect(
        cfProfile.remoteSubscriptionUrl,
        'https://my-edge.workers.dev/d342d11e-d424-4583-b36e-524ab1f0afa4/bundle',
      );

      final exported = cfProfile.toSkynetUri();
      final reimported = UriParser.parseInput(exported);
      expect(reimported, hasLength(1));
      expect(reimported.first.strategies.length, 5);
      expect(
        reimported.first.remoteSubscriptionUrl,
        'https://my-edge.workers.dev/d342d11e-d424-4583-b36e-524ab1f0afa4/bundle',
      );
    });
  });

  group('SingboxConfigBuilder — Stealth & Zero-Leak Hardening', () {
    test('generates hardened zero-plaintext-DNS config with native TLS fragment', () {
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
      expect(jsonStr, contains('"type":"https"'));
      expect(jsonStr, contains('"server":"9.9.9.9"'));
      expect(jsonStr, contains('"type":"local"'));
      expect(jsonStr, contains('"action":"hijack-dns"'));
      expect(jsonStr, contains('"fragment":true'));
      expect(jsonStr, contains('"record_fragment":true'));
      expect(jsonStr, contains('"fingerprint":"firefox"'));
      expect(jsonStr, contains('"protocol":"stun","action":"reject"'));
    });
  });

  group('ErrorAnalyzer — User-Friendly Exact Diagnostics', () {
    test('identifies campus DPI TCP RST and recommends TLS Fragmentation', () {
      final err = ErrorAnalyzer.analyze(
        'read tcp 10.12.1.5:54120->104.16.132.229:443: read: connection reset by peer',
      );
      expect(err.code, SkynetErrorCode.dpiReset);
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
      final err = ErrorAnalyzer.analyze(
        'i/o timeout waiting for QUIC handshake',
        strategy: hy2,
      );
      expect(err.code, SkynetErrorCode.udpBlocked);
      expect(err.recommendedFix, SkynetFixAction.switchToTcpOnly);
    });
  });

  group('SkynetShieldApp Breathable UI & Sketch Animation Test', () {
    testWidgets('renders Black & Green Home with Wi-Fi -> Red Lock -> Device hero and Speed Test', (tester) async {
      await tester.pumpWidget(const SkynetShieldApp());
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Skynet Shield'), findsOneWidget);
      expect(find.text('Campus Wi-Fi'), findsOneWidget);
      expect(find.text('Your Device'), findsOneWidget);
      expect(find.text('Tap lock to connect'), findsOneWidget);
      expect(find.text('Paste Access Pass'), findsOneWidget);
      expect(find.text('Speed Test'), findsOneWidget);
    });
  });
}
