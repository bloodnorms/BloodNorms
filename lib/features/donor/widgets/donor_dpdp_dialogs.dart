// ============================================================================
// BloodNorms | donor_dpdp_dialogs.dart
// DPDP Act 2023 compliance dialogs (Data Export and Right to Erasure / Deletion)
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';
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

  showIosBottomSheet(
    context: context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const RapidoIconBadge(
              icon: Iconsax.document_text5,
              iconColor: BrandColors.primaryAction,
              bgColor: BrandColors.primaryTint,
              size: 40,
              iconSize: 20,
              radius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Personal Data Export (JSON)',
                style: BrandTypography.title2(color: BrandColors.brandInk),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Your personal donor records for $donorName prepared from Supabase under DPDP Act 2023:',
          style: BrandTypography.caption(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 12),
        Container(
          constraints: const BoxConstraints(maxHeight: 200),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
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
                color: BrandColors.brandInk,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: AppPillButton(
                text: 'Copy JSON',
                height: 48,
                icon: Iconsax.clipboard_text,
                variant: AppPillButtonVariant.tonal,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: prettyJson));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Personal DPDP JSON copied to clipboard.',
                        ),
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
                height: 48,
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
                icon: Iconsax.trash5,
                iconColor: BrandColors.primaryAction,
                bgColor: BrandColors.primaryTint,
                size: 40,
                iconSize: 20,
                radius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Delete Account?',
                  style: BrandTypography.title2(
                    color: BrandColors.primaryAction,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'This will permanently erase your donor account from BloodNorms, remove your phone number, and stop all emergency alerts.',
            style: BrandTypography.body(color: BrandColors.textSecondary),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: AppPillButton(
                  text: 'Cancel',
                  height: 48,
                  variant: AppPillButtonVariant.secondary,
                  onPressed: isDeleting ? null : () => Navigator.pop(ctx),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppPillButton(
                  text: 'Delete',
                  height: 48,
                  isLoading: isDeleting,
                  variant: AppPillButtonVariant.destructive,
                  onPressed: isDeleting
                      ? null
                      : () async {
                          setDialogState(() => isDeleting = true);
                          bool deleted = true;
                          if (donorId != null && donorId.isNotEmpty) {
                            deleted = await SupabaseService().deleteDonor(
                              donorId,
                            );
                          }
                          if (!deleted) {
                            if (ctx.mounted) {
                              setDialogState(() => isDeleting = false);
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Unable to erase donor record right now. Please try again.',
                                  ),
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
                                content: Text(
                                  'Donor account permanently deleted from BloodNorms.',
                                ),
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
