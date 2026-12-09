// ============================================================================
// BloodNorms | advisory_notice_card.dart
// Voluntary & Free Healthcare Advisory Notice + The BloodNorms Pledge Dialog
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';

class AdvisoryNoticeCard extends StatelessWidget {
  const AdvisoryNoticeCard({super.key});

  @override
  Widget build(BuildContext context) {
    return RapidoTapBounce(
      scaleDown: 0.985,
      onTap: () => _showTrustModal(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: BrandColors.background,
          borderRadius: BorderRadius.circular(BrandColors.radiusCard),
          border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
          boxShadow: BrandColors.shadowSubtle,
        ),
        child: Row(
          children: [
            const RapidoIconBadge(
              icon: Iconsax.shield_tick5,
              iconColor: BrandColors.primaryAction,
              bgColor: BrandColors.primaryTint,
              size: 34,
              iconSize: 17,
              radius: 10,
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'BloodNorms is ',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 12.5,
                        color: BrandColors.textSecondary,
                      ),
                    ),
                    TextSpan(
                      text: '100% voluntary & free',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: BrandColors.brandInk,
                      ),
                    ),
                    TextSpan(
                      text: '. Never pay any agent.',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 12.5,
                        color: BrandColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                color: BrandColors.surfaceSoft,
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(
                  Iconsax.arrow_right_3,
                  color: BrandColors.brandInk,
                  size: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTrustModal(BuildContext context) {
    showIosBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const RapidoIconBadge(
                icon: Iconsax.shield_tick5,
                iconColor: BrandColors.statusError,
                bgColor: BrandColors.statusErrorTint,
                size: 40,
                iconSize: 20,
                radius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'The BloodNorms Pledge',
                  style: BrandTypography.title2(color: BrandColors.brandInk),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            '• 100% Free & Voluntary: Blood donation in India is governed by the Drugs and Cosmetics Act. Selling or buying blood is illegal.\n\n'
            '• Verified Honest Stock: Blood banks report honest units directly.\n\n'
            '• Contact Shielding: Your number is shared only when a donor accepts your emergency request.',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 13.5,
              color: BrandColors.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 22),
          AppPillButton(
            label: 'I Understand',
            variant: AppPillButtonVariant.primary,
            isFullWidth: true,
            height: 48,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }
}
