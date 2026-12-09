// ============================================================================
// BloodNorms | bank_broadcast_sheet.dart
// Regional Broadcast Outreach Sheet for Camp Drives in Bank Console
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';

void showBankBroadcastSheet({
  required BuildContext context,
  required CampModel camp,
  required void Function(String message) onShowToast,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: BrandColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => FutureBuilder<Map<String, dynamic>>(
      future: SupabaseService().previewBroadcastAudience(
        campId: camp.id,
        targetCity: camp.city,
        centerLat: camp.lat,
        centerLng: camp.lng,
        radiusKm: camp.targetRadiusKm,
        respectTravelCap: true,
      ),
      builder: (ctx, snapshot) {
        if (snapshot.hasError) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Iconsax.warning_2,
                    color: BrandColors.statusError,
                    size: 32,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Could not preview regional audience.',
                    style: BrandTypography.title3(
                      color: BrandColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppPillButton(
                    label: 'Close',
                    variant: AppPillButtonVariant.secondary,
                    isFullWidth: true,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(40),
            child: Center(
              child: CircularProgressIndicator(
                color: BrandColors.primaryAction,
              ),
            ),
          );
        }

        final data = snapshot.data!;
        final eligible = data['eligible_count'] as int? ?? 0;
        final suppressed = data['suppressed_count'] as int? ?? 0;
        final cost = data['estimated_cost_inr'] ?? 0.0;
        final samples = data['sample_donors'] as List? ?? [];

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: BrandColors.primaryTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Iconsax.volume_high,
                              color: BrandColors.primaryAction,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Regional Broadcast Outreach',
                                  style: TextStyle(
                                    fontFamily: BrandTypography.fontFamily,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: BrandColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${camp.venue} (${camp.city})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: BrandTypography.fontFamily,
                                    fontSize: 11,
                                    color: BrandColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Iconsax.close_circle, size: 18),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: BrandColors.statusSuccessTint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: BrandColors.statusSuccess.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$eligible Donors in ${camp.targetRadiusKm.toInt()} km Radius',
                              style: const TextStyle(
                                fontFamily: BrandTypography.fontFamily,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: BrandColors.statusSuccess,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Outreach spend: ₹$cost INR (WhatsApp)',
                              style: const TextStyle(
                                fontFamily: BrandTypography.fontFamily,
                                fontSize: 11,
                                color: BrandColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: BrandColors.statusErrorTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$suppressed Excluded',
                          style: const TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: BrandColors.statusError,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Nearby Matching Donors in City:',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: BrandColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                ...samples.take(4).map((d) {
                  final dMap = d as Map<String, dynamic>;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        const Icon(
                          Iconsax.tick_circle,
                          color: BrandColors.statusSuccess,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${dMap['name']?.toString() ?? 'Donor'} (${dMap['blood_group'] ?? '—'}) · ~${dMap['distance_km'] ?? '?'} km',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: BrandColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 18),
                AppPillButton(
                  label: 'Dispatch Regional Broadcast',
                  icon: Iconsax.send_2,
                  variant: AppPillButtonVariant.primary,
                  isFullWidth: true,
                  onPressed: () async {
                    Navigator.pop(ctx);
                    try {
                      final res = await SupabaseService().broadcastRegionalMessage(
                        title: 'Blood Drive at ${camp.venue}',
                        message:
                            'Dear Lifesaver, our blood bank is hosting a voluntary blood drive at ${camp.venue}, ${camp.area}. We welcome your support!',
                        broadcastType: 'camp_invitation',
                        campId: camp.id,
                        targetCity: camp.city,
                        centerLat: camp.lat,
                        centerLng: camp.lng,
                        radiusKm: camp.targetRadiusKm,
                        respectTravelCap: true,
                      );
                      final count = res['recipients'] ?? 0;
                      onShowToast(
                        'Broadcast dispatched to $count in-radius lifesavers!',
                      );
                    } catch (_) {
                      onShowToast('Broadcast failed. Please try again.');
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
