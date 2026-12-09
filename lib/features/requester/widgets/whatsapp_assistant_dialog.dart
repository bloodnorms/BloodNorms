// ============================================================================
// BloodNorms | whatsapp_assistant_dialog.dart
// WhatsApp deep link launcher & fallback details dialog
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';

Future<void> launchWhatsAppAssistant(BuildContext context) async {
  final uri = Uri.parse(
    'https://wa.me/${AppConstants.whatsappBotPhone}?text=Hi',
  );
  try {
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
  } catch (_) {}

  if (context.mounted) {
    showIosBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const RapidoIconBadge(
                icon: Iconsax.message_25,
                iconColor: BrandColors.statusSuccess,
                bgColor: BrandColors.statusSuccessTint,
                size: 42,
                iconSize: 21,
                radius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'WhatsApp Assistant',
                  style: BrandTypography.title2(color: BrandColors.brandInk),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Official WhatsApp Bot: ${AppConstants.whatsappBotDisplay}\n'
            '24/7 Emergency Helpline: ${AppConstants.supportPhoneDisplay}\n\n'
            'Chat with BloodNorms directly on WhatsApp to find blood in minutes or register as a donor.',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 13.5,
              color: BrandColors.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 22),
          AppPillButton(
            label: 'Got It',
            variant: AppPillButtonVariant.primary,
            isFullWidth: true,
            height: 48,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }
}
