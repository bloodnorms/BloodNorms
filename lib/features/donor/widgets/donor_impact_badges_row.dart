// ============================================================================
// BloodNorms | donor_impact_badges_row.dart
// Donor milestone impact summary badge row driven strictly by DB metrics
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class DonorImpactBadgesRow extends StatelessWidget {
  final int donationsCount;
  final int? reliabilityScore;

  const DonorImpactBadgesRow({
    super.key,
    required this.donationsCount,
    this.reliabilityScore,
  });

  @override
  Widget build(BuildContext context) {
    final milestoneTitle = donationsCount >= 5
        ? 'Gold Hero'
        : (donationsCount >= 1 ? 'Proven Donor' : 'Ready to Save');
    final reliabilityTitle = (reliabilityScore != null && reliabilityScore! > 0)
        ? 'Reliability'
        : 'Verification';
    final reliabilitySub = (reliabilityScore != null && reliabilityScore! > 0)
        ? '$reliabilityScore% score'
        : 'OTP Verified';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your Impact',
          style: BrandTypography.title3(color: BrandColors.textPrimary),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _buildBadge(
              icon: CupertinoIcons.heart_fill,
              title: milestoneTitle,
              subtitle: '$donationsCount Donations',
              color: BrandColors.primaryAction,
              bgColor: BrandColors.primaryTint,
            ),
            const SizedBox(width: 10),
            _buildBadge(
              icon: CupertinoIcons.checkmark_seal_fill,
              title: reliabilityTitle,
              subtitle: reliabilitySub,
              color: BrandColors.iosBlue,
              bgColor: BrandColors.iosBlueTint,
            ),
            const SizedBox(width: 10),
            _buildBadge(
              icon: CupertinoIcons.heart_fill,
              title: 'Lives Helped',
              subtitle: 'Up to ${donationsCount * 3}',
              color: BrandColors.statusSuccess,
              bgColor: BrandColors.statusSuccessTint,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBadge({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required Color bgColor,
  }) {
    return Expanded(
      child: Container(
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
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: bgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: BrandTypography.fieldLabel(color: color).copyWith(fontSize: 12),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: BrandTypography.label(color: BrandColors.textSecondary).copyWith(fontSize: 11),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
