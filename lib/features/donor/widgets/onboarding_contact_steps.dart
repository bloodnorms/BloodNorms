// ============================================================================
// BloodNorms | onboarding_contact_steps.dart
// iOS Crimson Phone and Email inputs with DPDP privacy reassurance
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import 'onboarding_assist_card.dart';

class OnboardingPhoneStep extends StatelessWidget {
  final TextEditingController controller;

  const OnboardingPhoneStep({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: Iconsax.shield_tick5,
          title: 'WhatsApp Verification',
          description:
              'We verify your mobile number via WhatsApp OTP pass. Zero promotional spam, strictly emergency requests only.',
          badgeText: 'DPDP 2023',
        ),
        const SizedBox(height: 24),
        Text(
          'Mobile Number',
          style: BrandTypography.fieldLabel(color: BrandColors.textPrimary),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: BrandColors.background,
            borderRadius: BorderRadius.circular(BrandColors.radiusButton),
            border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
          ),
          child: TextFormField(
            controller: controller,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            style: const TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: BrandColors.textPrimary,
              letterSpacing: 0.6,
            ),
            decoration: InputDecoration(
              hintText: '98480 12345',
              hintStyle: BrandTypography.body(color: BrandColors.textMuted),
              prefixIcon: Container(
                padding: const EdgeInsets.only(left: 14, right: 10),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Iconsax.call5,
                      size: 17,
                      color: BrandColors.primaryAction,
                    ),
                    SizedBox(width: 8),
                    Text(
                      '+91',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: BrandColors.textPrimary,
                      ),
                    ),
                    SizedBox(width: 8),
                    Text('|', style: TextStyle(color: BrandColors.border)),
                  ],
                ),
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Emergency requests matching your blood group will be delivered to this WhatsApp number.',
          style: BrandTypography.caption(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildPillTag('Encrypted PII'),
            _buildPillTag('Zero Spam'),
            _buildPillTag('Instant Radar'),
          ],
        ),
      ],
    );
  }

  Widget _buildPillTag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: BrandColors.primaryTint,
        borderRadius: BorderRadius.circular(BrandColors.radiusPill),
        border: Border.all(color: BrandColors.primaryBorderTint),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: BrandTypography.fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: BrandColors.primaryAction,
        ),
      ),
    );
  }
}

class OnboardingEmailStep extends StatelessWidget {
  final TextEditingController controller;

  const OnboardingEmailStep({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: Iconsax.sms5,
          title: 'Certificates & Milestones',
          description:
              'Used for annual eligibility reminders, donation milestone badges, and official hospital certificates.',
          badgeText: 'Optional',
        ),
        const SizedBox(height: 24),
        Text(
          'Email Address',
          style: BrandTypography.fieldLabel(color: BrandColors.textPrimary),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: BrandColors.background,
            borderRadius: BorderRadius.circular(BrandColors.radiusButton),
            border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
          ),
          child: TextFormField(
            controller: controller,
            keyboardType: TextInputType.emailAddress,
            style: BrandTypography.body(
              color: BrandColors.textPrimary,
            ).copyWith(fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              hintText: 'name@example.com',
              hintStyle: BrandTypography.body(color: BrandColors.textMuted),
              prefixIcon: const Icon(
                Iconsax.sms,
                size: 19,
                color: BrandColors.textSecondary,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'We will send your verified donor certificate and milestone rewards here.',
          style: BrandTypography.caption(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: BrandColors.background,
            borderRadius: BorderRadius.circular(BrandColors.radiusCard),
            border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: BrandColors.primaryTint,
                  borderRadius: BorderRadius.circular(BrandColors.radiusSmall),
                ),
                child: const Icon(
                  Iconsax.award,
                  size: 20,
                  color: BrandColors.primaryAction,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Automated Certificates',
                      style: BrandTypography.title3(
                        color: BrandColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Digital certificates are issued after every confirmed blood donation.',
                      style: BrandTypography.caption(
                        color: BrandColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
