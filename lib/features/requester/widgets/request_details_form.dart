// ============================================================================
// BloodNorms | request_details_form.dart
// Form inputs for hospital, patient name, contact number, and note
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_text_field.dart';

class RequestDetailsForm extends StatelessWidget {
  final TextEditingController hospitalController;
  final TextEditingController patientController;
  final TextEditingController phoneController;
  final TextEditingController noteController;
  final bool allowCompatible;
  final List<String> nearbyHospitals;
  final ValueChanged<bool> onToggleCompatible;
  final ValueChanged<String> onSelectHospitalChip;

  const RequestDetailsForm({
    super.key,
    required this.hospitalController,
    required this.patientController,
    required this.phoneController,
    required this.noteController,
    required this.allowCompatible,
    this.nearbyHospitals = const [],
    required this.onToggleCompatible,
    required this.onSelectHospitalChip,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          label: 'Hospital Name',
          controller: hospitalController,
          hintText: 'e.g., Apollo Hospital or City General Hospital',
          prefixIcon: Iconsax.hospital,
          inputFormatters: [LengthLimitingTextInputFormatter(120)],
        ),
        if (nearbyHospitals.isNotEmpty) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: nearbyHospitals.map((hosp) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                    onTap: () => onSelectHospitalChip(hosp),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: BrandColors.surfaceSoft,
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusPill,
                        ),
                        border: Border.all(
                          color: BrandColors.borderSubtle,
                          width: 1.0,
                        ),
                      ),
                      child: Text(
                        hosp,
                        style: const TextStyle(
                          fontFamily: BrandTypography.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: BrandColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 20),
        AppTextField(
          label: 'Patient First Name',
          controller: patientController,
          hintText: 'Patient name',
          prefixIcon: Iconsax.user,
          inputFormatters: [LengthLimitingTextInputFormatter(80)],
        ),
        const SizedBox(height: 20),
        AppTextField(
          label: 'Your Mobile Number',
          controller: phoneController,
          keyboardType: TextInputType.phone,
          hintText: '10-digit mobile number',
          prefixIcon: Iconsax.call,
          inputFormatters: [LengthLimitingTextInputFormatter(16)],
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Allow Compatible Blood Groups',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: BrandColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Includes universal donor groups (e.g., O- for anyone)',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 12,
                        color: BrandColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: allowCompatible,
                activeTrackColor: BrandColors.primaryAction,
                onChanged: onToggleCompatible,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppTextField(
          label: 'Optional Note for Donors',
          controller: noteController,
          hintText: 'e.g., Ward number or surgery schedule',
          maxLines: 2,
          inputFormatters: [LengthLimitingTextInputFormatter(240)],
        ),
      ],
    );
  }
}
