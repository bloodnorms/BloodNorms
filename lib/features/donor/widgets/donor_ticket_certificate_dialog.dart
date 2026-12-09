// ============================================================================
// BloodNorms | donor_ticket_certificate_dialog.dart
// Certificate of Appreciation modal dialog for verified donor emergency responses
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';

void showTicketCertificateModal({
  required BuildContext context,
  required String donationCode,
  required String hospitalName,
  required BloodGroup bloodGroup,
}) {
  final certId = 'BN-PASS-$donationCode';
  final displayHospital = hospitalName.trim().isNotEmpty
      ? hospitalName.trim()
      : 'Partner Blood Centre';
  showIosBottomSheet(
    context: context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const RapidoIconBadge(
          icon: Iconsax.award5,
          iconColor: BrandColors.primaryAction,
          bgColor: BrandColors.primaryTint,
          borderColor: BrandColors.primaryBorderTint,
          size: 58,
          iconSize: 28,
          radius: 18,
        ),
            const SizedBox(height: 12),
            Text(
              displayHospital.toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: BrandTypography.fontFamily,
                color: BrandColors.primaryDark,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'EMERGENCY RESPONSE PASS RECORD',
              textAlign: TextAlign.center,
              style: BrandTypography.title2(
                color: BrandColors.textPrimary,
              ).copyWith(letterSpacing: 0.4),
            ),
            const SizedBox(height: 12),
            const Divider(color: BrandColors.borderSubtle, thickness: 1.0),
            const SizedBox(height: 12),
            Text(
              'Verified response confirmation for:',
              textAlign: TextAlign.center,
              style: BrandTypography.caption(color: BrandColors.textSecondary),
            ),
            const SizedBox(height: 6),
            Text(
              'PASS: $donationCode',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: BrandTypography.fontFamily,
                color: BrandColors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 2.0,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Assigned to emergency request at $displayHospital for blood group ${bloodGroup.label}.',
              textAlign: TextAlign.center,
              style: BrandTypography.body(color: BrandColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: BrandColors.surfaceSoft,
                borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Iconsax.verify5,
                    size: 18,
                    color: BrandColors.statusSuccess,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'PASS ID: $certId',
                      style: const TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        color: BrandColors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            AppPillButton(
              text: 'Copy Pass Details',
              icon: Iconsax.clipboard_text,
              variant: AppPillButtonVariant.primary,
              height: 48,
              onPressed: () async {
                final text =
                    'BloodNorms Emergency Pass | Code: $donationCode | Group: ${bloodGroup.label} | Hospital: $displayHospital';
                await Clipboard.setData(ClipboardData(text: text));
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Pass details ($certId) copied to clipboard.',
                        style: const TextStyle(
                          fontFamily: BrandTypography.fontFamily,
                        ),
                      ),
                      backgroundColor: BrandColors.statusSuccess,
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 8),
            AppPillButton(
              text: 'Close',
              variant: AppPillButtonVariant.secondary,
              height: 44,
              onPressed: () => Navigator.pop(ctx),
            ),
      ],
    ),
  );
}
