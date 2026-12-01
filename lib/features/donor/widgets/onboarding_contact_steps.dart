// ============================================================================
// BloodNorms | onboarding_contact_steps.dart
// Clean, minimalist Phone and Email inputs matching the modern reference UI
// ============================================================================

import 'package:flutter/material.dart';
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
          icon: Icons.verified_user_outlined,
          title: 'WhatsApp Verification',
          description:
              'We verify your mobile number via WhatsApp OTP pass. Zero promotional spam, strictly emergency requests only.',
          badgeText: 'DPDP 2023',
        ),
        const SizedBox(height: 24),
        const Text(
          'Mobile Number',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E232A),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE9ECEF), width: 1.0),
          ),
          child: TextFormField(
            controller: controller,
            keyboardType: TextInputType.phone,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF181C2E),
              letterSpacing: 0.5,
            ),
            decoration: InputDecoration(
              hintText: '98480 12345',
              hintStyle: const TextStyle(
                fontSize: 14,
                color: Color(0xFFADB5BD),
                fontWeight: FontWeight.normal,
              ),
              prefixIcon: Container(
                padding: const EdgeInsets.only(left: 14, right: 10),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.phone_rounded, size: 18, color: Color(0xFF757575)),
                    SizedBox(width: 8),
                    Text(
                      '+91',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF181C2E),
                      ),
                    ),
                    SizedBox(width: 8),
                    Text('|', style: TextStyle(color: Color(0xFFE0E0E0))),
                  ],
                ),
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Emergency requests matching your blood group will be delivered to this WhatsApp number.',
          style: TextStyle(
            fontSize: 12,
            color: Color(0xFF757575),
          ),
        ),
        const SizedBox(height: 20),
        // Clean pill tags matching the job tags in Screenshot 1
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
        color: const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: Color(0xFF495057),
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
          icon: Icons.mark_email_read_outlined,
          title: 'Certificates & Milestones',
          description:
              'Used for annual eligibility reminders, donation milestone badges, and official hospital certificates.',
          badgeText: 'Optional',
        ),
        const SizedBox(height: 24),
        const Text(
          'Email Address',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E232A),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE9ECEF), width: 1.0),
          ),
          child: TextFormField(
            controller: controller,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: Color(0xFF181C2E),
            ),
            decoration: const InputDecoration(
              hintText: 'name@example.com',
              hintStyle: TextStyle(
                fontSize: 14,
                color: Color(0xFFADB5BD),
                fontWeight: FontWeight.normal,
              ),
              prefixIcon: Icon(
                Icons.mail_outline_rounded,
                size: 20,
                color: Color(0xFF757575),
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'We will send your verified donor certificate and milestone rewards here.',
          style: TextStyle(
            fontSize: 12,
            color: Color(0xFF757575),
          ),
        ),
        const SizedBox(height: 20),
        // Grouped info card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE9ECEF), width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F3F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.card_membership_rounded,
                  size: 20,
                  color: Color(0xFF181C2E),
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Automated Certificates',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF181C2E),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Digital certificates are issued after every confirmed blood donation.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF757575),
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
