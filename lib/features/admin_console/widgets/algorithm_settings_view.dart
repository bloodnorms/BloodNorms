// ============================================================================
// BloodNorms | algorithm_settings_view.dart
// Modern Minimal Search Algorithm & Ring Expansion Rules Desk
// ============================================================================

import 'package:flutter/material.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class AlgorithmSettingsView extends StatelessWidget {
  const AlgorithmSettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final cooldownZero =
        AppConstants.maleCoolingMonths == 0 &&
        AppConstants.femaleCoolingMonths == 0 &&
        AppConstants.minHoursBetweenRequests == 0;
    final cooldownLabel = cooldownZero
        ? '0 months / ${AppConstants.minHoursBetweenRequests}h — consecutive emergencies allowed'
        : '${AppConstants.maleCoolingMonths}m (M) / ${AppConstants.femaleCoolingMonths}m (F)';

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
            'Search algorithm parameters',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: BrandColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Emergency concentric ring expansion rules and telephony gates',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 13,
              color: BrandColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          _buildParamTile(
            'Wave 1 Initial Radius',
            '1.5 km (nearby verified donors)',
          ),
          _buildParamTile('Wave 2 Expansion', '+2.0 km (Total 3.5 km ring)'),
          _buildParamTile('Wave 3 Expansion', '+2.0 km (Total 5.5 km ring)'),
          _buildParamTile('Max Geofence Cap', '15.0 km maximum search radius'),
          _buildParamTile(
            'Telephony Outbound Gates',
            'Gates enforced at 70 km, 90 km, 100 km',
          ),
          _buildParamTile('Donor Cooldown Period', cooldownLabel),
        ],
      ),
    );
  }

  Widget _buildParamTile(String title, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: BrandColors.surfaceSoft,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: BrandTypography.fontFamily,
                fontWeight: FontWeight.w500,
                fontSize: 13,
                color: BrandColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontFamily: BrandTypography.fontFamily,
                fontSize: 12,
                color: BrandColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
