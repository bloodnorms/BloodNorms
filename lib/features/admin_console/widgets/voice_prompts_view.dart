// ============================================================================
// BloodNorms | voice_prompts_view.dart
// Modern Minimal Clinical AI Voice Triage Prompts & Guardrails View
// ============================================================================

import 'package:flutter/cupertino.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../services/admin_telemetry_service.dart';

class VoicePromptsView extends StatefulWidget {
  const VoicePromptsView({super.key});

  @override
  State<VoicePromptsView> createState() => _VoicePromptsViewState();
}

class _VoicePromptsViewState extends State<VoicePromptsView> {
  late Future<Map<String, dynamic>> _configFuture;

  @override
  void initState() {
    super.initState();
    _configFuture = AdminTelemetryService().getAIVoiceConfig();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _configFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CupertinoActivityIndicator()),
            );
          }

          final cfg = snapshot.data ?? const <String, dynamic>{};
          final persona = (cfg['persona'] ?? 'Clinical Coordinator').toString();
          final temp = ((cfg['temperature'] as num?)?.toDouble() ?? 0.3)
              .toStringAsFixed(2);
          final language = (cfg['language'] ?? 'en-IN / hi-IN / te-IN')
              .toString();
          final prompt =
              (cfg['prompt'] ??
                      'No custom system prompt configured in database.')
                  .toString();
          final guidelines =
              (cfg['guidelines'] ??
                      '1. Zero audio frames and zero speech transcripts stored in database.')
                  .toString();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Prompts and clinical guardrails',
                          style: TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: BrandColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Live voice triage instructions loaded from database settings',
                          style: TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 13,
                            color: BrandColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: BrandColors.accentTint,
                      borderRadius: BorderRadius.circular(
                        BrandColors.radiusPill,
                      ),
                    ),
                    child: Text(
                      '$persona · Temp $temp',
                      style: const TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: BrandColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Languages: $language',
                style: const TextStyle(
                  fontFamily: BrandTypography.fontFamily,
                  fontSize: 12,
                  color: BrandColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: BrandColors.surfaceSoft,
                  borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                  border: Border.all(
                    color: BrandColors.borderSubtle,
                    width: 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'System Prompt',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: BrandColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      prompt,
                      style: const TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 13,
                        color: BrandColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Clinical & Privacy Guardrails',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: BrandColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$guidelines\n• Zero audio frames and zero speech transcripts stored in database.',
                      style: const TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 13,
                        color: BrandColors.textPrimary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
