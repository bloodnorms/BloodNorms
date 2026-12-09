// ============================================================================
// BloodNorms | onboarding_health_step.dart
// Fast 1-screen gender-aware Rapid Health Quick-Check checklist
// Excludes pregnancy/breastfeeding for male donors; lets healthy donors pass in 1 tap.
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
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
      icon: Iconsax.health,
    ),
    HealthQuestionItem(
      storageIndex: 1,
      label:
          'Acute illness in last 4 weeks (jaundice, malaria, dengue, typhoid)',
      icon: Iconsax.health,
    ),
    HealthQuestionItem(
      storageIndex: 2,
      label: 'Currently taking antibiotics or steroids',
      icon: Iconsax.health,
    ),
    HealthQuestionItem(
      storageIndex: 3,
      label:
          'Vaccination in past 4 weeks, or major surgery/dental work in 6 months',
      icon: Iconsax.health,
    ),
    HealthQuestionItem(
      storageIndex: 4,
      label: 'Tattoo, body piercing, or acupuncture in past 6 months',
      icon: Iconsax.edit_2,
    ),
    HealthQuestionItem(
      storageIndex: 5,
      label: 'Alcohol consumed in the past 24 hours',
      icon: Iconsax.forbidden_2,
    ),
    HealthQuestionItem(
      storageIndex: 6,
      label: 'Currently pregnant or breastfeeding an infant',
      icon: Iconsax.heart,
      femaleOnly: true,
    ),
    HealthQuestionItem(
      storageIndex: 7,
      label:
          'Heart, kidney, epilepsy, or bleeding disorder, or high-risk endemic travel',
      icon: Iconsax.heart,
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
        .where(
          (q) =>
              q.storageIndex < healthClearList.length &&
              !healthClearList[q.storageIndex],
        )
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: Iconsax.heart,
          title: 'Fast 1-Screen Health Check',
          description:
              'Tap an item ONLY if it currently applies to you. If none apply, tap All Clear below or Continue.',
          badgeText: 'Quick-Check',
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Health Quick-Check',
              style: BrandTypography.title3(color: BrandColors.textPrimary),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: flaggedCount == 0
                    ? BrandColors.statusSuccessTint
                    : BrandColors.primaryTint,
                borderRadius: BorderRadius.circular(BrandColors.radiusPill),
              ),
              child: Text(
                flaggedCount == 0
                    ? '${visibleQuestions.length} checks · All clear'
                    : '$flaggedCount flagged (paused)',
                style: TextStyle(
                  fontFamily: BrandTypography.fontFamily,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: flaggedCount == 0
                      ? BrandColors.statusSuccess
                      : BrandColors.primaryAction,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: BrandColors.background,
            borderRadius: BorderRadius.circular(BrandColors.radiusCard),
            border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
            boxShadow: BrandColors.shadowSubtle,
          ),
          child: Column(
            children: visibleQuestions.asMap().entries.map((entry) {
              final i = entry.key;
              final item = entry.value;
              final isClear =
                  item.storageIndex >= healthClearList.length ||
                  healthClearList[item.storageIndex];
              final hasIssue = !isClear;

              return Column(
                children: [
                  InkWell(
                    onTap: () => onToggleItem(item.storageIndex, !isClear),
                    borderRadius: BorderRadius.vertical(
                      top: i == 0
                          ? const Radius.circular(BrandColors.radiusCard)
                          : Radius.zero,
                      bottom: i == visibleQuestions.length - 1
                          ? const Radius.circular(BrandColors.radiusCard)
                          : Radius.zero,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: hasIssue
                                  ? BrandColors.primaryTint
                                  : BrandColors.surfaceSoft,
                              borderRadius: BorderRadius.circular(
                                BrandColors.radiusSmall,
                              ),
                            ),
                            child: Icon(
                              item.icon,
                              size: 18,
                              color: hasIssue
                                  ? BrandColors.primaryAction
                                  : BrandColors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.label,
                              style: TextStyle(
                                fontFamily: BrandTypography.fontFamily,
                                fontSize: 13,
                                fontWeight: hasIssue
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: hasIssue
                                    ? BrandColors.primaryDark
                                    : BrandColors.textPrimary,
                                height: 1.35,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            hasIssue
                                ? Iconsax.warning_2
                                : Iconsax.tick_circle,
                            size: 20,
                            color: hasIssue
                                ? BrandColors.primaryAction
                                : BrandColors.statusSuccess,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (i < visibleQuestions.length - 1)
                    const Divider(
                      height: 1,
                      indent: 64,
                      color: BrandColors.borderSubtle,
                    ),
                ],
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: BrandColors.statusSuccess,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BrandColors.radiusButton),
              ),
            ),
            onPressed: onConfirmAllClear,
            icon: const Icon(Iconsax.verify5, size: 19),
            label: const Text(
              'None Apply — I Am Healthy & Fit',
              style: TextStyle(
                fontFamily: BrandTypography.fontFamily,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
