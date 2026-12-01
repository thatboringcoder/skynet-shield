import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/models/diagnostic_error.dart';
import '../../../core/theme/app_theme.dart';

/// Displays an exact, user-friendly plain-English error diagnosis with root
/// cause badge, 1-tap automated fix button, and expandable raw technical log.
class ErrorDiagnosisSheet extends StatefulWidget {
  final SkynetError error;
  final void Function(SkynetFixAction action) onExecuteFix;

  const ErrorDiagnosisSheet({
    super.key,
    required this.error,
    required this.onExecuteFix,
  });

  @override
  State<ErrorDiagnosisSheet> createState() => _ErrorDiagnosisSheetState();
}

class _ErrorDiagnosisSheetState extends State<ErrorDiagnosisSheet> {
  bool _showRawLog = false;

  Color get _severityColor {
    switch (widget.error.severity) {
      case ErrorSeverity.warning:
        return SkynetTheme.amber;
      case ErrorSeverity.blocked:
      case ErrorSeverity.critical:
        return SkynetTheme.crimson;
    }
  }

  @override
  Widget build(BuildContext context) {
    final err = widget.error;
    final color = _severityColor;

    return Container(
      decoration: BoxDecoration(
        color: SkynetTheme.bgSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: SkynetTheme.borderGlow)),
      ),
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: SkynetTheme.borderGlow,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: color.withValues(alpha: 0.4)),
                    ),
                    child: Icon(Icons.shield_outlined, color: color, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            err.technicalCode,
                            style: SkynetTheme.mono(
                              size: 11,
                              weight: FontWeight.w700,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          err.title,
                          style: SkynetTheme.display(
                            size: 18,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                err.plainExplanation,
                style: SkynetTheme.display(
                  size: 14.5,
                  weight: FontWeight.w400,
                  color: SkynetTheme.textPrimary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SkynetTheme.bgCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: SkynetTheme.borderSubtle),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.biotech_rounded,
                      size: 18,
                      color: SkynetTheme.cyan,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'WHAT HAPPENED BEHIND THE SCENES',
                            style: SkynetTheme.mono(
                              size: 10,
                              weight: FontWeight.w700,
                              color: SkynetTheme.cyan,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            err.rootCauseHint,
                            style: SkynetTheme.mono(
                              size: 12.5,
                              color: SkynetTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onExecuteFix(err.recommendedFix);
                  },
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 19),
                  label: Text(err.fixButtonLabel),
                ),
              ),
              if (err.secondaryFix != null &&
                  err.secondaryButtonLabel != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onExecuteFix(err.secondaryFix!);
                    },
                    child: Text(err.secondaryButtonLabel!),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _showRawLog = !_showRawLog),
                    icon: Icon(
                      _showRawLog
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.terminal_rounded,
                      size: 17,
                      color: SkynetTheme.textSecondary,
                    ),
                    label: Text(
                      _showRawLog ? 'Hide Nerd Details' : 'Details for Nerds',
                      style: SkynetTheme.display(
                        size: 13,
                        color: SkynetTheme.textSecondary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: err.toDiagnosticReport()),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Copied report — send it to your host if you need a hand!',
                          ),
                        ),
                      );
                    },
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 15,
                      color: SkynetTheme.cyan,
                    ),
                    label: Text(
                      'Copy for Host',
                      style: SkynetTheme.display(
                        size: 13,
                        color: SkynetTheme.cyan,
                      ),
                    ),
                  ),
                ],
              ),
              AnimatedCrossFade(
                duration: const Duration(milliseconds: 220),
                crossFadeState: _showRawLog
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                firstChild: const SizedBox.shrink(),
                secondChild: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SkynetTheme.bgVoid,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SkynetTheme.borderSubtle),
                  ),
                  child: SelectableText(
                    err.rawLog,
                    style: SkynetTheme.mono(
                      size: 11.5,
                      color: SkynetTheme.emerald,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
