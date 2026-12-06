// ============================================================================
// BloodNorms | donor_pause_sheet.dart
// Modal sheet allowing donor to temporarily pause emergency alerts
// ============================================================================

import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/action_button.dart';

void showDonorPauseSheet(
  BuildContext context, {
  required ValueChanged<bool> onToggleAvailability,
  ValueChanged<int>? onPauseWithDuration,
  String? donorBloodGroup,
}) {
  final bgLabel = (donorBloodGroup != null && donorBloodGroup.isNotEmpty)
      ? '$donorBloodGroup '
      : '';
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Stay Ready to Save a Life ❤️',
            style: BrandTypography.title2(color: BrandColors.textPrimary),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BrandColors.statusErrorTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: BrandColors.statusError.withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              'One blood donation can save up to 3 lives! Families and hospitals near you count on volunteer ${bgLabel}donors on emergency standby. Please pause only if you are temporarily unavailable.',
              style: BrandTypography.body(color: BrandColors.textPrimary),
            ),
          ),
          const SizedBox(height: 18),
          ActionButton(
            label: 'Keep Alerts On — Save a Life',
            variant: ActionButtonVariant.primary,
            height: 48,
            onPressed: () => Navigator.pop(ctx),
          ),
          const SizedBox(height: 10),
          ActionButton(
            label: 'Pause for 7 days',
            variant: ActionButtonVariant.secondary,
            height: 48,
            onPressed: () {
              if (onPauseWithDuration != null) {
                onPauseWithDuration(7);
              } else {
                onToggleAvailability(false);
              }
              Navigator.pop(ctx);
            },
          ),
          const SizedBox(height: 10),
          ActionButton(
            label: 'Pause for 30 days',
            variant: ActionButtonVariant.secondary,
            height: 48,
            onPressed: () {
              if (onPauseWithDuration != null) {
                onPauseWithDuration(30);
              } else {
                onToggleAvailability(false);
              }
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    ),
  );
}
