// ============================================================================
// BloodNorms | expected_donors_tab_view.dart
// Blood Bank Console: Expected Donors Tab with privacy-safe donor details
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/speech_bubble.dart';

class ExpectedDonorsTabView extends StatelessWidget {
  final List<Map<String, dynamic>> expectedDonors;
  final bool isLoadingExpected;
  final VoidCallback onRefresh;

  const ExpectedDonorsTabView({
    super.key,
    required this.expectedDonors,
    required this.isLoadingExpected,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: ScreenHeader(
        title: 'Expected Donors',
        showBackButton: false,
        trailing: [
          IconButton(
            icon: const Icon(
              Iconsax.refresh,
              color: BrandColors.primaryAction,
            ),
            onPressed: onRefresh,
          ),
        ],
      ),
      body: SafeArea(
        child: isLoadingExpected
            ? const Center(
                child: CircularProgressIndicator(
                  color: BrandColors.primaryAction,
                ),
              )
            : ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                children: [
                  const SpeechBubble(
                    icon: Iconsax.profile_2user5,
                    text:
                        'Incoming donors confirmed for nearby emergency requests. Keep beds prepared and welcome them with warmth!',
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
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
                    child: const Row(
                      children: [
                        Icon(
                          Iconsax.shield_tick,
                          size: 20,
                          color: BrandColors.primaryAction,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Per privacy rule BR-24, bank staff see first name, blood group, and ETA only.',
                            style: TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 13,
                              color: BrandColors.textSecondary,
                              fontWeight: FontWeight.normal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (expectedDonors.isNotEmpty)
                    ...expectedDonors.map((row) {
                      final donor =
                          row['donors'] as Map<String, dynamic>? ?? {};
                      final name =
                          donor['first_name']?.toString() ??
                          donor['full_name']?.toString() ??
                          'Donor';
                      final group = donor['blood_group']?.toString() ?? '—';
                      final status = (row['status']?.toString() ?? 'accepted')
                          .toUpperCase();
                      final distKm = (row['ring_km'] as num?)?.toDouble();
                      final eta = distKm != null && distKm > 0
                          ? '~${(distKm * 8).toInt().clamp(10, 45)} min ETA'
                          : 'Incoming';

                      final isAccepted = status == 'ACCEPTED';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildExpectedDonorItem(
                          name,
                          group,
                          eta,
                          status,
                          isAccepted
                              ? BrandColors.primaryAction
                              : BrandColors.statusSuccess,
                          isAccepted
                              ? BrandColors.primaryTint
                              : BrandColors.statusSuccessTint,
                        ),
                      );
                    })
                  else
                    AppEmptyState(
                      icon: Iconsax.profile_2user,
                      title: 'No Expected Donors Right Now',
                      description:
                          'When nearby volunteer donors accept an emergency request, their name, blood group, and ETA appear here.',
                      actionLabel: 'Refresh List',
                      onAction: onRefresh,
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildExpectedDonorItem(
    String name,
    String group,
    String eta,
    String status,
    Color statusColor,
    Color statusBg,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: BrandColors.primaryTint,
              borderRadius: BorderRadius.circular(BrandColors.radiusSmall),
              border: Border.all(color: BrandColors.primaryBorderTint),
            ),
            child: Center(
              child: Text(
                group,
                style: const TextStyle(
                  fontFamily: BrandTypography.fontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: BrandColors.primaryAction,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BrandTypography.title3(color: BrandColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  eta,
                  style: BrandTypography.caption(
                    color: BrandColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(BrandColors.radiusPill),
            ),
            child: Text(
              status,
              style: TextStyle(
                fontFamily: BrandTypography.fontFamily,
                color: statusColor,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
