// ============================================================================
// BloodNorms | active_request_conflict_dialog.dart
// Conflict dialog when user initiates a new emergency while another is active
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';
import '../providers/request_flow_provider.dart';

void showActiveRequestConflictDialog(
  BuildContext context,
  Map<String, dynamic> activeRequest,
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
              icon: Iconsax.radar_25,
              iconColor: BrandColors.statusError,
              bgColor: BrandColors.statusErrorTint,
              size: 42,
              iconSize: 21,
              radius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Active Search in Progress',
                style: BrandTypography.title2(color: BrandColors.brandInk),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'You currently have an active emergency blood search for ${activeRequest['blood_group']} at ${activeRequest['hospital_name']}.\n\nWould you like to continue tracking it, or start a new request?',
          style: BrandTypography.body(
            color: BrandColors.textSecondary,
          ).copyWith(height: 1.45),
        ),
        const SizedBox(height: 22),
        AppPillButton(
          label: 'View Active Search',
          icon: Iconsax.radar_25,
          variant: AppPillButtonVariant.primary,
          isFullWidth: true,
          height: 48,
          onPressed: () {
            Navigator.pop(ctx);
            context.push('/live/${activeRequest['id']}');
          },
        ),
        const SizedBox(height: 10),
        AppPillButton(
          label: 'Start New Request',
          variant: AppPillButtonVariant.secondary,
          isFullWidth: true,
          height: 46,
          onPressed: () {
            Navigator.pop(ctx);
            globalRequestFlow.reset();
            context.push('/group');
          },
        ),
      ],
    ),
  );
}
