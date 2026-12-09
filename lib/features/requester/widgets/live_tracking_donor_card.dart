// ============================================================================
// BloodNorms | live_tracking_donor_card.dart
// Donor Card matching reference: Avatar with check badge, Call, & WhatsApp
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class LiveTrackingDonorCard extends StatelessWidget {
  final DonorCardModel donor;
  final VoidCallback onCallDonor;

  const LiveTrackingDonorCard({
    super.key,
    required this.donor,
    required this.onCallDonor,
  });

  Future<void> _openWhatsApp(BuildContext context) async {
    final rawPhone = donor.phone?.replaceAll(RegExp(r'[\s+-]'), '') ?? '';
    if (rawPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Donor phone will be shared once confirmed.'),
        ),
      );
      return;
    }
    final toPhone = rawPhone.length == 10 ? '91$rawPhone' : rawPhone;
    final msg = Uri.encodeComponent(
      'Namaste ${donor.firstName}! BloodNorms emergency request for blood donation.',
    );
    final uri = Uri.parse('https://wa.me/$toPhone?text=$msg');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('WhatsApp launch failed: $e');
    }
  }

  void _shareDonorDetails(BuildContext context) {
    final details = [
      'Blood Donor: ${donor.firstName} (${donor.bloodGroup})',
      if (donor.phone != null && donor.phone!.isNotEmpty) donor.phone!,
    ].join(', ');
    Clipboard.setData(ClipboardData(text: details));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Donor details copied to clipboard.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cleanDist = donor.distanceBand
        .replaceAll('< ', '')
        .replaceAll(' away', '')
        .trim();
    final isAccepted = donor.isAccepted;

    final bioParts = <String>[
      if (donor.gender != null && donor.gender!.trim().isNotEmpty)
        donor.gender![0].toUpperCase() + donor.gender!.substring(1),
      if (donor.age != null && donor.age! > 0) '${donor.age} yrs',
    ].join(', ');

    final subtitleParts = <String>[
      if (cleanDist.isNotEmpty)
        isAccepted ? '$cleanDist away' : '$cleanDist from hospital',
      if (isAccepted && bioParts.isNotEmpty) bioParts,
    ];
    final subtitleText = subtitleParts.isNotEmpty
        ? subtitleParts.join(' · ')
        : (isAccepted ? 'Confirmed donor' : 'Nearby verified match');

    final cardContent = Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isAccepted ? BrandColors.background : BrandColors.surfaceSoft,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(
          color: isAccepted
              ? BrandColors.statusSuccess
              : BrandColors.borderSubtle,
          width: isAccepted ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stack(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isAccepted
                          ? BrandColors.statusSuccessTint
                          : BrandColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isAccepted
                            ? BrandColors.statusSuccess.withValues(alpha: 0.35)
                            : BrandColors.borderSubtle,
                      ),
                    ),
                    child: Center(
                      child: isAccepted
                          ? Text(
                              donor.firstName.isNotEmpty
                                  ? donor.firstName[0].toUpperCase()
                                  : 'D',
                              style: const TextStyle(
                                fontFamily: BrandTypography.fontFamily,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: BrandColors.statusSuccess,
                              ),
                            )
                          : const Icon(
                              Iconsax.user5,
                              size: 22,
                              color: BrandColors.textMuted,
                            ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: isAccepted
                            ? BrandColors.statusSuccess
                            : BrandColors.textMuted,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.0),
                      ),
                      child: Center(
                        child: Icon(
                          isAccepted
                              ? Iconsax.tick_circle
                              : Iconsax.clock,
                          size: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  donor.firstName,
                                  style: TextStyle(
                                    fontFamily: BrandTypography.fontFamily,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: isAccepted
                                        ? BrandColors.textPrimary
                                        : BrandColors.textSecondary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isAccepted
                                      ? BrandColors.primaryTint
                                      : BrandColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(
                                    BrandColors.radiusPill,
                                  ),
                                ),
                                child: Text(
                                  donor.bloodGroup,
                                  style: TextStyle(
                                    fontFamily: BrandTypography.fontFamily,
                                    color: isAccepted
                                        ? BrandColors.primaryAction
                                        : BrandColors.textSecondary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isAccepted
                                ? BrandColors.statusSuccessTint
                                : BrandColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusPill,
                            ),
                          ),
                          child: Text(
                            isAccepted ? 'Confirmed' : 'Awaiting',
                            style: TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isAccepted
                                  ? BrandColors.statusSuccess
                                  : BrandColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitleText,
                      style: BrandTypography.caption(
                        color: BrandColors.textSecondary,
                      ).copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (isAccepted) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                InkWell(
                  onTap: () => _shareDonorDetails(context),
                  borderRadius: BorderRadius.circular(BrandColors.radiusSmall),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: BrandColors.background,
                      border: Border.all(color: BrandColors.borderSubtle),
                      borderRadius: BorderRadius.circular(
                        BrandColors.radiusSmall,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Iconsax.share,
                        size: 18,
                        color: BrandColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onCallDonor,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: BrandColors.background,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      side: const BorderSide(color: BrandColors.borderSubtle),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusPill,
                        ),
                      ),
                    ),
                    icon: const Icon(
                      Iconsax.call,
                      size: 16,
                      color: BrandColors.textPrimary,
                    ),
                    label: const Text(
                      'Call',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        color: BrandColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _openWhatsApp(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF25D366),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 44),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusPill,
                        ),
                      ),
                    ),
                    icon: const Icon(
                      Iconsax.message5,
                      size: 15,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'WhatsApp',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    if (isAccepted) return cardContent;
    return Opacity(opacity: 0.62, child: cardContent);
  }
}
