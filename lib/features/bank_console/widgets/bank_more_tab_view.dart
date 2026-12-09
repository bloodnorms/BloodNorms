// ============================================================================
// BloodNorms | bank_more_tab_view.dart
// Blood Bank Console: More Info & Team Settings Tab
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/staff_access_gate.dart';

class BankMoreTabView extends StatelessWidget {
  final Map<String, dynamic>? selectedBank;

  const BankMoreTabView({super.key, this.selectedBank});

  @override
  Widget build(BuildContext context) {
    final bankName =
        selectedBank?['name']?.toString() ?? 'No Blood Bank Selected';
    final city = selectedBank?['city']?.toString() ?? '';
    final is24x7 = selectedBank?['is_24x7'] == true;
    final hoursLabel = selectedBank == null
        ? 'Select a bank on the Stock tab'
        : (is24x7
              ? 'Open 24 Hours · 7 Days'
              : 'Standard daytime blood bank hours');
    final rawTrust = selectedBank?['trust_score'];
    final trustScore = (rawTrust is num) ? rawTrust.toInt() : null;
    final trustLabel =
        selectedBank?['trust_label']?.toString() ??
        (trustScore != null && trustScore >= 75 ? 'RELIABLE' : 'UNRATED');

    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: const ScreenHeader(
        title: 'Bank Info & Settings',
        showBackButton: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            Text(
              bankName,
              style: BrandTypography.title(color: BrandColors.textPrimary),
            ),
            if (city.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                city,
                style: BrandTypography.subhead(
                  color: BrandColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                color: BrandColors.background,
                borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
                boxShadow: BrandColors.shadowSubtle,
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: BrandColors.statusSuccessTint,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusSmall,
                            ),
                          ),
                          child: const Icon(
                            Iconsax.clock,
                            color: BrandColors.statusSuccess,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Operating Hours',
                                style: BrandTypography.title3(
                                  color: BrandColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                hoursLabel,
                                style: BrandTypography.caption(
                                  color: BrandColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: BrandColors.borderSubtle),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: BrandColors.primaryTint,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusSmall,
                            ),
                          ),
                          child: const Icon(
                            Iconsax.shield_tick,
                            color: BrandColors.primaryAction,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Staff Session Security',
                                style: BrandTypography.title3(
                                  color: BrandColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Protected by WhatsApp OTP via Staff Access Portal',
                                style: BrandTypography.caption(
                                  color: BrandColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: BrandColors.borderSubtle),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: trustScore != null
                                ? BrandColors.statusSuccessTint
                                : BrandColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusSmall,
                            ),
                          ),
                          child: Icon(
                            Iconsax.verify5,
                            color: trustScore != null
                                ? BrandColors.statusSuccess
                                : BrandColors.textMuted,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bank Trust Score',
                                style: BrandTypography.title3(
                                  color: BrandColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                trustScore != null
                                    ? 'Score: $trustScore ($trustLabel)'
                                    : 'No rating recorded yet',
                                style: BrandTypography.caption(
                                  color: BrandColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: trustScore != null
                                ? BrandColors.statusSuccessTint
                                : BrandColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusPill,
                            ),
                          ),
                          child: Text(
                            trustLabel.toUpperCase(),
                            style: TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              color: trustScore != null
                                  ? BrandColors.statusSuccess
                                  : BrandColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            AppPillButton(
              label: 'Sign Out Staff Session',
              icon: Iconsax.lock_1,
              variant: AppPillButtonVariant.destructive,
              isFullWidth: true,
              onPressed: () async {
                await StaffAccessService.clearStaffSession();
                if (context.mounted) context.go('/');
              },
            ),
            const SizedBox(height: 12),
            AppPillButton(
              label: 'Exit Console',
              variant: AppPillButtonVariant.secondary,
              isFullWidth: true,
              onPressed: () => context.go('/'),
            ),
          ],
        ),
      ),
    );
  }
}
