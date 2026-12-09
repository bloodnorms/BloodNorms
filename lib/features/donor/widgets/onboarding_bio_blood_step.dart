// ============================================================================
// BloodNorms | onboarding_bio_blood_step.dart
// iOS Crimson Bio Details & Blood Group Selection
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import 'onboarding_assist_card.dart';

/// Step 3: Bio Details (Name, Gender, Age, and Weight)
class OnboardingBioStep extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController ageController;
  final TextEditingController weightController;
  final String gender;
  final ValueChanged<String> onGenderChanged;

  const OnboardingBioStep({
    super.key,
    required this.nameController,
    required this.ageController,
    required this.weightController,
    required this.gender,
    required this.onGenderChanged,
  });

  static const List<({String code, String label, IconData icon})>
  _genderOptions = [
    (code: 'male', label: 'Male', icon: Iconsax.user5),
    (code: 'female', label: 'Female', icon: Iconsax.user5),
    (code: 'other', label: 'Other', icon: Iconsax.user),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: Iconsax.user_add5,
          title: 'Rule BR-01: Donor Profile & Eligibility',
          description:
              'Donors must be aged 18–65 and weigh at least 45 kg. Your gender ensures the quick health check only asks relevant questions.',
          badgeText: 'Medical Rule',
        ),
        const SizedBox(height: 24),
        Text(
          'Full Name',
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
            controller: nameController,
            textCapitalization: TextCapitalization.words,
            style: BrandTypography.body(
              color: BrandColors.textPrimary,
            ).copyWith(fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: 'e.g. Ramesh Varma',
              hintStyle: BrandTypography.body(color: BrandColors.textMuted),
              prefixIcon: const Icon(
                Iconsax.user,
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
        const SizedBox(height: 6),
        Text(
          'As printed on your government ID or blood bank card',
          style: BrandTypography.caption(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 20),
        Text(
          'Gender',
          style: BrandTypography.fieldLabel(color: BrandColors.textPrimary),
        ),
        const SizedBox(height: 10),
        Row(
          children: _genderOptions.map((opt) {
            final isSel = gender.toLowerCase() == opt.code;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: opt.code == 'other' ? 0 : 8),
                child: GestureDetector(
                  onTap: () => onGenderChanged(opt.code),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: isSel
                          ? BrandColors.primaryAction
                          : BrandColors.background,
                      borderRadius: BorderRadius.circular(
                        BrandColors.radiusButton,
                      ),
                      border: Border.all(
                        color: isSel
                            ? BrandColors.primaryAction
                            : BrandColors.borderSubtle,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          opt.icon,
                          size: 17,
                          color: isSel
                              ? Colors.white
                              : BrandColors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          opt.label,
                          style: TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 13,
                            fontWeight: isSel
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSel
                                ? Colors.white
                                : BrandColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Age (Years)',
                    style: BrandTypography.fieldLabel(
                      color: BrandColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: BrandColors.background,
                      borderRadius: BorderRadius.circular(
                        BrandColors.radiusButton,
                      ),
                      border: Border.all(
                        color: BrandColors.borderSubtle,
                        width: 1.0,
                      ),
                    ),
                    child: TextFormField(
                      controller: ageController,
                      keyboardType: TextInputType.number,
                      style: BrandTypography.body(
                        color: BrandColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'e.g. 25',
                        hintStyle: BrandTypography.body(
                          color: BrandColors.textMuted,
                        ),
                        suffixText: 'yrs  ',
                        suffixStyle: BrandTypography.caption(
                          color: BrandColors.textSecondary,
                        ).copyWith(fontWeight: FontWeight.w600),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Weight (kg)',
                    style: BrandTypography.fieldLabel(
                      color: BrandColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: BrandColors.background,
                      borderRadius: BorderRadius.circular(
                        BrandColors.radiusButton,
                      ),
                      border: Border.all(
                        color: BrandColors.borderSubtle,
                        width: 1.0,
                      ),
                    ),
                    child: TextFormField(
                      controller: weightController,
                      keyboardType: TextInputType.number,
                      style: BrandTypography.body(
                        color: BrandColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'e.g. 65',
                        hintStyle: BrandTypography.body(
                          color: BrandColors.textMuted,
                        ),
                        suffixText: 'kg  ',
                        suffixStyle: BrandTypography.caption(
                          color: BrandColors.textSecondary,
                        ).copyWith(fontWeight: FontWeight.w600),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Age 18–65 yrs & minimum 45 kg required per clinical norms',
          style: BrandTypography.caption(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 24),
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
                  color: BrandColors.statusSuccessTint,
                  borderRadius: BorderRadius.circular(BrandColors.radiusSmall),
                ),
                child: const Icon(
                  Iconsax.verify5,
                  size: 20,
                  color: BrandColors.statusSuccess,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Standard Whole Blood Donation',
                      style: BrandTypography.title3(
                        color: BrandColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '45–55 kg donors donate 350ml; donors above 55 kg donate 450ml units safely.',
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

/// Step 4: Blood Group Selection & Platelets Opt-in
class OnboardingBloodStep extends StatelessWidget {
  final BloodGroup? bloodGroup;
  final bool plateletsWilling;
  final ValueChanged<BloodGroup> onBloodGroupSelected;
  final ValueChanged<bool> onPlateletsChanged;

  const OnboardingBloodStep({
    super.key,
    required this.bloodGroup,
    required this.plateletsWilling,
    required this.onBloodGroupSelected,
    required this.onPlateletsChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: Iconsax.drop,
          title: 'Blood Group Matching',
          description:
              'Select your blood group. You can also opt-in for apheresis platelet donations to help critical patients.',
          badgeText: 'Live Matching',
        ),
        const SizedBox(height: 24),
        Text(
          'Blood Group',
          style: BrandTypography.fieldLabel(color: BrandColors.textPrimary),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: BloodGroup.values.map((bg) {
            final isSelected = bloodGroup == bg;
            return GestureDetector(
              onTap: () => onBloodGroupSelected(bg),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? BrandColors.primaryAction
                      : BrandColors.background,
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                  border: Border.all(
                    color: isSelected
                        ? BrandColors.primaryAction
                        : BrandColors.borderSubtle,
                  ),
                ),
                child: Text(
                  bg.label,
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : BrandColors.textPrimary,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: BrandColors.background,
            borderRadius: BorderRadius.circular(BrandColors.radiusCard),
            border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: BrandColors.primaryTint,
                  borderRadius: BorderRadius.circular(BrandColors.radiusSmall),
                ),
                child: const Icon(
                  Iconsax.drop,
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
                      'Willing for Platelets (Apheresis)?',
                      style: BrandTypography.title3(
                        color: BrandColors.textPrimary,
                      ).copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Platelets take 60–90 mins at blood centres. Critical for dengue, cancer, and surgery cases.',
                      style: BrandTypography.caption(
                        color: BrandColors.textSecondary,
                      ).copyWith(height: 1.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch.adaptive(
                value: plateletsWilling,
                activeTrackColor: BrandColors.primaryAction,
                onChanged: onPlateletsChanged,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
