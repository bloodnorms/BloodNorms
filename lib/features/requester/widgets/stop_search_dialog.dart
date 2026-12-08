// ============================================================================
// BloodNorms | stop_search_dialog.dart
// Confirmation dialog to cancel an active emergency blood request
// ============================================================================

import 'package:flutter/material.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../providers/request_flow_provider.dart';

void showStopEmergencySearchDialog({
  required BuildContext context,
  required String reqId,
  required VoidCallback onSearchStopped,
}) {
  bool isClosing = false;
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        backgroundColor: BrandColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusDialog),
          side: const BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
        title: Text(
          'Stop Search?',
          style: BrandTypography.title2(color: BrandColors.statusError),
        ),
        content: Text(
          'This will cancel the active request in BloodNorms and notify contacted donors that blood is no longer needed.',
          style: BrandTypography.body(color: BrandColors.textSecondary),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: AppPillButton(
                  text: 'Keep Searching',
                  variant: AppPillButtonVariant.secondary,
                  height: 44,
                  onPressed: isClosing ? null : () => Navigator.pop(ctx),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppPillButton(
                  text: 'Stop',
                  isLoading: isClosing,
                  variant: AppPillButtonVariant.destructive,
                  height: 44,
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
                                  content: Text('Failed to cancel request. Check your connection and try again.'),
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
                                content: Text('Active blood request cancelled.'),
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
