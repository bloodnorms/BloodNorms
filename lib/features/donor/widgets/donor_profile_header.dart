// ============================================================================
// BloodNorms | donor_profile_header.dart
// Donor profile header card, gamification hero stats row, and quick setting tiles
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import 'donor_profile_action_tiles.dart';

class DonorProfileHeader extends StatelessWidget {
  final String name;
  final String phone;
  final String bloodGroup;
  final double weightKg;
  final int donationsCount;
  final String? trustScore;
  final String city;
  final String area;
  final double travelRadiusKm;
  final bool isAway;
  final VoidCallback onOpenLocationSettings;

  const DonorProfileHeader({
    super.key,
    required this.name,
    required this.phone,
    required this.bloodGroup,
    required this.weightKg,
    required this.donationsCount,
    this.trustScore,
    required this.city,
    required this.area,
    required this.travelRadiusKm,
    required this.isAway,
    required this.onOpenLocationSettings,
  });

  Widget _buildStatCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrandTypography.metric(
              fontSize: 16,
              color: BrandColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: BrandColors.textSecondary,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayName = name.trim().isNotEmpty ? name.trim() : 'Verified Donor';
    final displayPhone = phone.trim().isNotEmpty
        ? phone.trim()
        : 'OTP Verified';
    final displayGroup = bloodGroup.trim().isNotEmpty
        ? bloodGroup.trim()
        : '—';
    final weightLabel = weightKg > 0
        ? '${weightKg.toStringAsFixed(0)} kg'
        : 'Weight pending';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Profile Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: BrandColors.background,
            borderRadius: BorderRadius.circular(BrandColors.radiusCard),
            border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
            boxShadow: BrandColors.shadowSubtle,
          ),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: BrandColors.primaryTint,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: BrandColors.primaryBorderTint,
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: Text(
                    displayName[0].toUpperCase(),
                    style: const TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      color: BrandColors.primaryAction,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BrandTypography.title2(
                        color: BrandColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayPhone,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BrandTypography.subhead(
                        color: BrandColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: BrandColors.primaryAction,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusPill,
                            ),
                          ),
                          child: Text(
                            displayGroup,
                            style: const TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Text(
                          weightLabel,
                          style: BrandTypography.caption(
                            color: BrandColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Hero Gamification Stats Row
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                icon: Iconsax.flash_1,
                iconColor: BrandColors.primaryAction,
                iconBg: BrandColors.primaryTint,
                value: '$donationsCount',
                label: 'DONATIONS',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildStatCard(
                icon: Iconsax.shield_tick,
                iconColor: BrandColors.iosBlue,
                iconBg: BrandColors.iosBlueTint,
                value: (trustScore != null && trustScore!.isNotEmpty)
                    ? trustScore!
                    : 'Verified',
                label: 'TRUST',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildStatCard(
                icon: Iconsax.heart,
                iconColor: BrandColors.statusSuccess,
                iconBg: BrandColors.statusSuccessTint,
                value: '${donationsCount * 3}',
                label: 'LIVES',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        DonorProfileActionTiles(
          city: city,
          area: area,
          travelRadiusKm: travelRadiusKm,
          isAway: isAway,
          onOpenLocationSettings: onOpenLocationSettings,
        ),
      ],
    );
  }
}
