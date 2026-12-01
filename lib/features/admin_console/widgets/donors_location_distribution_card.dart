// ============================================================================
// BloodNorms | donors_location_distribution_card.dart
// Live donor regional distribution and travel preferences card
// ============================================================================

import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class DonorsLocationDistributionCard extends StatelessWidget {
  final List<Map<String, dynamic>> donorsList;

  const DonorsLocationDistributionCard({
    super.key,
    required this.donorsList,
  });

  @override
  Widget build(BuildContext context) {
    final Map<String, List<double>> cityRadii = {};
    int awayOrRestingCount = 0;

    for (final d in donorsList) {
      final state = d['state']?.toString().toLowerCase() ?? 'active';
      final isAway = d['is_away'] == true || state == 'paused' || state == 'resting';
      if (isAway) {
        awayOrRestingCount++;
      }

      final rawCity = d['city']?.toString().trim() ?? '';
      final city = rawCity.isNotEmpty ? rawCity : 'Unspecified City';
      final radius = (d['travel_radius_km'] as num?)?.toDouble() ?? 15.0;
      cityRadii.putIfAbsent(city, () => []).add(radius);
    }

    final sortedCities = cityRadii.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Donor regional distribution & travel preferences (${donorsList.length} registered)',
            style: const TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: BrandColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          if (sortedCities.isEmpty)
            const Text(
              'No donor location data recorded yet.',
              style: TextStyle(
                fontFamily: BrandTypography.fontFamily,
                fontSize: 13,
                color: BrandColors.textSecondary,
              ),
            )
          else
            ...sortedCities.map((entry) {
              final count = entry.value.length;
              final avgRadius = entry.value.reduce((a, b) => a + b) / count;
              return _buildLocationItem(
                entry.key,
                '$count donor${count == 1 ? '' : 's'} · Average travel radius: ${avgRadius.toStringAsFixed(1)} km',
              );
            }),
          if (awayOrRestingCount > 0)
            _buildLocationItem(
              'Currently out of station / resting',
              '$awayOrRestingCount donor${awayOrRestingCount == 1 ? '' : 's'} (Auto-suppressed from broadcasts)',
              isWarning: true,
            ),
        ],
      ),
    );
  }

  Widget _buildLocationItem(
    String title,
    String subtitle, {
    bool isWarning = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BrandColors.surfaceSoft,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: BrandColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 12,
                    color: BrandColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (isWarning)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: BrandColors.statusWarningTint,
                borderRadius: BorderRadius.circular(BrandColors.radiusPill),
              ),
              child: const Text(
                'Auto-suppressed',
                style: TextStyle(
                  fontFamily: BrandTypography.fontFamily,
                  color: BrandColors.statusWarning,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
