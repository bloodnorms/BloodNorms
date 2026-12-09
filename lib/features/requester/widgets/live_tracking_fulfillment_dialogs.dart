// ============================================================================
// BloodNorms | live_tracking_fulfillment_dialogs.dart
// Outcome dialogs (Got Blood, Stop Search, Donation Confirmation, Privacy Fallback)
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';

export 'live_tracking_contact_dialogs.dart';

void showGotBloodSheet({
  required BuildContext context,
  required ValueChanged<String> onSelectedReason,
}) {
  showIosBottomSheet(
    context: context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Blood Obtained',
          style: BrandTypography.title2(color: BrandColors.brandInk),
        ),
        const SizedBox(height: 6),
        Text(
          'Where was the blood obtained? Your response helps keep blood bank stock accurate.',
          style: BrandTypography.body(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 18),
        AppPillButton(
          label: 'Found stock at blood bank (+3 trust)',
          variant: AppPillButtonVariant.primary,
          isFullWidth: true,
          onPressed: () {
            Navigator.pop(ctx);
            onSelectedReason('Found stock at bank');
          },
        ),
        const SizedBox(height: 10),
        AppPillButton(
          label: 'Connected with donor via BloodNorms',
          variant: AppPillButtonVariant.tonal,
          isFullWidth: true,
          onPressed: () {
            Navigator.pop(ctx);
            onSelectedReason('Found verified donor');
          },
        ),
        const SizedBox(height: 10),
        AppPillButton(
          label: 'Bank stock was incorrect (-8 trust)',
          variant: AppPillButtonVariant.secondary,
          isFullWidth: true,
          onPressed: () {
            Navigator.pop(ctx);
            onSelectedReason('Bank stock was missing');
          },
        ),
        const SizedBox(height: 10),
        AppPillButton(
          label: 'Cancel',
          variant: AppPillButtonVariant.text,
          isFullWidth: true,
          onPressed: () => Navigator.pop(ctx),
        ),
      ],
    ),
  );
}

void showStopSearchDialog({
  required BuildContext context,
  required VoidCallback onConfirmStop,
}) {
  showIosBottomSheet(
    context: context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const RapidoIconBadge(
              icon: Iconsax.close_circle5,
              iconColor: BrandColors.statusError,
              bgColor: BrandColors.statusErrorTint,
              size: 40,
              iconSize: 20,
              radius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Stop Search?',
                style: BrandTypography.title2(color: BrandColors.statusError),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'This will cancel the active request and notify contacted donors that blood is no longer needed.',
          style: BrandTypography.body(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: AppPillButton(
                label: 'Keep Searching',
                variant: AppPillButtonVariant.secondary,
                height: 48,
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppPillButton(
                label: 'Stop Search',
                variant: AppPillButtonVariant.destructive,
                height: 48,
                onPressed: () {
                  Navigator.pop(ctx);
                  onConfirmStop();
                },
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

void showDonationConfirmedDialog(BuildContext context, String code) {
  showIosBottomSheet(
    context: context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const RapidoIconBadge(
              icon: Iconsax.tick_circle5,
              iconColor: BrandColors.statusSuccess,
              bgColor: BrandColors.statusSuccessTint,
              size: 42,
              iconSize: 22,
              radius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Donation Confirmed',
                style: BrandTypography.title2(color: BrandColors.brandInk),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Donation pass $code verified and recorded in Supabase.',
          style: BrandTypography.body(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 22),
        AppPillButton(
          label: 'Done',
          variant: AppPillButtonVariant.primary,
          isFullWidth: true,
          height: 48,
          onPressed: () {
            Navigator.pop(ctx);
            context.go('/');
          },
        ),
      ],
    ),
  );
}

void showRequestCompletedDialog(BuildContext context, String reason) {
  showIosBottomSheet(
    context: context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const RapidoIconBadge(
              icon: Iconsax.tick_circle5,
              iconColor: BrandColors.statusSuccess,
              bgColor: BrandColors.statusSuccessTint,
              size: 42,
              iconSize: 22,
              radius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Request Completed',
                style: BrandTypography.title2(color: BrandColors.brandInk),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Outcome recorded: $reason. Contacted donors have been notified.',
          style: BrandTypography.body(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 22),
        AppPillButton(
          label: 'Done',
          variant: AppPillButtonVariant.primary,
          isFullWidth: true,
          height: 48,
          onPressed: () {
            Navigator.pop(ctx);
            context.go('/');
          },
        ),
      ],
    ),
  );
}
