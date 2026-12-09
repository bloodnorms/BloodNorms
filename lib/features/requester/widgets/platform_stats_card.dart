// ============================================================================
// BloodNorms | platform_stats_card.dart
// Live Platform Stats Counter: Real Dynamic Metrics from Supabase
// ============================================================================

import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/rapido_motion.dart';

class PlatformStatsCard extends StatelessWidget {
  final int registeredDonors;
  final int bloodCenters;
  final int campsOrganised;
  final bool isLoading;

  const PlatformStatsCard({
    super.key,
    required this.registeredDonors,
    required this.bloodCenters,
    required this.campsOrganised,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildStatColumn(
              count: '$registeredDonors',
              label: 'Registered Donors',
              isLoading: isLoading,
            ),
          ),
          Container(width: 1, height: 32, color: BrandColors.borderSubtle),
          Expanded(
            child: _buildStatColumn(
              count: '$bloodCenters',
              label: 'Blood Centers',
              isLoading: isLoading,
            ),
          ),
          Container(width: 1, height: 32, color: BrandColors.borderSubtle),
          Expanded(
            child: _buildStatColumn(
              count: '$campsOrganised',
              label: 'Camps Organised',
              isLoading: isLoading,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn({
    required String count,
    required String label,
    required bool isLoading,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: RapidoSkeletonBox(width: 44, height: 22, radius: 6),
            )
          else
            Text(
              count,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BrandTypography.metric(color: BrandColors.brandInk),
            ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 11,
              color: BrandColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
