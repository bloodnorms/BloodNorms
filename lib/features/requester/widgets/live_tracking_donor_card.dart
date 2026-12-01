// ============================================================================
// BloodNorms | live_tracking_donor_card.dart
// Donor Card matching reference: Avatar with check badge, Call, & WhatsApp
// ============================================================================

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
        const SnackBar(content: Text('Donor phone will be shared once confirmed.')),
      );
      return;
    }
    final toPhone = rawPhone.length == 10 ? '91$rawPhone' : rawPhone;
    final msg = Uri.encodeComponent('Namaste ${donor.firstName}! BloodNorms emergency request for blood donation.');
    final uri = Uri.parse('https://wa.me/$toPhone?text=$msg');
    try {
      if (await canLaunchUrl(uri)) launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  void _shareDonorDetails(BuildContext context) {
    Clipboard.setData(ClipboardData(text: 'Blood Donor: ${donor.firstName} (${donor.bloodGroup}), ${donor.phone ?? ""}'));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Donor details copied!'), duration: Duration(seconds: 1)));
  }

  @override
  Widget build(BuildContext context) {
    final cleanDist = donor.distanceBand
        .replaceAll('< ', '')
        .replaceAll(' away', '')
        .trim();
    final distText = cleanDist.isNotEmpty ? cleanDist : '0.7 km';
    final ageText = donor.age != null && donor.age! > 0 ? donor.age : 21;
    final genderText = donor.gender?.isNotEmpty == true ? donor.gender : 'Male';
    final isAccepted = donor.isAccepted;

    final cardContent = Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isAccepted ? Colors.white : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAccepted ? const Color(0xFF10B981) : const Color(0xFFE5E7EB),
          width: isAccepted ? 1.5 : 1.0,
        ),
        boxShadow: isAccepted
            ? [
                BoxShadow(
                  color: const Color(0xFF10B981).withOpacity(0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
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
                          ? const Color(0xFFECFDF5)
                          : BrandColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isAccepted
                            ? const Color(0xFFA7F3D0)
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
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF065F46),
                              ),
                            )
                          : const Icon(
                              Icons.person_rounded,
                              size: 24,
                              color: Color(0xFF9CA3AF),
                            ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      width: 17,
                      height: 17,
                      decoration: BoxDecoration(
                        color: isAccepted
                            ? const Color(0xFF10B981)
                            : const Color(0xFF9CA3AF),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.0),
                      ),
                      child: Center(
                        child: Icon(
                          isAccepted ? Icons.check : Icons.schedule,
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
                        Flexible(
                          child: Text(
                            donor.firstName,
                            style: TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isAccepted
                                  ? const Color(0xFF111827)
                                  : const Color(0xFF4B5563),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: isAccepted
                                ? const Color(0xFFFEE2E2)
                                : const Color(0xFFE5E7EB),
                            borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                          ),
                          child: Text(
                            donor.bloodGroup,
                            style: TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              color: isAccepted
                                  ? const Color(0xFFB91C1C)
                                  : const Color(0xFF4B5563),
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isAccepted
                                ? const Color(0xFFD1FAE5)
                                : const Color(0xFFE5E7EB),
                            borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                          ),
                          child: Text(
                            isAccepted ? 'Confirmed' : 'Waiting to accept',
                            style: TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isAccepted
                                  ? const Color(0xFF065F46)
                                  : const Color(0xFF6B7280),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isAccepted
                          ? '$distText away · $genderText, $ageText'
                          : '$distText from hospital',
                      style: const TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 13,
                        color: Color(0xFF6B7280),
                      ),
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
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 44,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFFD1D5DB)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Center(
                      child: Icon(Icons.ios_share_rounded, size: 18, color: Color(0xFF374151)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onCallDonor,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BrandColors.radiusPill)),
                    ),
                    icon: const Icon(Icons.phone_outlined, size: 16, color: Color(0xFF374151)),
                    label: const Text('Call', style: TextStyle(color: Color(0xFF374151), fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _openWhatsApp(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF25D366),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BrandColors.radiusPill)),
                    ),
                    icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16, color: Colors.white),
                    label: const Text('WhatsApp', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    if (isAccepted) return cardContent;
    return Opacity(opacity: 0.48, child: cardContent);
  }
}
