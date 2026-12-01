// ============================================================================
// BloodNorms | onboarding_health_step.dart
// Clean, minimalist Rapid Health Screening Step matching the modern reference UI
// ============================================================================

import 'package:flutter/material.dart';
import 'onboarding_assist_card.dart';

class OnboardingHealthStep extends StatelessWidget {
  final int healthIndex;
  final List<String> questions;
  final VoidCallback onAnswer;
  final ValueChanged<bool>? onDecision;
  final VoidCallback? onPrevious;

  const OnboardingHealthStep({
    super.key,
    required this.healthIndex,
    this.questions = standardHealthQuestions,
    required this.onAnswer,
    this.onDecision,
    this.onPrevious,
  });

  static const List<String> standardHealthQuestions = [
    'Do you have a fever, persistent cough, or active cold today?',
    'Any acute viral illness in the past 4 weeks (jaundice, malaria, dengue, typhoid)?',
    'Are you currently taking any prescription antibiotics or steroids?',
    'Have you received any vaccine in the past 4 weeks?',
    'Any major surgery or dental extraction in the past 6 months?',
    'Any tattoo, body piercing, or acupuncture in the past 6 months?',
    'Are you pregnant or currently breastfeeding an infant?',
    'Have you consumed alcohol in the past 24 hours?',
    'Any history of chronic heart, kidney, epilepsy, or bleeding disorders?',
    'Have you travelled to a high-risk endemic zone in the last 30 days?',
  ];

  static const List<IconData> questionIcons = [
    Icons.thermostat_outlined,
    Icons.coronavirus_outlined,
    Icons.medication_outlined,
    Icons.vaccines_outlined,
    Icons.healing_outlined,
    Icons.brush_outlined,
    Icons.child_care_outlined,
    Icons.no_drinks_outlined,
    Icons.favorite_border_rounded,
    Icons.flight_takeoff_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final currentQ = questions[healthIndex.clamp(0, questions.length - 1)];
    final currentIcon = questionIcons[healthIndex.clamp(0, questionIcons.length - 1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: Icons.health_and_safety_outlined,
          title: 'Rule BR-15: Clinical Safety',
          description:
              'Answers are encrypted and evaluated against National Blood Transfusion Council (NBTC) donor deferral criteria.',
          badgeText: 'Encrypted',
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Health Quick-Check',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF181C2E),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Question ${healthIndex + 1} of ${questions.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFE53935),
                  ),
                ),
              ],
            ),
            if (healthIndex > 0 && onPrevious != null)
              GestureDetector(
                onTap: onPrevious,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F3F5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.undo_rounded, size: 14, color: Color(0xFF181C2E)),
                      SizedBox(width: 4),
                      Text(
                        'Previous',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF181C2E),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        // Progress bar
        Row(
          children: List.generate(questions.length, (i) {
            final isCompleted = i < healthIndex;
            final isCurrent = i == healthIndex;
            return Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 4,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: isCurrent
                      ? const Color(0xFF181C2E)
                      : isCompleted
                          ? const Color(0xFF181C2E).withValues(alpha: 0.3)
                          : const Color(0xFFE9ECEF),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 20),
        // Question Container Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE9ECEF), width: 1.0),
          ),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEECEC),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  currentIcon,
                  size: 26,
                  color: const Color(0xFFE53935),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                currentQ,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF181C2E),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'A temporary deferral protects both you and the patient receiving blood.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF757575),
                ),
              ),
              const SizedBox(height: 28),
              // Dual action buttons matching Screenshot 2's bottom buttons style
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF181C2E),
                        side: const BorderSide(color: Color(0xFFE0E0E0), width: 1.5),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        onDecision?.call(true);
                        onAnswer();
                      },
                      child: const Text(
                        'No (Healthy)',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF181C2E),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        onDecision?.call(false);
                        onAnswer();
                      },
                      child: const Text(
                        'Yes',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
