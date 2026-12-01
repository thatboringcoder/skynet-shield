import '../models/diagnostic_error.dart';
import '../models/vpn_profile.dart';

/// Translates cryptic sing-box / TLS / socket / OS errors into crystal-clear,
/// human-friendly [SkynetError] diagnoses with one-tap fixes.
class ErrorAnalyzer {
  static SkynetError analyze(
    String rawMessage, {
    VpnStrategy? strategy,
  }) {
    final lower = rawMessage.toLowerCase();

    // 1. Missing sing-box core binary
    if (lower.contains('sing-box binary not found') ||
        lower.contains('no such file or directory') && lower.contains('sing-box') ||
        lower.contains('cannot find the file specified') && lower.contains('sing-box')) {
      return SkynetError(
        code: SkynetErrorCode.coreBinaryMissing,
        severity: ErrorSeverity.critical,
        title: 'VPN Core Engine Not Installed Yet',
        plainExplanation:
            'Skynet Shield uses the free, open-source sing-box engine under the hood. It is not installed in your app folder yet.',
        technicalCode: 'SKY-CORE-404',
        rootCauseHint: 'sing-box executable missing from local app data directory',
        rawLog: rawMessage,
        recommendedFix: SkynetFixAction.downloadCoreBinary,
        fixButtonLabel: 'Auto-Download Free Core Engine',
        secondaryFix: SkynetFixAction.openSetupWizard,
        secondaryButtonLabel: 'Manual Install Guide',
      );
    }

    // 2. Captive Portal / College Wi-Fi Login Page
    if (lower.contains('captive') ||
        lower.contains('302') && lower.contains('login') ||
        lower.contains('http_redirect')) {
      return SkynetError(
        code: SkynetErrorCode.captivePortal,
        severity: ErrorSeverity.warning,
        title: 'College Wi-Fi Login Page Blocking Internet',
        plainExplanation:
            'Your campus Wi-Fi is intercepting traffic and waiting for you to sign in on its captive portal page before allowing outbound connections.',
        technicalCode: 'SKY-NET-302',
        rootCauseHint: 'Captive portal HTTP intercept detected before tunnel handshake',
        rawLog: rawMessage,
        recommendedFix: SkynetFixAction.openCaptivePortal,
        fixButtonLabel: 'Check / Open Wi-Fi Login',
        secondaryFix: SkynetFixAction.retryConnection,
        secondaryButtonLabel: 'I Signed In — Retry Now',
      );
    }

    // 3. DPI TCP Reset (ECONNRESET / RST after ClientHello)
    if (lower.contains('connection reset by peer') ||
        lower.contains('econnreset') ||
        lower.contains('broken pipe') ||
        lower.contains('wsarecv: an existing connection was forcibly closed') ||
        lower.contains('unexpected eof')) {
      return SkynetError(
        code: SkynetErrorCode.dpiReset,
        severity: ErrorSeverity.blocked,
        title: 'Campus Firewall Reset the Connection (DPI Block)',
        plainExplanation:
            'The network firewall inspected the TLS ClientHello (SNI or fingerprint) and injected a forged TCP Reset packet to kill the tunnel.',
        technicalCode: 'SKY-DPI-RST',
        rootCauseHint:
            'Stateful DPI reset on ${strategy?.sni ?? strategy?.address ?? "target"}:${strategy?.port ?? 443}',
        rawLog: rawMessage,
        recommendedFix: SkynetFixAction.enableTlsFragment,
        fixButtonLabel: 'Enable TLS Fragment & Mutate',
        secondaryFix: SkynetFixAction.mutateStrategy,
        secondaryButtonLabel: 'Switch to Next Strategy',
      );
    }

    // 4. UDP Blocked (Hysteria2 / QUIC failure)
    if ((strategy?.isUdp ?? false) &&
        (lower.contains('timeout') ||
            lower.contains('quic') ||
            lower.contains('no recent network activity') ||
            lower.contains('i/o timeout') ||
            lower.contains('udp'))) {
      return SkynetError(
        code: SkynetErrorCode.udpBlocked,
        severity: ErrorSeverity.blocked,
        title: 'UDP / QUIC Traffic Is Blocked on This Wi-Fi',
        plainExplanation:
            'Strict college firewalls often drop all outbound UDP packets (including Hysteria2/WireGuard). Switching to TCP-443 stealth (REALITY or Cloudflare WS+TLS) bypasses this completely.',
        technicalCode: 'SKY-FW-UDP',
        rootCauseHint: 'Outbound UDP port ${strategy?.port ?? 443} silently dropped by firewall',
        rawLog: rawMessage,
        recommendedFix: SkynetFixAction.switchToTcpOnly,
        fixButtonLabel: 'Switch to TCP-Only Stealth',
        secondaryFix: SkynetFixAction.mutateStrategy,
        secondaryButtonLabel: 'Try Next Strategy',
      );
    }

    // 5. TLS Handshake / Certificate / REALITY mismatch
    if (lower.contains('tls:') ||
        lower.contains('x509:') ||
        lower.contains('handshake') ||
        lower.contains('bad certificate') ||
        lower.contains('reality') ||
        lower.contains('record header')) {
      return SkynetError(
        code: SkynetErrorCode.tlsHandshakeFailed,
        severity: ErrorSeverity.blocked,
        title: 'TLS Camouflage / Handshake Rejected',
        plainExplanation:
            'The encrypted TLS handshake failed. Either the college firewall is performing SSL inspection, your system clock is off, or the server REALITY public key / uTLS fingerprint needs rotation.',
        technicalCode: 'SKY-TLS-ERR',
        rootCauseHint: 'TLS/uTLS handshake rejected during negotiation',
        rawLog: rawMessage,
        recommendedFix: SkynetFixAction.rotateFingerprint,
        fixButtonLabel: 'Rotate uTLS Fingerprint & Retry',
        secondaryFix: SkynetFixAction.mutateStrategy,
        secondaryButtonLabel: 'Switch Transport Strategy',
      );
    }

    // 6. DNS Hijack / Resolution Failure
    if (lower.contains('no such host') ||
        lower.contains('failed host lookup') ||
        lower.contains('dns') && (lower.contains('nxdomain') || lower.contains('servfail') || lower.contains('refused'))) {
      return SkynetError(
        code: SkynetErrorCode.dnsHijacked,
        severity: ErrorSeverity.blocked,
        title: 'Campus DNS Blocked Your Server Domain',
        plainExplanation:
            'Your college Wi-Fi DNS server refused to resolve the VPN domain (DNS poisoning/filtering). Switching to a Clean Cloudflare Edge IP strategy bypasses DNS filtering entirely.',
        technicalCode: 'SKY-DNS-BLK',
        rootCauseHint: 'DNS lookup failed or poisoned for ${strategy?.address ?? "endpoint"}',
        rawLog: rawMessage,
        recommendedFix: SkynetFixAction.mutateStrategy,
        fixButtonLabel: 'Switch to Clean IP Strategy',
        secondaryFix: SkynetFixAction.runDiagnostics,
        secondaryButtonLabel: 'Run Full Wi-Fi Probe',
      );
    }

    // 7. TUN / Admin / VPN Permission Error
    if (lower.contains('operation not permitted') ||
        lower.contains('permission denied') ||
        lower.contains('access is denied') ||
        lower.contains('tun') && lower.contains('create') ||
        lower.contains('vpn_permission_denied')) {
      return SkynetError(
        code: SkynetErrorCode.permissionDenied,
        severity: ErrorSeverity.warning,
        title: 'System Tunnel Permission Needed',
        plainExplanation:
            'Full-device TUN mode requires Administrator/Root privileges on Desktop or VPN consent on Android. You can instantly switch to Zero-Admin System Proxy Mode instead — no password needed!',
        technicalCode: 'SKY-OS-PERM',
        rootCauseHint: 'OS rejected virtual TUN adapter creation without elevated privileges',
        rawLog: rawMessage,
        recommendedFix: SkynetFixAction.switchToProxyMode,
        fixButtonLabel: 'Use Zero-Admin Proxy Mode',
        secondaryFix: SkynetFixAction.retryConnection,
        secondaryButtonLabel: 'Retry After Granting Permission',
      );
    }

    // 8. Port Blocked / Connection Refused
    if (lower.contains('connection refused') ||
        lower.contains('econnrefused') ||
        lower.contains('network is unreachable') ||
        lower.contains('host is unreachable')) {
      return SkynetError(
        code: SkynetErrorCode.portBlocked,
        severity: ErrorSeverity.blocked,
        title: 'Port ${strategy?.port ?? 443} Blocked or Server Offline',
        plainExplanation:
            'The connection to ${strategy?.address ?? "the server"}:${strategy?.port ?? 443} was actively refused or unreachable. The firewall may be blocking that IP/port, or your server service is stopped.',
        technicalCode: 'SKY-PORT-REF',
        rootCauseHint: 'TCP/IP route refused on port ${strategy?.port ?? 443}',
        rawLog: rawMessage,
        recommendedFix: SkynetFixAction.mutateStrategy,
        fixButtonLabel: 'Switch Port & Route',
        secondaryFix: SkynetFixAction.runDiagnostics,
        secondaryButtonLabel: 'Probe Campus Firewall',
      );
    }

    // 9. Authentication / Invalid UUID / Password
    if (lower.contains('unauthorized') ||
        lower.contains('invalid user') ||
        lower.contains('uuid') && lower.contains('invalid') ||
        lower.contains('authentication failed')) {
      return SkynetError(
        code: SkynetErrorCode.authFailed,
        severity: ErrorSeverity.critical,
        title: 'Server Rejected Your Credentials (UUID / Password)',
        plainExplanation:
            'You reached the server successfully, but your UUID or Hysteria2 password did not match what the server expects. Re-copy your skynet:// bundle from your Worker or VPS.',
        technicalCode: 'SKY-AUTH-401',
        rootCauseHint: 'UUID/password mismatch with remote server configuration',
        rawLog: rawMessage,
        recommendedFix: SkynetFixAction.openSetupWizard,
        fixButtonLabel: 'Open Free Setup Wizard',
        secondaryFix: SkynetFixAction.mutateStrategy,
        secondaryButtonLabel: 'Try Another Strategy',
      );
    }

    // 10. Connection Timeout (Stealth Drop / Blackhole)
    if (lower.contains('timeout') || lower.contains('timed out') || lower.contains('deadline exceeded')) {
      return SkynetError(
        code: SkynetErrorCode.timeout,
        severity: ErrorSeverity.blocked,
        title: 'Connection Timed Out (Silent Firewall Drop)',
        plainExplanation:
            'The college firewall silently dropped packets to ${strategy?.address ?? "your node"}:${strategy?.port ?? 443} without sending an error. Mutating to an alternate Cloudflare port (8443/2053) or enabling TLS fragmentation usually punches right through.',
        technicalCode: 'SKY-NET-TMO',
        rootCauseHint: 'No response within timeout window — likely IP/port blackhole',
        rawLog: rawMessage,
        recommendedFix: SkynetFixAction.mutateStrategy,
        fixButtonLabel: 'Auto-Mutate to Next Route',
        secondaryFix: SkynetFixAction.enableTlsFragment,
        secondaryButtonLabel: 'Enable TLS Fragmentation',
      );
    }

    // Fallback: Clear generic error with exact raw text preserved
    return SkynetError(
      code: SkynetErrorCode.unknown,
      severity: ErrorSeverity.warning,
      title: 'Connection Interrupted',
      plainExplanation:
          'Skynet Shield encountered an unexpected transport error while establishing the encrypted tunnel. Expand the raw diagnostic log below for exact details or tap Mutate Route to try a different protocol.',
      technicalCode: 'SKY-GEN-ERR',
      rootCauseHint: 'Unclassified engine or socket error',
      rawLog: rawMessage,
      recommendedFix: SkynetFixAction.mutateStrategy,
      fixButtonLabel: 'Mutate Route & Reconnect',
      secondaryFix: SkynetFixAction.runDiagnostics,
      secondaryButtonLabel: 'Run Campus Wi-Fi Probe',
    );
  }
}
