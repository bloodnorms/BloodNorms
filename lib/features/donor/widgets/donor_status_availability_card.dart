// ============================================================================
// BloodNorms | donor_status_availability_card.dart
// Donor availability toggle card and progress meters
// ============================================================================

import 'package:flutter/material.dart';
import '../../../shared/i18n/app_localizations.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/progress_meter.dart';
import 'donor_pause_sheet.dart';

class DonorStatusAvailabilityCard extends StatelessWidget {
  final bool isAvailable;
  final int? reliabilityScore;
  final ValueChanged<bool> onToggleAvailability;
  final ValueChanged<int>? onPauseWithDuration;
  final String? donorBloodGroup;

  const DonorStatusAvailabilityCard({
    super.key,
    required this.isAvailable,
    this.reliabilityScore,
    required this.onToggleAvailability,
    this.onPauseWithDuration,
    this.donorBloodGroup,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final hasScore = reliabilityScore != null && reliabilityScore! > 0;
    final clampedScore = hasScore ? reliabilityScore!.clamp(0, 100) : 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.t('donor.available'),
                      style: BrandTypography.title(
                        color: BrandColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAvailable
                          ? 'Receiving matching emergency alerts'
                          : 'Alerts paused until you resume',
                      style: BrandTypography.caption(
                        color: BrandColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: isAvailable,
                activeTrackColor: BrandColors.statusSuccess,
                onChanged: (val) {
                  if (!val) {
                    showDonorPauseSheet(
                      context,
                      onToggleAvailability: onToggleAvailability,
                      onPauseWithDuration: onPauseWithDuration,
                      donorBloodGroup: donorBloodGroup,
                    );
                  } else {
                    onToggleAvailability(true);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(
            height: 1,
            thickness: 1,
            color: BrandColors.borderSubtle,
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Column(
                children: [
                  ProgressMeter(
                    value: isAvailable ? 1.0 : 0.25,
                    color: isAvailable
                        ? BrandColors.statusSuccess
                        : BrandColors.statusWarning,
                    centerText: isAvailable ? 'ON' : 'OFF',
                    subText: isAvailable
                        ? loc.t('donor.active')
                        : loc.t('donor.pause'),
                    size: 74,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Radar Status',
                    style: BrandTypography.caption(
                      color: BrandColors.textSecondary,
                    ),
                  ),
                ],
              ),
              Column(
                children: [
                  ProgressMeter(
                    value: hasScore ? clampedScore / 100.0 : 0.0,
                    color: hasScore
                        ? BrandColors.primaryAction
                        : BrandColors.textMuted,
                    centerText: hasScore ? '$clampedScore%' : 'New',
                    subText: 'Reliability',
                    size: 74,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Response Rate',
                    style: BrandTypography.caption(
                      color: BrandColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
