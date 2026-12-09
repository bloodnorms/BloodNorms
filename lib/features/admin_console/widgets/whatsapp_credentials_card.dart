// ============================================================================
// BloodNorms | whatsapp_credentials_card.dart
// WhatsApp Meta Cloud API Credentials Configuration Card
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/services/messaging_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';

class WhatsAppCredentialsCard extends StatelessWidget {
  final TextEditingController phoneIdController;
  final TextEditingController accessTokenController;
  final bool is10DigitMobile;
  final VoidCallback onApplied;

  const WhatsAppCredentialsCard({
    super.key,
    required this.phoneIdController,
    required this.accessTokenController,
    required this.is10DigitMobile,
    required this.onApplied,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Iconsax.security_safe5,
                size: 18,
                color: BrandColors.statusSuccess,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Meta WhatsApp Cloud API Credentials',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: BrandColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Production dispatch reads server-side Vercel secrets. Provide temporary in-memory overrides below for admin diagnostics only.',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 12,
              color: BrandColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          if (is10DigitMobile)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandColors.statusWarningTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: BrandColors.statusWarning.withValues(alpha: 0.3),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Iconsax.warning_2,
                    color: BrandColors.statusWarning,
                    size: 18,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Phone Number ID must be the 15-to-16 digit Meta API ID from developers.facebook.com > WhatsApp > API Setup, not a 10-digit mobile number.',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 12,
                        color: BrandColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              final phoneField = TextField(
                controller: phoneIdController,
                decoration: InputDecoration(
                  labelText: 'Meta Phone Number ID (15 digits)',
                  hintText: 'e.g. 105493829104829',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      BrandColors.radiusInput,
                    ),
                  ),
                ),
              );
              final tokenField = TextField(
                controller: accessTokenController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Meta Access Token (Bearer)',
                  hintText: 'EAAB...',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      BrandColors.radiusInput,
                    ),
                  ),
                ),
              );

              if (constraints.maxWidth < 520) {
                return Column(
                  children: [
                    phoneField,
                    const SizedBox(height: 12),
                    tokenField,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: phoneField),
                  const SizedBox(width: 14),
                  Expanded(child: tokenField),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: AppPillButton(
              label: 'Apply Credentials',
              icon: Iconsax.tick_circle5,
              variant: AppPillButtonVariant.primary,
              onPressed: () {
                WhatsAppService().setRuntimeCredentials(
                  phoneNumberId: phoneIdController.text.trim(),
                  accessToken: accessTokenController.text.trim(),
                );
                onApplied();
              },
            ),
          ),
        ],
      ),
    );
  }
}
