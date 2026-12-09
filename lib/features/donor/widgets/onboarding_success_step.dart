// ============================================================================
// BloodNorms | onboarding_success_step.dart
// iOS Crimson Celebration Screen with crisp vector icons
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class OnboardingSuccessStep extends StatelessWidget {
  final String? bloodGroup;
  final String? city;
  final int? travelLimitKm;

  const OnboardingSuccessStep({
    super.key,
    this.bloodGroup,
    this.city,
    this.travelLimitKm,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 16),
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: BrandColors.primaryTint,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: BrandColors.primaryBorderTint,
                width: 1.5,
              ),
            ),
            child: const Center(
              child: Icon(
                Iconsax.heart,
                size: 40,
                color: BrandColors.primaryAction,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'YOU ARE ACTIVE!',
            style: BrandTypography.title(color: BrandColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            'Your donor pass has been issued and linked to the regional network. You will be alerted only for genuine emergency needs.',
            textAlign: TextAlign.center,
            style: BrandTypography.body(color: BrandColors.textSecondary),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: BrandColors.background,
              borderRadius: BorderRadius.circular(BrandColors.radiusCard),
              border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
              boxShadow: BrandColors.shadowSubtle,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem(
                  label: 'Blood Group',
                  value: bloodGroup ?? 'Verified',
                  icon: Iconsax.drop,
                ),
                Container(
                  width: 1,
                  height: 36,
                  color: BrandColors.borderSubtle,
                ),
                _buildSummaryItem(
                  label: 'Base City',
                  value: (city != null && city!.trim().isNotEmpty)
                      ? city!
                      : 'Verified',
                  icon: Iconsax.building_4,
                ),
                Container(
                  width: 1,
                  height: 36,
                  color: BrandColors.borderSubtle,
                ),
                _buildSummaryItem(
                  label: 'Radius',
                  value: '${travelLimitKm ?? 10} KM',
                  icon: Iconsax.location,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildFeatureCard(
            icon: Iconsax.notification5,
            title: 'Smart Emergency Radar',
            description:
                'Instant alerts via WhatsApp when nearby hospitals or families require your matching blood group.',
          ),
          const SizedBox(height: 12),
          _buildFeatureCard(
            icon: Iconsax.security_safe5,
            title: 'Privacy-Shield Protected',
            description:
                'Your phone number is strictly private and never shared unless you accept a specific request.',
          ),
          const SizedBox(height: 12),
          _buildFeatureCard(
            icon: Iconsax.award,
            title: 'Lifesaver Milestone Badges',
            description:
                'Earn Bronze Hero, Silver Guardian, and Gold Lifesaver recognition with verified records.',
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 20, color: BrandColors.primaryAction),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrandTypography.metric(
              fontSize: 15,
              color: BrandColors.textPrimary,
            ),
          ),
          Text(
            label,
            style: BrandTypography.caption(
              color: BrandColors.textSecondary,
            ).copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureCard({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: BrandColors.primaryTint,
              borderRadius: BorderRadius.circular(BrandColors.radiusInput),
            ),
            child: Icon(icon, size: 20, color: BrandColors.primaryAction),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: BrandTypography.title3(
                    color: BrandColors.textPrimary,
                  ).copyWith(fontSize: 14),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: BrandTypography.caption(
                    color: BrandColors.textSecondary,
                  ).copyWith(height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
