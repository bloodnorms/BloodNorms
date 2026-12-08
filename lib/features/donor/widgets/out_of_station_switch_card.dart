// ============================================================================
// BloodNorms | out_of_station_switch_card.dart
// Toggle card to temporarily pause localized blood camp invitations while away
// ============================================================================

import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class OutOfStationSwitchCard extends StatelessWidget {
  final bool isAway;
  final ValueChanged<bool> onChanged;

  const OutOfStationSwitchCard({
    super.key,
    required this.isAway,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: BrandColors.surfaceSoft,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Currently Out of Town / Away',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: BrandColors.textPrimary,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Pause localized emergency & camp alerts while traveling',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 11.5,
                    color: BrandColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: isAway,
            activeTrackColor: BrandColors.primaryAction,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
