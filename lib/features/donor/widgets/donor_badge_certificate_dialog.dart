// ============================================================================
// BloodNorms | donor_badge_certificate_dialog.dart
// Certificate of Lifetime Honor appreciation dialog for verified milestone badges
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final rawId = (donorId ?? '').trim();
  final suffix = rawId.isNotEmpty
      ? rawId.replaceAll('-', '').padRight(6, '0').substring(0, 6).toUpperCase()
      : 'UNLINKED';
  final certId = 'BN-${badge.badgeCode.toUpperCase()}-$suffix';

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
            const Text(
              'BLOODNORMS VOLUNTARY DONOR RECOGNITION',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: BrandTypography.fontFamily,
                color: BrandColors.primaryDark,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'CERTIFICATE OF APPRECIATION',
              textAlign: TextAlign.center,
              style: BrandTypography.title2(color: BrandColors.textPrimary)
                  .copyWith(letterSpacing: 0.4),
            ),
            const SizedBox(height: 12),
            const Divider(color: BrandColors.borderSubtle, thickness: 1.0),
            const SizedBox(height: 12),
            Text(
              'Proudly recognizing',
              textAlign: TextAlign.center,
              style: BrandTypography.caption(color: BrandColors.textSecondary),
            ),
            const SizedBox(height: 6),
            Text(
              donorName,
              textAlign: TextAlign.center,
              style: BrandTypography.title(color: BrandColors.textPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              'Milestone: ${badge.badgeName} (${badge.requiredDonations}+ voluntary $bloodGroup donations) recorded in BloodNorms.',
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
                    CupertinoIcons.checkmark_seal_fill,
                    size: 18,
                    color: BrandColors.statusSuccess,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'RECORD ID: $certId',
                      style: const TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        color: BrandColors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            AppPillButton(
              text: 'Copy Verification Reference',
              icon: CupertinoIcons.doc_on_clipboard,
              variant: AppPillButtonVariant.primary,
              height: 48,
              onPressed: () async {
                final summary = 'BloodNorms Donor Milestone: ${badge.badgeName} | Donor: $donorName ($bloodGroup) | Ref: $certId';
                await Clipboard.setData(ClipboardData(text: summary));
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Certificate reference $certId copied to clipboard.',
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
