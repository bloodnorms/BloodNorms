// ============================================================================
// BloodNorms | donor_ticket_certificate_dialog.dart
// Certificate of Appreciation modal dialog for verified donor emergency responses
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';

void showTicketCertificateModal({
  required BuildContext context,
  required String donationCode,
  required String hospitalName,
  required BloodGroup bloodGroup,
}) {
  final certId = 'BN-PASS-$donationCode';
  final displayHospital = hospitalName.trim().isNotEmpty ? hospitalName.trim() : 'Partner Blood Centre';
  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: BrandColors.surface,
          borderRadius: BorderRadius.circular(BrandColors.radiusDialog),
          border: Border.all(color: BrandColors.primaryBorderTint, width: 1.5),
          boxShadow: BrandColors.shadowFloating,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: BrandColors.primaryTint,
                shape: BoxShape.circle,
                border: Border.all(color: BrandColors.primaryBorderTint, width: 1.2),
              ),
              child: const Center(
                child: Icon(
                  CupertinoIcons.rosette,
                  size: 28,
                  color: BrandColors.primaryAction,
                ),
              ),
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
              style: BrandTypography.title2(color: BrandColors.textPrimary).copyWith(
                letterSpacing: 0.4,
              ),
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
                  const Icon(CupertinoIcons.checkmark_seal_fill, size: 18, color: BrandColors.statusSuccess),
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
              icon: CupertinoIcons.doc_on_clipboard,
              variant: AppPillButtonVariant.primary,
              height: 48,
              onPressed: () async {
                final text = 'BloodNorms Emergency Pass | Code: $donationCode | Group: ${bloodGroup.label} | Hospital: $displayHospital';
                await Clipboard.setData(ClipboardData(text: text));
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Pass details ($certId) copied to clipboard.',
                        style: const TextStyle(fontFamily: BrandTypography.fontFamily),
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
      ),
    ),
  );
}
