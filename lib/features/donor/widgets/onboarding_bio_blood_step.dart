// ============================================================================
// BloodNorms | onboarding_bio_blood_step.dart
// Clean, minimalist Bio Details & Blood Group Selection matching the reference UI
// ============================================================================

import 'package:flutter/material.dart';
import '../../../../../shared/constants/blood_groups.dart';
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

  static const List<({String code, String label, IconData icon})> _genderOptions = [
    (code: 'male', label: 'Male', icon: Icons.male_rounded),
    (code: 'female', label: 'Female', icon: Icons.female_rounded),
    (code: 'other', label: 'Other', icon: Icons.transgender_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: Icons.monitor_weight_outlined,
          title: 'Rule BR-01: Donor Profile & Eligibility',
          description:
              'Donors must be aged 18–65 and weigh at least 45 kg. Your gender ensures the quick health check only asks relevant questions.',
          badgeText: 'Medical Rule',
        ),
        const SizedBox(height: 24),
        const Text(
          'Full Name',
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
            controller: nameController,
            textCapitalization: TextCapitalization.words,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF181C2E),
            ),
            decoration: const InputDecoration(
              hintText: 'e.g. Ramesh Varma',
              hintStyle: TextStyle(
                fontSize: 14,
                color: Color(0xFFADB5BD),
                fontWeight: FontWeight.normal,
              ),
              prefixIcon: Icon(
                Icons.person_outline_rounded,
                size: 20,
                color: Color(0xFF757575),
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'As printed on your government ID or blood bank card',
          style: TextStyle(fontSize: 12, color: Color(0xFF757575)),
        ),
        const SizedBox(height: 20),
        const Text(
          'Gender',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E232A),
          ),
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
                      color: isSel ? const Color(0xFF181C2E) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSel ? const Color(0xFF181C2E) : const Color(0xFFE9ECEF),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          opt.icon,
                          size: 17,
                          color: isSel ? Colors.white : const Color(0xFF495057),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          opt.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                            color: isSel ? Colors.white : const Color(0xFF495057),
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
                  const Text(
                    'Age (Years)',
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
                      controller: ageController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF181C2E),
                      ),
                      decoration: const InputDecoration(
                        hintText: 'e.g. 25',
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: Color(0xFFADB5BD),
                          fontWeight: FontWeight.normal,
                        ),
                        suffixText: 'yrs  ',
                        suffixStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF181C2E),
                        ),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
                  const Text(
                    'Weight (kg)',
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
                      controller: weightController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF181C2E),
                      ),
                      decoration: const InputDecoration(
                        hintText: 'e.g. 65',
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: Color(0xFFADB5BD),
                          fontWeight: FontWeight.normal,
                        ),
                        suffixText: 'kg  ',
                        suffixStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF181C2E),
                        ),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Age 18–65 yrs & minimum 45 kg required per clinical norms',
          style: TextStyle(fontSize: 12, color: Color(0xFF757575)),
        ),
        const SizedBox(height: 24),
        // Clean info card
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
                  Icons.check_circle_outline_rounded,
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
                      'Standard Whole Blood Donation',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF181C2E),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '45–55 kg donors donate 350ml; donors above 55 kg donate 450ml units safely.',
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
          icon: Icons.bloodtype_outlined,
          title: 'Blood Group Matching',
          description:
              'Select your blood group. You can also opt-in for apheresis platelet donations to help critical patients.',
          badgeText: 'Live Matching',
        ),
        const SizedBox(height: 24),
        const Text(
          'Blood Group',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E232A),
          ),
        ),
        const SizedBox(height: 12),
        // Pill chips matching the exact Property Type / Occupancy chips in Screenshot 2
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: BloodGroup.values.map((bg) {
            final isSelected = bloodGroup == bg;
            return GestureDetector(
              onTap: () => onBloodGroupSelected(bg),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF181C2E) : const Color(0xFFF1F3F5),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  bg.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? Colors.white : const Color(0xFF495057),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 24),
        // Platelets Apheresis Opt-in Card
        Container(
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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEECEC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.water_drop_outlined,
                  size: 20,
                  color: Color(0xFFE53935),
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Willing for Platelets (Apheresis)?',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF181C2E),
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Platelets take 60–90 mins at blood centres. Critical for dengue, cancer, and surgery cases.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF757575),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: plateletsWilling,
                activeThumbColor: const Color(0xFF181C2E),
                activeTrackColor: const Color(0xFFE0E0E0),
                inactiveThumbColor: const Color(0xFFBDBDBD),
                inactiveTrackColor: const Color(0xFFF1F3F5),
                onChanged: onPlateletsChanged,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
