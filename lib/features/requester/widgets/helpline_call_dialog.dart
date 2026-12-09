// ============================================================================
// BloodNorms | helpline_call_dialog.dart
// Emergency phone call dialog offering National 108 and Verified Blood Desk options
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';

void showHelplineCallDialog(BuildContext context) {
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
              iconColor: BrandColors.statusError,
              bgColor: BrandColors.statusErrorTint,
              size: 42,
              iconSize: 21,
              radius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Emergency Voice Call',
                style: BrandTypography.title2(color: BrandColors.brandInk),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'Select an immediate assistance channel:\n\n'
          '• 108 — National Emergency Ambulance\n'
          '• ${AppConstants.supportPhoneDisplay} — BloodNorms 24/7 Emergency Helpline',
          style: TextStyle(
            fontFamily: BrandTypography.fontFamily,
            fontSize: 13.5,
            color: BrandColors.textSecondary,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: AppPillButton(
                label: 'Call 108',
                icon: Iconsax.call5,
                variant: AppPillButtonVariant.primary,
                height: 48,
                onPressed: () async {
                  Navigator.pop(ctx);
                  final uri = Uri.parse('tel:108');
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppPillButton(
                label: 'Desk Helpline',
                variant: AppPillButtonVariant.secondary,
                height: 48,
                onPressed: () async {
                  Navigator.pop(ctx);
                  final uri = Uri.parse('tel:${AppConstants.supportPhone}');
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  }
                },
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
