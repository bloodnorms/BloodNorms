// ============================================================================
// BloodNorms | donor_registration_nav_tile.dart
// Interactive navigation tile to update donor registration & health details
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class DonorRegistrationNavTile extends StatelessWidget {
  const DonorRegistrationNavTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(BrandColors.radiusCard),
          onTap: () => context.push('/donor/edit'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: BrandColors.primaryTint,
                    borderRadius: BorderRadius.circular(
                      BrandColors.radiusInput,
                    ),
                    border: Border.all(color: BrandColors.primaryBorderTint),
                  ),
                  child: const Icon(
                    Iconsax.user_add5,
                    color: BrandColors.primaryAction,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Edit Verified Profile',
                        style: BrandTypography.title3(
                          color: BrandColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Verify WhatsApp OTP to update blood group, bio & radius',
                        style: BrandTypography.caption(
                          color: BrandColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Iconsax.arrow_right_3,
                  size: 18,
                  color: BrandColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
