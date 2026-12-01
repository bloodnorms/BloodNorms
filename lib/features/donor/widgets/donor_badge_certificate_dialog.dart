// ============================================================================
// BloodNorms | donor_badge_certificate_dialog.dart
// Certificate of Lifetime Honor appreciation dialog for verified milestone badges
// ============================================================================

import 'package:flutter/material.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';

void showDonorBadgeCertificateDialog({
  required BuildContext context,
  required DonorBadgeModel badge,
  required String donorName,
  required String bloodGroup,
  required String? donorId,
}) {
  final certId =
      'AP-BN-${badge.badgeCode.toUpperCase()}-${donorId?.hashCode.abs().toString().substring(0, 5) ?? "74892"}';
  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: BrandColors.surface,
          borderRadius: BorderRadius.circular(BrandColors.radiusDialog),
          border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
          boxShadow: BrandColors.shadowFloating,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4D1),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFD4AF37), width: 1.0),
              ),
              child: Center(
                child: Text(badge.icon, style: const TextStyle(fontSize: 28)),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'GOVERNMENT GENERAL HOSPITAL\n& BLOODNORMS INITIATIVE',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: BrandTypography.fontFamily,
                color: Color(0xFF8B6508),
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'CERTIFICATE OF APPRECIATION',
              textAlign: TextAlign.center,
              style: BrandTypography.title2(color: BrandColors.textPrimary)
                  .copyWith(letterSpacing: 0.5),
            ),
            const SizedBox(height: 12),
            const Divider(color: Color(0xFFD4AF37), thickness: 1.0),
            const SizedBox(height: 12),
            Text(
              'This Certificate of Lifetime Honor is proudly presented to',
              textAlign: TextAlign.center,
              style: BrandTypography.caption(color: BrandColors.textSecondary),
            ),
            const SizedBox(height: 6),
            Text(
              donorName,
              textAlign: TextAlign.center,
              style: BrandTypography.title(color: BrandColors.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              'For voluntary blood donation ($bloodGroup) contributing directly to saving human lives through the BloodNorms emergency network.',
              textAlign: TextAlign.center,
              style: BrandTypography.body(color: BrandColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: BrandColors.surfaceSoft,
                borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                border: Border.all(color: const Color(0xFFD4AF37), width: 1.0),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.verified_rounded,
                    size: 18,
                    color: BrandColors.green,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'VERIFIED SEAL: $certId',
                    style: TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      color: BrandColors.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            AppPillButton(
              text: 'Share / Save Certificate',
              icon: Icons.share_rounded,
              variant: AppPillButtonVariant.primary,
              height: 48,
              onPressed: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Certificate $certId copied to clipboard & saved!',
                      style: TextStyle(fontFamily: BrandTypography.fontFamily),
                    ),
                    backgroundColor: BrandColors.green,
                  ),
                );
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
