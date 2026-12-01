enum ProbeStepStatus {
  idle,
  running,
  passed,
  warning,
  failed,
}

class NetworkProbeStep {
  final String id;
  final String title;
  final String subtitle;
  final ProbeStepStatus status;
  final String detail;
  final int? latencyMs;

  const NetworkProbeStep({
    required this.id,
    required this.title,
    required this.subtitle,
    this.status = ProbeStepStatus.idle,
    this.detail = 'Waiting to probe...',
    this.latencyMs,
  });

  NetworkProbeStep copyWith({
    ProbeStepStatus? status,
    String? detail,
    int? latencyMs,
  }) {
    return NetworkProbeStep(
      id: id,
      title: title,
      subtitle: subtitle,
      status: status ?? this.status,
      detail: detail ?? this.detail,
      latencyMs: latencyMs ?? this.latencyMs,
    );
  }
}

class NetworkProbeReport {
  final List<NetworkProbeStep> steps;
  final bool isRunning;
  final String summaryVerdict;
  final String recommendedMode;
  final bool captivePortalDetected;
  final bool udpBlockedLikely;
  final bool dpiSuspected;
  final DateTime? completedAt;

  const NetworkProbeReport({
    required this.steps,
    this.isRunning = false,
    this.summaryVerdict = 'Run a network probe to inspect college Wi-Fi firewall restrictions.',
    this.recommendedMode = 'Adaptive Auto',
    this.captivePortalDetected = false,
    this.udpBlockedLikely = false,
    this.dpiSuspected = false,
    this.completedAt,
  });

  factory NetworkProbeReport.initial() => const NetworkProbeReport(
        steps: [
          NetworkProbeStep(
            id: 'captive',
            title: 'Captive Portal & Wi-Fi Gate',
            subtitle: 'Checks if college Wi-Fi requires browser login first',
          ),
          NetworkProbeStep(
            id: 'dns',
            title: 'DNS Integrity & DoH Reachability',
            subtitle: 'Detects campus DNS hijacking or NXDOMAIN poisoning',
          ),
          NetworkProbeStep(
            id: 'tcp443',
            title: 'HTTPS / Port 443 & Alt Ports',
            subtitle: 'Tests outbound TCP 443, 8443, and Cloudflare edge access',
          ),
          NetworkProbeStep(
            id: 'tls_dpi',
            title: 'TLS Handshake & DPI RST Sensor',
            subtitle: 'Checks for stateful SNI filtering or TLS resets',
          ),
          NetworkProbeStep(
            id: 'endpoint',
            title: 'Active Server Strategy Reachability',
            subtitle: 'Measures real handshake latency to your selected VPN node',
          ),
        ],
      );
}
