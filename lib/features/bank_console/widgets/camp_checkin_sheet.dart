// ============================================================================
// BloodNorms | camp_checkin_sheet.dart
// Live Camp Donor QR & Mobile Check-In Sheet for Bank Console
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../donor/services/donor_auth_service.dart';

void showCampCheckInSheet({
  required BuildContext context,
  required CampModel camp,
  required VoidCallback onCampUpdated,
  required void Function(String message) onShowToast,
}) {
  final phoneController = TextEditingController();
  int unitsDonated = 1;
  bool isSubmitting = false;
  String? errorMsg;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: BrandColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Camp Donor Check-In',
                      style: BrandTypography.title2(
                        color: BrandColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: BrandColors.statusSuccessTint,
                      borderRadius: BorderRadius.circular(
                        BrandColors.radiusPill,
                      ),
                      border: Border.all(
                        color: BrandColors.statusSuccess.withValues(
                          alpha: 0.35,
                        ),
                        width: 1.0,
                      ),
                    ),
                    child: const Text(
                      'LIVE DRIVE',
                      style: TextStyle(
                        color: BrandColors.statusSuccess,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                camp.title,
                style: BrandTypography.caption(
                  color: BrandColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Donor Mobile Number',
                  hintText: '10-digit mobile number',
                  prefixIcon: const Icon(
                    Iconsax.call,
                    color: BrandColors.primaryAction,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Units Collected:',
                    style: BrandTypography.title3(
                      color: BrandColors.textPrimary,
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(
                          Iconsax.minus_square,
                          color: BrandColors.primaryAction,
                        ),
                        onPressed: unitsDonated > 1
                            ? () => setModalState(() => unitsDonated--)
                            : null,
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: BrandColors.primaryTint,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: BrandColors.primaryBorderTint,
                            width: 1.0,
                          ),
                        ),
                        child: Text(
                          '$unitsDonated Unit${unitsDonated > 1 ? "s" : ""}',
                          style: const TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontWeight: FontWeight.w700,
                            color: BrandColors.primaryAction,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Iconsax.add_circle,
                          color: BrandColors.primaryAction,
                        ),
                        onPressed: () {
                          if (unitsDonated < 4) {
                            setModalState(() => unitsDonated++);
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 10),
                Text(
                  errorMsg!,
                  style: const TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 12,
                    color: BrandColors.statusError,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              AppPillButton(
                label: 'Verify & Check-In Donor',
                icon: Iconsax.tick_circle,
                variant: AppPillButtonVariant.primary,
                isLoading: isSubmitting,
                isFullWidth: true,
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final normalized =
                            DonorAuthService.normalizeIndianPhone(
                              phoneController.text.trim(),
                            );
                        if (normalized == null) {
                          setModalState(() {
                            errorMsg =
                                'Enter a valid 10-digit Indian mobile number.';
                          });
                          return;
                        }
                        setModalState(() {
                          isSubmitting = true;
                          errorMsg = null;
                        });
                        final res = await SupabaseService().checkInCampAttendee(
                          campId: camp.id,
                          phone: normalized,
                          units: unitsDonated,
                        );
                        if (!ctx.mounted) return;
                        if (res['ok'] == true) {
                          Navigator.pop(ctx);
                          final donorName =
                              res['first_name']?.toString() ?? 'Donor';
                          final group =
                              res['blood_group']?.toString() ?? 'Verified';
                          onShowToast(
                            'Checked in $donorName ($group) · $unitsDonated unit${unitsDonated > 1 ? 's' : ''} added!',
                          );
                          onCampUpdated();
                        } else {
                          setModalState(() {
                            isSubmitting = false;
                            errorMsg =
                                res['error']?.toString() ?? 'Check-in failed.';
                          });
                        }
                      },
              ),
              const SizedBox(height: 10),
              AppPillButton(
                label: 'Cancel',
                variant: AppPillButtonVariant.text,
                isFullWidth: true,
                height: 44,
                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(phoneController.dispose);
}
