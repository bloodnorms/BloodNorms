// ============================================================================
// BloodNorms | stop_search_dialog.dart
// Confirmation dialog to cancel an active emergency blood request
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';
import '../providers/request_flow_provider.dart';

void showStopEmergencySearchDialog({
  required BuildContext context,
  required String reqId,
  required VoidCallback onSearchStopped,
}) {
  bool isClosing = false;
  showIosBottomSheet(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const RapidoIconBadge(
                icon: Iconsax.close_circle5,
                iconColor: BrandColors.statusError,
                bgColor: BrandColors.statusErrorTint,
                size: 42,
                iconSize: 21,
                radius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Stop Search?',
                  style: BrandTypography.title2(
                    color: BrandColors.statusError,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'This will cancel the active request in BloodNorms and notify contacted donors that blood is no longer needed.',
            style: BrandTypography.body(color: BrandColors.textSecondary),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: AppPillButton(
                  text: 'Keep Searching',
                  variant: AppPillButtonVariant.secondary,
                  height: 48,
                  onPressed: isClosing ? null : () => Navigator.pop(ctx),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppPillButton(
                  text: 'Stop',
                  isLoading: isClosing,
                  variant: AppPillButtonVariant.destructive,
                  height: 48,
                  onPressed: isClosing
                      ? null
                      : () async {
                          setDialogState(() => isClosing = true);
                          final ok = await SupabaseService().closeRequest(
                            reqId,
                            outcome: 'cancelled_by_requester',
                            status: 'cancelled',
                          );
                          if (!ok) {
                            if (ctx.mounted) {
                              setDialogState(() => isClosing = false);
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Failed to cancel request. Check your connection and try again.',
                                  ),
                                  backgroundColor: BrandColors.statusError,
                                ),
                              );
                            }
                            return;
                          }
                          globalRequestFlow.clearActiveRequestId();
                          onSearchStopped();
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Active blood request cancelled.',
                                ),
                                backgroundColor: BrandColors.primaryAction,
                              ),
                            );
                          }
                        },
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
