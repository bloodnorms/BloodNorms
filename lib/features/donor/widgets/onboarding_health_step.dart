// ============================================================================
// BloodNorms | onboarding_health_step.dart
// Fast 1-screen gender-aware Rapid Health Quick-Check checklist
// Excludes pregnancy/breastfeeding for male donors; lets healthy donors pass in 1 tap.
// ============================================================================

import 'package:flutter/material.dart';
import 'onboarding_assist_card.dart';

class HealthQuestionItem {
  final int storageIndex;
  final String label;
  final IconData icon;
  final bool femaleOnly;

  const HealthQuestionItem({
    required this.storageIndex,
    required this.label,
    required this.icon,
    this.femaleOnly = false,
  });
}

class OnboardingHealthStep extends StatelessWidget {
  final String gender;
  final List<bool> healthClearList;
  final void Function(int storageIndex, bool isClear) onToggleItem;
  final VoidCallback onConfirmAllClear;

  const OnboardingHealthStep({
    super.key,
    required this.gender,
    required this.healthClearList,
    required this.onToggleItem,
    required this.onConfirmAllClear,
  });

  static const List<HealthQuestionItem> allQuestions = [
    HealthQuestionItem(
      storageIndex: 0,
      label: 'Fever, persistent cough, or active cold today',
      icon: Icons.thermostat_outlined,
    ),
    HealthQuestionItem(
      storageIndex: 1,
      label: 'Acute illness in last 4 weeks (jaundice, malaria, dengue, typhoid)',
      icon: Icons.coronavirus_outlined,
    ),
    HealthQuestionItem(
      storageIndex: 2,
      label: 'Currently taking antibiotics or steroids',
      icon: Icons.medication_outlined,
    ),
    HealthQuestionItem(
      storageIndex: 3,
      label: 'Vaccination in past 4 weeks, or major surgery/dental work in 6 months',
      icon: Icons.vaccines_outlined,
    ),
    HealthQuestionItem(
      storageIndex: 4,
      label: 'Tattoo, body piercing, or acupuncture in past 6 months',
      icon: Icons.brush_outlined,
    ),
    HealthQuestionItem(
      storageIndex: 5,
      label: 'Alcohol consumed in the past 24 hours',
      icon: Icons.no_drinks_outlined,
    ),
    HealthQuestionItem(
      storageIndex: 6,
      label: 'Currently pregnant or breastfeeding an infant',
      icon: Icons.child_care_outlined,
      femaleOnly: true,
    ),
    HealthQuestionItem(
      storageIndex: 7,
      label: 'Heart, kidney, epilepsy, or bleeding disorder, or high-risk endemic travel',
      icon: Icons.favorite_border_rounded,
    ),
  ];

  static List<HealthQuestionItem> questionsForGender(String gender) {
    final isFemale = gender.trim().toLowerCase() == 'female';
    return allQuestions.where((q) => !q.femaleOnly || isFemale).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visibleQuestions = questionsForGender(gender);
    final flaggedCount = visibleQuestions
        .where((q) => q.storageIndex < healthClearList.length && !healthClearList[q.storageIndex])
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: Icons.health_and_safety_outlined,
          title: 'Fast 1-Screen Health Check',
          description:
              'Tap an item ONLY if it currently applies to you. If none apply, tap All Clear below or Continue.',
          badgeText: 'Quick-Check',
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Health Quick-Check',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF181C2E),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: flaggedCount == 0 ? const Color(0xFFE8F8F0) : const Color(0xFFFEECEC),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                flaggedCount == 0
                    ? '${visibleQuestions.length} checks · All clear'
                    : '$flaggedCount flagged (paused)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: flaggedCount == 0 ? const Color(0xFF008A4B) : const Color(0xFFE53935),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE9ECEF), width: 1.0),
          ),
          child: Column(
            children: visibleQuestions.asMap().entries.map((entry) {
              final i = entry.key;
              final item = entry.value;
              final isClear = item.storageIndex >= healthClearList.length ||
                  healthClearList[item.storageIndex];
              final hasIssue = !isClear;

              return Column(
                children: [
                  InkWell(
                    onTap: () => onToggleItem(item.storageIndex, !isClear),
                    borderRadius: BorderRadius.vertical(
                      top: i == 0 ? const Radius.circular(18) : Radius.zero,
                      bottom: i == visibleQuestions.length - 1 ? const Radius.circular(18) : Radius.zero,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: hasIssue ? const Color(0xFFFEECEC) : const Color(0xFFF1F3F5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              item.icon,
                              size: 18,
                              color: hasIssue ? const Color(0xFFE53935) : const Color(0xFF495057),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: hasIssue ? FontWeight.w600 : FontWeight.w500,
                                color: hasIssue ? const Color(0xFFB71C1C) : const Color(0xFF181C2E),
                                height: 1.35,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            hasIssue
                                ? Icons.warning_amber_rounded
                                : Icons.check_circle_rounded,
                            size: 20,
                            color: hasIssue
                                ? const Color(0xFFE53935)
                                : const Color(0xFF00BA66),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (i < visibleQuestions.length - 1)
                    const Divider(height: 1, indent: 64, color: Color(0xFFF1F3F5)),
                ],
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00BA66),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: onConfirmAllClear,
            icon: const Icon(Icons.verified_rounded, size: 19),
            label: const Text(
              'None Apply — I Am Healthy & Fit',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}
