// ============================================================================
// BloodNorms | donor_ticket_actions.dart
// Action buttons for donor ticket (Call, Navigate, Certificate, or Back)
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';

class DonorTicketActions extends StatelessWidget {
  final bool isCancelled;
  final String hospitalName;
  final String hospitalArea;
  final String requesterPhone;
  final String donationCode;
  final BloodGroup bloodGroup;

  const DonorTicketActions({
    super.key,
    required this.isCancelled,
    required this.hospitalName,
    required this.hospitalArea,
    required this.requesterPhone,
    required this.donationCode,
    required this.bloodGroup,
  });

  Future<void> _callRequester(BuildContext context) async {
    final uri = Uri.parse('tel:${requesterPhone.replaceAll(' ', '')}');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else if (context.mounted) {
        _showPhoneFallback(context);
      }
    } catch (_) {
      if (context.mounted) _showPhoneFallback(context);
    }
  }

  void _showPhoneFallback(BuildContext context) {
    showIosBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const RapidoIconBadge(
                icon: Iconsax.call5,
                iconColor: BrandColors.primaryAction,
                bgColor: BrandColors.primaryTint,
                size: 40,
                iconSize: 20,
                radius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Contact Requester',
                  style: BrandTypography.title2(color: BrandColors.brandInk),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Requester contact number: $requesterPhone',
            style: BrandTypography.body(color: BrandColors.textSecondary),
          ),
          const SizedBox(height: 22),
          AppPillButton(
            label: 'OK',
            variant: AppPillButtonVariant.primary,
            isFullWidth: true,
            height: 48,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isCancelled) {
      return AppPillButton(
        label: 'Back to Emergency Alerts',
        icon: Iconsax.arrow_left_2,
        variant: AppPillButtonVariant.primary,
        isFullWidth: true,
        onPressed: () => context.go('/donor/alerts'),
      );
    }

    return Column(
      children: [
        AppPillButton(
          label: 'Call Requester',
          icon: Iconsax.call,
          variant: AppPillButtonVariant.primary,
          isFullWidth: true,
          onPressed: () => _callRequester(context),
        ),
        const SizedBox(height: 12),
        AppPillButton(
          label: 'Navigate in Maps',
          icon: Iconsax.location,
          variant: AppPillButtonVariant.secondary,
          isFullWidth: true,
          onPressed: () async {
            final url = Uri.parse(
              'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$hospitalName $hospitalArea')}',
            );
            if (await canLaunchUrl(url)) {
              await launchUrl(url, mode: LaunchMode.externalApplication);
            }
          },
        ),
      ],
    );
  }
}
