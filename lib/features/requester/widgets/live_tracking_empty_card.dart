// ============================================================================
// BloodNorms | live_tracking_empty_card.dart
// Empty search state showing active radar broadcasting message to donors
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class LiveTrackingEmptyCard extends StatelessWidget {
  final String bloodGroup;
  final double currentRingKm;
  final String hospitalName;

  const LiveTrackingEmptyCard({
    super.key,
    required this.bloodGroup,
    required this.currentRingKm,
    required this.hospitalName,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
      ),
      child: Column(
        children: [
          const Icon(
            Iconsax.share,
            color: BrandColors.statusError,
            size: 36,
          ),
          const SizedBox(height: 12),
          Text(
            'Broadcasting Alerts to Donors',
            style: BrandTypography.title3(color: BrandColors.textPrimary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Emergency alerts sent to verified $bloodGroup donors within ${currentRingKm.toStringAsFixed(1)} km radius of $hospitalName. Responses will appear here in real time.',
            style: BrandTypography.caption(color: BrandColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
