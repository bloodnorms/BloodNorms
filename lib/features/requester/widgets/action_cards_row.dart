// ============================================================================
// BloodNorms | action_cards_row.dart
// Side-by-side cards: "Become a Donor" & "Find Blood Camps"
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../donor/services/donor_auth_service.dart';

class ActionCardsRow extends StatelessWidget {
  const ActionCardsRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Left Card: Donor Portal / Become a Donor
        Expanded(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(BrandColors.radiusCard),
              onTap: () async {
                final isAuthed = await DonorAuthService.isAuthenticated();
                if (!context.mounted) return;
                if (isAuthed) {
                  context.push('/donor');
                } else {
                  context.push('/donor/login');
                }
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: BrandColors.background,
                  borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                  border: Border.all(
                    color: BrandColors.borderSubtle,
                    width: 1.0,
                  ),
                  boxShadow: BrandColors.shadowSubtle,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: BrandColors.primaryTint,
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusPill,
                        ),
                        border: Border.all(
                          color: BrandColors.primaryBorderTint,
                        ),
                      ),
                      child: const Icon(
                        Iconsax.heart,
                        color: BrandColors.primaryAction,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Donor\nPortal',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: BrandColors.textPrimary,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Sign in with OTP or register',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 11.5,
                        color: BrandColors.textSecondary,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Right Card: Find Blood Camps
        Expanded(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(BrandColors.radiusCard),
              onTap: () => context.push('/donor/camps'),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: BrandColors.background,
                  borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                  border: Border.all(
                    color: BrandColors.borderSubtle,
                    width: 1.0,
                  ),
                  boxShadow: BrandColors.shadowSubtle,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: BrandColors.iosBlueTint,
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusPill,
                        ),
                        border: Border.all(
                          color: BrandColors.iosBlue.withValues(alpha: 0.2),
                        ),
                      ),
                      child: const Icon(
                        Iconsax.location,
                        color: BrandColors.iosBlue,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Find Blood\nCamps',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: BrandColors.textPrimary,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Upcoming drives near you',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 11.5,
                        color: BrandColors.textSecondary,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
