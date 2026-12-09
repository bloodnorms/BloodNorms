// ============================================================================
// BloodNorms | donor_home_tab_view.dart
// Donor Home Dashboard Tab View — Status Card, Modern Meters, Impact Badges
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/speech_bubble.dart';
import 'donor_impact_badges_row.dart';
import 'donor_status_availability_card.dart';

class DonorHomeTabView extends StatelessWidget {
  final String donorName;
  final String donorGroup;
  final bool isAvailable;
  final int donationsCount;
  final int? reliabilityScore;
  final String? latestRequestId;
  final String? latestRequestHospital;
  final String? latestRequestGroup;
  final ValueChanged<bool> onToggleAvailability;
  final ValueChanged<int>? onPauseWithDuration;
  final ValueChanged<int> onOpenTab;
  final bool embedded;

  const DonorHomeTabView({
    super.key,
    required this.donorName,
    required this.donorGroup,
    required this.isAvailable,
    required this.donationsCount,
    this.reliabilityScore,
    required this.latestRequestId,
    required this.latestRequestHospital,
    required this.latestRequestGroup,
    required this.onToggleAvailability,
    this.onPauseWithDuration,
    required this.onOpenTab,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      children: [
        SpeechBubble(
          text:
              'Welcome back, $donorName. You are currently ${isAvailable ? "active and ready to save lives" : "paused"} in the live donor network.',
        ),
        const SizedBox(height: 20),
        Text(
          'Hi, $donorName',
          style: BrandTypography.headline(color: BrandColors.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          'Verified BloodNorms Donor ($donorGroup)',
          style: BrandTypography.subhead(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 18),
        DonorStatusAvailabilityCard(
          isAvailable: isAvailable,
          reliabilityScore: reliabilityScore,
          onToggleAvailability: onToggleAvailability,
          onPauseWithDuration: onPauseWithDuration,
          donorBloodGroup: donorGroup,
        ),
        const SizedBox(height: 20),
        DonorImpactBadgesRow(
          donationsCount: donationsCount,
          reliabilityScore: reliabilityScore,
        ),
        const SizedBox(height: 20),
        _buildPassShortcut(context),
        const SizedBox(height: 20),
      ],
    );

    if (embedded) return content;

    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: ScreenHeader(
        title: 'Donor Portal',
        showBackButton: true,
        onBackOverride: () => context.go('/'),
        trailing: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: BrandColors.primaryTint,
              borderRadius: BorderRadius.circular(BrandColors.radiusPill),
              border: Border.all(
                color: BrandColors.primaryBorderTint,
                width: 1.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Iconsax.heart,
                  size: 15,
                  color: BrandColors.primaryAction,
                ),
                const SizedBox(width: 4),
                Text(
                  '$donationsCount',
                  style: BrandTypography.fieldLabel(
                    color: BrandColors.primaryDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: content,
      ),
    );
  }

  Widget _buildPassShortcut(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(BrandColors.radiusCard),
          onTap: () {
            if (latestRequestId != null) {
              context.push('/donor/ticket/$latestRequestId');
            } else {
              onOpenTab(1);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: BrandColors.statusErrorTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Iconsax.ticket5,
                    color: BrandColors.statusError,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        latestRequestId != null
                            ? 'Active Donation Pass'
                            : 'Emergency Alerts',
                        style: BrandTypography.title3(
                          color: BrandColors.brandInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        latestRequestId != null
                            ? '${latestRequestHospital ?? "Hospital"} · ${latestRequestGroup ?? "Blood"}'
                            : 'No active passes · Check live alerts',
                        style: BrandTypography.caption(
                          color: BrandColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Iconsax.arrow_right_3,
                  color: BrandColors.textMuted,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
