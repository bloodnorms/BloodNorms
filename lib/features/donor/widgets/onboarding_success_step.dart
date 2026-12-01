// ============================================================================
// BloodNorms | onboarding_success_step.dart
// Clean, minimalist Celebration Screen matching the modern reference UI
// ============================================================================

import 'package:flutter/material.dart';

class OnboardingSuccessStep extends StatelessWidget {
  final String? bloodGroup;
  final String? city;
  final int? travelLimitKm;

  const OnboardingSuccessStep({
    super.key,
    this.bloodGroup,
    this.city,
    this.travelLimitKm,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 16),
          // Clean Hero Badge with pastel container
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: const Color(0xFFFEECEC),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Center(
              child: Icon(
                Icons.volunteer_activism_rounded,
                size: 42,
                color: Color(0xFFE53935),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'YOU ARE ACTIVE! 🎉',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF181C2E),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Your donor pass has been issued and linked to the regional network. You will be alerted only for genuine emergency needs.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF757575),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          // Summary Card matching Screenshot 2's clean rounded white card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE9ECEF), width: 1.0),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem(
                  label: 'Blood Group',
                  value: bloodGroup ?? 'Verified',
                  icon: Icons.bloodtype_rounded,
                ),
                Container(
                  width: 1,
                  height: 36,
                  color: const Color(0xFFE9ECEF),
                ),
                _buildSummaryItem(
                  label: 'Base City',
                  value: (city != null && city!.trim().isNotEmpty) ? city! : 'Verified',
                  icon: Icons.location_city_rounded,
                ),
                Container(
                  width: 1,
                  height: 36,
                  color: const Color(0xFFE9ECEF),
                ),
                _buildSummaryItem(
                  label: 'Radius',
                  value: '${travelLimitKm ?? 10} KM',
                  icon: Icons.radar_rounded,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 3 Feature Cards matching Screenshot 1's clean job cards style
          _buildFeatureCard(
            icon: Icons.notifications_active_outlined,
            title: 'Smart Emergency Radar',
            description:
                'Instant alerts via WhatsApp when nearby hospitals or families require your matching blood group.',
          ),
          const SizedBox(height: 12),
          _buildFeatureCard(
            icon: Icons.security_outlined,
            title: 'Privacy-Shield Protected',
            description:
                'Your phone number is strictly private and never shared unless you accept a specific request.',
          ),
          const SizedBox(height: 12),
          _buildFeatureCard(
            icon: Icons.military_tech_outlined,
            title: 'Lifesaver Milestone Badges',
            description:
                'Earn Bronze Hero, Silver Guardian, and Gold Lifesaver recognition with digital certificates.',
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Column(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF181C2E)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Color(0xFF181C2E),
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF757575),
          ),
        ),
      ],
    );
  }

  Widget _buildFeatureCard({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE9ECEF), width: 1.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F3F5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 20, color: const Color(0xFF181C2E)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF181C2E),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF757575),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
