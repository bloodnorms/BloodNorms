// ============================================================================
// BloodNorms | live_tracking_contact_dialogs.dart
// Privacy notice and fallback contact dialogs for donor tracking
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';

void showDonorPrivacyNotice(BuildContext context, String name) {
  showIosBottomSheet(
    context: context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const RapidoIconBadge(
              icon: Iconsax.security_safe5,
              iconColor: BrandColors.primaryDark,
              bgColor: BrandColors.primaryTint,
              size: 40,
              iconSize: 20,
              radius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Contact Details',
                style: BrandTypography.title2(color: BrandColors.brandInk),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          '$name has been sent an emergency alert. Their direct phone number will be displayed as soon as they confirm availability.',
          style: BrandTypography.body(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 22),
        AppPillButton(
          text: 'OK',
          variant: AppPillButtonVariant.primary,
          isFullWidth: true,
          height: 48,
          onPressed: () => Navigator.pop(ctx),
        ),
      ],
    ),
  );
}

void showLiveTrackingPhoneFallback(
  BuildContext context,
  String name,
  String phone,
) {
  showIosBottomSheet(
    context: context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const RapidoIconBadge(
              icon: Iconsax.call5,
              iconColor: BrandColors.primaryAction,
              bgColor: BrandColors.primaryTint,
              size: 40,
              iconSize: 20,
              radius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Call $name',
                style: BrandTypography.title2(color: BrandColors.brandInk),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Phone: $phone\n(Direct donor connection per emergency protocol)',
          style: BrandTypography.body(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 22),
        AppPillButton(
          text: 'Close',
          variant: AppPillButtonVariant.primary,
          isFullWidth: true,
          height: 48,
          onPressed: () => Navigator.pop(ctx),
        ),
      ],
    ),
  );
}
