// ============================================================================
// BloodNorms | blood_group_screen.dart
// Clean, minimal blood group selector screen
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/i18n/app_localizations.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/blood_group_tile.dart';
import '../../../shared/widgets/rapido_motion.dart';
import '../../../shared/widgets/screen_header.dart';
import '../providers/request_flow_provider.dart';
import '../widgets/blood_group_help_sheet.dart';

class BloodGroupScreen extends StatefulWidget {
  const BloodGroupScreen({super.key});

  @override
  State<BloodGroupScreen> createState() => _BloodGroupScreenState();
}

class _BloodGroupScreenState extends State<BloodGroupScreen> {
  BloodGroup? _selected;

  @override
  void initState() {
    super.initState();
    _selected = globalRequestFlow.state.bloodGroup;
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: ScreenHeader(title: loc.t('group.title'), showBackButton: true),
      body: SafeArea(
        child: Column(
          children: [
            const RapidoStepTracker(
              currentStep: 1,
              totalSteps: 5,
              label: 'Select required blood group',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RapidoEntrance(
                      index: 0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.t('group.title'),
                            style: BrandTypography.title(
                              color: BrandColors.brandInk,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Choose the exact blood group required for the patient',
                            style: BrandTypography.body(
                              color: BrandColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Grid of Blood Group Tiles
                    RapidoEntrance(
                      index: 1,
                      child: Center(
                        child: Wrap(
                          spacing: 14,
                          runSpacing: 14,
                          alignment: WrapAlignment.center,
                          children: BloodGroup.values.map((bg) {
                            return BloodGroupTile(
                              bloodGroup: bg,
                              isSelected: _selected == bg,
                              size: 80,
                              onTap: () {
                                setState(() => _selected = bg);
                                globalRequestFlow.setBloodGroup(bg);
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Help Card if Blood Group is Unknown
                    RapidoEntrance(
                      index: 2,
                      child: RapidoTapBounce(
                        onTap: () => showBloodGroupHelpSheet(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: BrandColors.background,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusCard,
                            ),
                            border: Border.all(
                              color: BrandColors.borderSubtle,
                              width: 1.0,
                            ),
                            boxShadow: BrandColors.shadowSubtle,
                          ),
                          child: Row(
                            children: [
                              const RapidoIconBadge(
                                icon: Iconsax.info_circle5,
                                iconColor: BrandColors.iosBlue,
                                bgColor: BrandColors.iosBlueTint,
                                size: 36,
                                iconSize: 18,
                                radius: 10,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  loc.t('group.unknown'),
                                  style: BrandTypography.label(
                                    color: BrandColors.brandInk,
                                  ),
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
                  ],
                ),
              ),
            ),
            // Sticky Clean Continue Pill CTA
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: BrandColors.background,
                border: Border(
                  top: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                child: AppPillButton(
                  label: loc.t('cta.continue'),
                  variant: _selected != null
                      ? AppPillButtonVariant.primary
                      : AppPillButtonVariant.secondary,
                  onPressed: _selected != null
                      ? () => context.push('/units')
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
