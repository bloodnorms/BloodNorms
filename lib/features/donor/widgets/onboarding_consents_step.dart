// ============================================================================
// BloodNorms | onboarding_consents_step.dart
// Clean, minimalist consents step matching the modern reference UI
// ============================================================================

import 'package:flutter/material.dart';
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
      icon: Icons.phone_callback_rounded,
      title: 'WhatsApp Emergency Triage',
      description:
          'I agree to receive verified emergency requests and automated response triage via WhatsApp.',
    ),
    ConsentItem(
      icon: Icons.privacy_tip_outlined,
      title: 'Privacy Shield & Contact Reveal',
      description:
          'My phone number is encrypted and only shared with the family after I voluntarily accept a request.',
    ),
    ConsentItem(
      icon: Icons.volunteer_activism_outlined,
      title: '100% Free & Voluntary',
      description:
          'Blood donation is voluntary and free. BloodNorms never asks for money, banking details, or OTPs.',
    ),
    ConsentItem(
      icon: Icons.health_and_safety_outlined,
      title: 'Attending Doctor Check',
      description:
          'The attending medical officer at the blood bank conducts final clinical fitness tests before collection.',
    ),
    ConsentItem(
      icon: Icons.badge_outlined,
      title: 'Age (18–65) & Weight (≥45 kg)',
      description:
          'I confirm that I am between 18 and 65 years old, weigh at least 45 kg, and meet medical criteria.',
    ),
    ConsentItem(
      icon: Icons.delete_sweep_outlined,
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
          icon: Icons.gavel_rounded,
          title: 'Donor Charter & Ethics',
          description:
              'BloodNorms adheres to National Blood Transfusion Council (NBTC) norms and the DPDP Act 2023.',
          badgeText: 'Mandatory',
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Required Consents',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF181C2E),
              ),
            ),
            GestureDetector(
              onTap: () {
                final target = !allAccepted;
                for (int i = 0; i < consents.length; i++) {
                  onConsentChanged(i, target);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: allAccepted ? const Color(0xFF181C2E) : const Color(0xFFF1F3F5),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  allAccepted ? 'All Agreed' : 'Agree All',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: allAccepted ? Colors.white : const Color(0xFF181C2E),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Grouped section container matching Screenshot 2's grouped cards
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE9ECEF), width: 1.0),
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
                            color: isChecked ? const Color(0xFFFEECEC) : const Color(0xFFF8F9FA),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            item.icon,
                            size: 18,
                            color: isChecked ? const Color(0xFFE53935) : const Color(0xFF757575),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF181C2E),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.description,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF757575),
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Switch(
                          value: isChecked,
                          activeThumbColor: const Color(0xFF181C2E),
                          activeTrackColor: const Color(0xFFE0E0E0),
                          inactiveThumbColor: const Color(0xFFBDBDBD),
                          inactiveTrackColor: const Color(0xFFF1F3F5),
                          onChanged: (val) => onConsentChanged(i, val),
                        ),
                      ],
                    ),
                  ),
                  if (!isLast)
                    const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: Color(0xFFF1F3F5),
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
