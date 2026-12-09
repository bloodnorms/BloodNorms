// ============================================================================
// BloodNorms | donor_privacy_card.dart
// Privacy & Data Rights section card (JSON data export & health quick-check indicator)
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class DonorPrivacyCard extends StatelessWidget {
  final VoidCallback onExportData;
  final bool healthClear;

  const DonorPrivacyCard({
    super.key,
    required this.onExportData,
    this.healthClear = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('PRIVACY & DATA RIGHTS', style: BrandTypography.sectionHeader()),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: BrandColors.background,
            borderRadius: BorderRadius.circular(BrandColors.radiusCard),
            border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
            boxShadow: BrandColors.shadowSubtle,
          ),
          child: Column(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(BrandColors.radiusCard),
                  ),
                  onTap: onExportData,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: BrandColors.primaryTint,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusInput,
                            ),
                          ),
                          child: const Icon(
                            Iconsax.document_text,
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
                                'Export My Data (JSON)',
                                style: BrandTypography.title3(
                                  color: BrandColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Copy verified personal records (DPDP Act 2023)',
                                style: BrandTypography.caption(
                                  color: BrandColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Iconsax.arrow_right_3,
                          size: 18,
                          color: BrandColors.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Divider(
                height: 1,
                indent: 70,
                color: BrandColors.borderSubtle,
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: healthClear
                            ? BrandColors.statusSuccessTint
                            : BrandColors.statusWarningTint,
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusInput,
                        ),
                      ),
                      child: Icon(
                        healthClear
                            ? Iconsax.heart
                            : Iconsax.warning_2,
                        color: healthClear
                            ? BrandColors.statusSuccess
                            : BrandColors.statusWarning,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Health Quick-Check',
                            style: BrandTypography.title3(
                              color: BrandColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            healthClear
                                ? 'Clear · Ready for emergency alerts'
                                : 'Flagged condition · Update via Verified Edit',
                            style: BrandTypography.caption(
                              color: healthClear
                                  ? BrandColors.statusSuccess
                                  : BrandColors.statusWarning,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
