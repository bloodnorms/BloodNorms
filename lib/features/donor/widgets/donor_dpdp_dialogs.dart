// ============================================================================
// BloodNorms | donor_dpdp_dialogs.dart
// DPDP Act 2023 compliance dialogs (Data Export and Right to Erasure / Deletion)
// ============================================================================

import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../services/donor_auth_service.dart';

Future<void> showDonorExportDialog(
  BuildContext context,
  String donorName, {
  String? donorId,
}) async {
  Map<String, dynamic> exportPayload = {
    'exported_at': DateTime.now().toIso8601String(),
    'dpdp_notice': 'BloodNorms DPDP Act 2023 Personal Data Export',
    'donor_name': donorName,
  };

  if (donorId != null && donorId.isNotEmpty) {
    try {
      final profile = await SupabaseService().getDonor(donorId);
      final history = await SupabaseService().getDonorPastHistory(donorId);
      exportPayload = {
        'exported_at': DateTime.now().toIso8601String(),
        'dpdp_notice': 'BloodNorms DPDP Act 2023 Personal Data Export',
        'profile': profile ?? {'id': donorId, 'full_name': donorName},
        'donation_history': history,
      };
    } catch (e) {
      debugPrint('Export JSON load error: $e');
    }
  }

  final prettyJson = const JsonEncoder.withIndent('  ').convert(exportPayload);
  if (!context.mounted) return;

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: BrandColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandColors.radiusDialog),
        side: const BorderSide(color: BrandColors.borderSubtle, width: 1.0),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: BrandColors.primaryTint,
              borderRadius: BorderRadius.circular(BrandColors.radiusSmall),
            ),
            child: const Icon(CupertinoIcons.doc_text_fill, color: BrandColors.primaryAction, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Personal Data Export (JSON)',
              style: BrandTypography.title3(color: BrandColors.textPrimary),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your personal donor records for $donorName prepared from Supabase under DPDP Act 2023:',
              style: BrandTypography.caption(color: BrandColors.textSecondary),
            ),
            const SizedBox(height: 10),
            Container(
              constraints: const BoxConstraints(maxHeight: 190),
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: BrandColors.surfaceSoft,
                borderRadius: BorderRadius.circular(BrandColors.radiusSmall),
                border: Border.all(color: BrandColors.borderSubtle),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  prettyJson,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: BrandColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: AppPillButton(
                text: 'Copy JSON',
                height: 44,
                icon: CupertinoIcons.doc_on_clipboard,
                variant: AppPillButtonVariant.tonal,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: prettyJson));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Personal DPDP JSON copied to clipboard.'),
                        backgroundColor: BrandColors.statusSuccess,
                      ),
                    );
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppPillButton(
                text: 'Close',
                height: 44,
                variant: AppPillButtonVariant.secondary,
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

void showDonorConfirmDeleteDialog(BuildContext context, String? donorId) {
  bool isDeleting = false;
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        backgroundColor: BrandColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusDialog),
          side: const BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: BrandColors.primaryTint,
                borderRadius: BorderRadius.circular(BrandColors.radiusSmall),
              ),
              child: const Icon(CupertinoIcons.trash_fill, color: BrandColors.primaryAction, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Delete Account?',
                style: BrandTypography.title3(color: BrandColors.primaryAction),
              ),
            ),
          ],
        ),
        content: Text(
          'This will permanently erase your donor account from BloodNorms, remove your phone number, and stop all emergency alerts.',
          style: BrandTypography.body(color: BrandColors.textSecondary),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: AppPillButton(
                  text: 'Cancel',
                  height: 44,
                  variant: AppPillButtonVariant.secondary,
                  onPressed: isDeleting ? null : () => Navigator.pop(ctx),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppPillButton(
                  text: 'Delete',
                  height: 44,
                  isLoading: isDeleting,
                  variant: AppPillButtonVariant.destructive,
                  onPressed: isDeleting
                      ? null
                      : () async {
                          setDialogState(() => isDeleting = true);
                          bool deleted = true;
                          if (donorId != null && donorId.isNotEmpty) {
                            deleted = await SupabaseService().deleteDonor(donorId);
                          }
                          if (!deleted) {
                            if (ctx.mounted) {
                              setDialogState(() => isDeleting = false);
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Unable to erase donor record right now. Please try again.'),
                                  backgroundColor: BrandColors.statusError,
                                ),
                              );
                            }
                            return;
                          }

                          await DonorAuthService.clearSession(donorId: donorId);
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Donor account permanently deleted from BloodNorms.'),
                                backgroundColor: BrandColors.primaryAction,
                              ),
                            );
                            context.go('/');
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
