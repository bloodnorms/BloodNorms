// ============================================================================
// BloodNorms | onboarding_consents_step.dart
// iOS Crimson grouped consents step with Switch.adaptive
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import 'onboarding_assist_card.dart';

class ConsentItem {
  final IconData icon;
  final String title;
  final String description;

  const ConsentItem({
    required this.icon,
    required this.title,
    required this.description,
  });
}

class OnboardingConsentsStep extends StatelessWidget {
  final List<bool> consents;
  final void Function(int index, bool value) onConsentChanged;

  const OnboardingConsentsStep({
    super.key,
    required this.consents,
    required this.onConsentChanged,
  });

  static const List<ConsentItem> consentItems = [
    ConsentItem(
      icon: CupertinoIcons.phone_arrow_down_left,
      title: 'WhatsApp Emergency Triage',
      description:
          'I agree to receive verified emergency requests and automated response triage via WhatsApp.',
    ),
    ConsentItem(
      icon: CupertinoIcons.lock_shield_fill,
      title: 'Privacy Shield & Contact Reveal',
      description:
          'My phone number is encrypted and only shared with the family after I voluntarily accept a request.',
    ),
    ConsentItem(
      icon: CupertinoIcons.heart_fill,
      title: '100% Free & Voluntary',
      description:
          'Blood donation is voluntary and free. BloodNorms never asks for money, banking details, or OTPs.',
    ),
    ConsentItem(
      icon: CupertinoIcons.bandage_fill,
      title: 'Attending Doctor Check',
      description:
          'The attending medical officer at the blood bank conducts final clinical fitness tests before collection.',
    ),
    ConsentItem(
      icon: CupertinoIcons.person_crop_circle_badge_checkmark,
      title: 'Age (18–65) & Weight (>=45 kg)',
      description:
          'I confirm that I am between 18 and 65 years old, weigh at least 45 kg, and meet medical criteria.',
    ),
    ConsentItem(
      icon: CupertinoIcons.trash_circle,
      title: 'Right to Pause or Erasure',
      description:
          'Under the DPDP Act 2023, I can toggle availability to away, pause alerts, or delete my data anytime.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final allAccepted = consents.every((c) => c);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: CupertinoIcons.doc_text_fill,
          title: 'Donor Charter & Ethics',
          description:
              'BloodNorms adheres to National Blood Transfusion Council (NBTC) norms and the DPDP Act 2023.',
          badgeText: 'Mandatory',
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Required Consents',
              style: BrandTypography.title3(color: BrandColors.textPrimary),
            ),
            GestureDetector(
              onTap: () {
                final target = !allAccepted;
                for (int i = 0; i < consents.length; i++) {
                  onConsentChanged(i, target);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: allAccepted ? BrandColors.primaryAction : BrandColors.primaryTint,
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                ),
                child: Text(
                  allAccepted ? 'All Agreed' : 'Agree All',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: allAccepted ? Colors.white : BrandColors.primaryAction,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: BrandColors.background,
            borderRadius: BorderRadius.circular(BrandColors.radiusCard),
            border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
            boxShadow: BrandColors.shadowSubtle,
          ),
          child: Column(
            children: List.generate(consentItems.length, (i) {
              final item = consentItems[i];
              final isChecked = consents[i];
              final isLast = i == consentItems.length - 1;

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: isChecked ? BrandColors.primaryTint : BrandColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(BrandColors.radiusSmall),
                          ),
                          child: Icon(
                            item.icon,
                            size: 18,
                            color: isChecked ? BrandColors.primaryAction : BrandColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: BrandTypography.title3(color: BrandColors.textPrimary)
                                    .copyWith(fontSize: 14),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.description,
                                style: BrandTypography.caption(color: BrandColors.textSecondary)
                                    .copyWith(height: 1.35),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Switch.adaptive(
                          value: isChecked,
                          activeTrackColor: BrandColors.primaryAction,
                          onChanged: (val) => onConsentChanged(i, val),
                        ),
                      ],
                    ),
                  ),
                  if (!isLast)
                    const Divider(
                      height: 1,
                      indent: 66,
                      endIndent: 16,
                      color: BrandColors.borderSubtle,
                    ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }
}
