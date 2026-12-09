// ============================================================================
// BloodNorms | live_tracking_donors_section.dart
// Agreed donors list matching reference with counter pill & waiting dots
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import 'live_tracking_code_sheet.dart';
import 'live_tracking_donor_card.dart';
import 'live_tracking_empty_card.dart';

class LiveTrackingDonorsSection extends StatelessWidget {
  final bool isLoading;
  final String bloodGroup;
  final int needUnits;
  final double currentRingKm;
  final String hospitalName;
  final List<DonorCardModel> donors;
  final ValueChanged<DonorCardModel> onCallDonor;
  final ValueChanged<String> onConfirmDonation;

  const LiveTrackingDonorsSection({
    super.key,
    required this.isLoading,
    required this.bloodGroup,
    required this.needUnits,
    required this.currentRingKm,
    required this.hospitalName,
    required this.donors,
    required this.onCallDonor,
    required this.onConfirmDonation,
  });

  @override
  Widget build(BuildContext context) {
    final agreedDonors = donors.where((d) => d.isAccepted).toList();
    final waitingDonors = donors
        .where((d) => !d.isAccepted && !d.isDeclined)
        .toList();
    final totalMatched = agreedDonors.length + waitingDonors.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                "Donors who've accepted",
                style: BrandTypography.title2(color: BrandColors.textPrimary),
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (totalMatched > 0) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: BrandColors.primaryTint,
                      borderRadius: BorderRadius.circular(
                        BrandColors.radiusPill,
                      ),
                    ),
                    child: Text(
                      '$totalMatched nearby',
                      style: const TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: BrandColors.primaryAction,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: BrandColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                    border: Border.all(color: BrandColors.borderSubtle),
                  ),
                  child: Text(
                    '${agreedDonors.length}/$needUnits',
                    style: BrandTypography.metric(
                      fontSize: 13,
                      color: BrandColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          totalMatched > 0
              ? '$bloodGroup and compatible · ${agreedDonors.length} confirmed, ${waitingDonors.length} awaiting response'
              : '$bloodGroup and compatible types',
          style: BrandTypography.subhead(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 16),
        if (isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: CircularProgressIndicator(
                color: BrandColors.primaryAction,
              ),
            ),
          )
        else ...[
          if (agreedDonors.isNotEmpty) ...[
            ...agreedDonors.map(
              (d) => LiveTrackingDonorCard(
                donor: d,
                onCallDonor: () => onCallDonor(d),
              ),
            ),
            const SizedBox(height: 4),
            AppPillButton(
              label: 'Verify 6-Digit Donor Pass Code',
              icon: Iconsax.shield_tick5,
              variant: AppPillButtonVariant.tonal,
              isFullWidth: true,
              height: 44,
              onPressed: () => showLiveTrackingCodeSheet(
                context: context,
                onCodeSubmitted: onConfirmDonation,
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (waitingDonors.isNotEmpty) ...[
            if (agreedDonors.isNotEmpty) const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Iconsax.radar_2,
                  size: 16,
                  color: BrandColors.primaryAction,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Matching donors nearby (${waitingDonors.length}) — shown dimmed until confirmed',
                    style: const TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: BrandColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...waitingDonors.map(
              (d) => LiveTrackingDonorCard(
                donor: d,
                onCallDonor: () => onCallDonor(d),
              ),
            ),
          ],
          if (totalMatched == 0)
            LiveTrackingEmptyCard(
              bloodGroup: bloodGroup,
              currentRingKm: currentRingKm,
              hospitalName: hospitalName,
            ),
          const SizedBox(height: 14),
          if (agreedDonors.length >= 3 || agreedDonors.length >= needUnits) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Iconsax.tick_circle,
                  size: 16,
                  color: Color(0xFF10B981),
                ),
                const SizedBox(width: 6),
                Text(
                  '${agreedDonors.length} Donors Confirmed · Search Complete',
                  style: const TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 13,
                    color: Color(0xFF10B981),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE57373),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE57373),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE57373),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Waiting for more, please be patient',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 14,
                    color: Color(0xFF6B7280),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}
