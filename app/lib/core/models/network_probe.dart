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
    this.detail = 'Waiting to scan...',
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
    this.summaryVerdict =
        'Scan your 802.1X campus Wi-Fi to see what the firewall is blocking.',
    this.recommendedMode = 'CloudFront HTTPS 443',
    this.captivePortalDetected = false,
    this.udpBlockedLikely = false,
    this.dpiSuspected = false,
    this.completedAt,
  });

  factory NetworkProbeReport.initial() => const NetworkProbeReport(
        steps: [
          NetworkProbeStep(
            id: 'gateway',
            title: '802.1X Campus Wi-Fi Gateway',
            subtitle: 'Checks if your Wi-Fi ID/password session has active routing',
          ),
          NetworkProbeStep(
            id: 'dns',
            title: 'DNS Filtering Check',
            subtitle: 'Checks if campus DNS poisons domains',
          ),
          NetworkProbeStep(
            id: 'tcp443',
            title: 'AWS CloudFront vs Cloudflare WARP Filter',
            subtitle: 'Tests TCP Port 443 to CloudFront CDN vs Cloudflare IPs',
          ),
          NetworkProbeStep(
            id: 'tls_dpi',
            title: 'TLS Inspection & Root CA Check',
            subtitle: 'Checks if the firewall is intercepting HTTPS certificates',
          ),
          NetworkProbeStep(
            id: 'endpoint',
            title: 'Selected Pass Reachability',
            subtitle: 'Pings your active tunnel route',
          ),
        ],
      );
}
