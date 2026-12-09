// ============================================================================
// BloodNorms | voice_safety_view.dart
// Modern Minimal Daily AI Voice Safety Quota & Minutes Gauge View
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/progress_meter.dart';
import '../services/admin_telemetry_service.dart';

class VoiceSafetyView extends StatefulWidget {
  const VoiceSafetyView({super.key});

  @override
  State<VoiceSafetyView> createState() => _VoiceSafetyViewState();
}

class _VoiceSafetyViewState extends State<VoiceSafetyView> {
  late Future<List<Map<String, dynamic>>> _safetyFuture;

  @override
  void initState() {
    super.initState();
    _safetyFuture = Future.wait([
      AdminTelemetryService().getTelemetryMetrics(),
      AdminTelemetryService().getAIVoiceConfig(),
    ]);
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Daily voice minutes safety gauge',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: BrandColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Live telemetry tracking and automatic circuit breaker for telephony voice calls',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 13,
              color: BrandColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _safetyFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CupertinoActivityIndicator()),
                );
              }
              if (snapshot.hasError ||
                  snapshot.data == null ||
                  snapshot.data!.length < 2) {
                return const Text(
                  'Unable to load live voice safety telemetry.',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 13,
                    color: BrandColors.textSecondary,
                  ),
                );
              }
              final metrics = snapshot.data![0];
              final config = snapshot.data![1];
              final used =
                  (metrics['voice_minutes_used'] as num?)?.toInt() ?? 0;
              final cap = (config['daily_minutes_cap'] as num?)?.toInt() ?? 60;
              final safeCap = cap > 0 ? cap : 60;
              final ratio = (used / safeCap).clamp(0.0, 1.0);

              return Row(
                children: [
                  ProgressMeter(
                    value: ratio,
                    color: ratio >= 0.85
                        ? BrandColors.primaryAction
                        : BrandColors.accent,
                    centerText: '${used}m',
                    subText: 'used',
                    size: 84,
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$used of $safeCap daily safety minutes used',
                          style: const TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: BrandColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'System automatically fails over to keypad telephony IVR if the daily threshold is exceeded.',
                          style: TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 12,
                            color: BrandColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
