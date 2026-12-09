// ============================================================================
// BloodNorms | immediate_assistance_row.dart
// Immediate Assistance Channels: WhatsApp Assistant & Emergency Helpline Call
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/rapido_motion.dart';
import 'helpline_call_dialog.dart';
import 'whatsapp_assistant_dialog.dart';

export 'helpline_call_dialog.dart';
export 'whatsapp_assistant_dialog.dart';

class ImmediateAssistanceRow extends StatelessWidget {
  const ImmediateAssistanceRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // WhatsApp Channel Card
        Expanded(
          child: RapidoTapBounce(
            onTap: () => launchWhatsAppAssistant(context),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: BrandColors.background,
                borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                border: Border.all(
                  color: BrandColors.borderSubtle,
                  width: 1.0,
                ),
                boxShadow: BrandColors.shadowSubtle,
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RapidoIconBadge(
                    icon: Iconsax.message_25,
                    iconColor: BrandColors.statusSuccess,
                    bgColor: BrandColors.statusSuccessTint,
                    size: 38,
                    iconSize: 19,
                    radius: 12,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'WhatsApp',
                    style: TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: BrandColors.brandInk,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Chat directly to request',
                    style: TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontSize: 11.5,
                      color: BrandColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Emergency Call Card
        Expanded(
          child: RapidoTapBounce(
            onTap: () => showHelplineCallDialog(context),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: BrandColors.background,
                borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                border: Border.all(
                  color: BrandColors.borderSubtle,
                  width: 1.0,
                ),
                boxShadow: BrandColors.shadowSubtle,
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RapidoIconBadge(
                    icon: Iconsax.call5,
                    iconColor: BrandColors.statusError,
                    bgColor: BrandColors.statusErrorTint,
                    size: 38,
                    iconSize: 19,
                    radius: 12,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Call Helpline',
                    style: TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: BrandColors.brandInk,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    '24/7 voice assistance',
                    style: TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontSize: 11.5,
                      color: BrandColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
