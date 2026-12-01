enum SkynetErrorCode {
  captivePortal,
  dpiReset,
  udpBlocked,
  dnsHijacked,
  tlsHandshakeFailed,
  portBlocked,
  serverUnreachable,
  authFailed,
  coreBinaryMissing,
  permissionDenied,
  tunSetupFailed,
  timeout,
  configInvalid,
  noProfileSelected,
  unknown,
}

enum SkynetFixAction {
  mutateStrategy,
  enableTlsFragment,
  switchToTcpOnly,
  rotateFingerprint,
  openCaptivePortal,
  downloadCoreBinary,
  switchToProxyMode,
  openSetupWizard,
  runDiagnostics,
  retryConnection,
}

enum ErrorSeverity {
  warning,
  blocked,
  critical,
}

/// Structured, plain-English error with exact root cause and a 1-tap fix.
class SkynetError {
  final SkynetErrorCode code;
  final ErrorSeverity severity;
  final String title;
  final String plainExplanation;
  final String technicalCode;
  final String rootCauseHint;
  final String rawLog;
  final SkynetFixAction recommendedFix;
  final String fixButtonLabel;
  final SkynetFixAction? secondaryFix;
  final String? secondaryButtonLabel;
  final DateTime timestamp;

  SkynetError({
    required this.code,
    required this.severity,
    required this.title,
    required this.plainExplanation,
    required this.technicalCode,
    required this.rootCauseHint,
    required this.rawLog,
    required this.recommendedFix,
    required this.fixButtonLabel,
    this.secondaryFix,
    this.secondaryButtonLabel,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  String toDiagnosticReport() {
    return '''
=== SKYNET SHIELD DIAGNOSTIC REPORT ===
Time:       ${timestamp.toIso8601String()}
Error Code: $technicalCode (${code.name})
Title:      $title
Root Cause: $rootCauseHint
Summary:    $plainExplanation
Raw Log:
$rawLog
=======================================
''';
  }
}
