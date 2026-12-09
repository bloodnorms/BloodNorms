// ============================================================================
// BloodNorms | onboarding_location_step.dart
// iOS Crimson Location & Travel Radius Step
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import 'onboarding_assist_card.dart';

class OnboardingLocationStep extends StatelessWidget {
  final TextEditingController cityController;
  final TextEditingController areaController;
  final int travelLimitKm;
  final bool isDetectingGps;
  final VoidCallback onDetectGps;
  final ValueChanged<String> onCityChanged;
  final ValueChanged<int> onTravelLimitChanged;

  const OnboardingLocationStep({
    super.key,
    required this.cityController,
    required this.areaController,
    required this.travelLimitKm,
    this.isDetectingGps = false,
    required this.onDetectGps,
    required this.onCityChanged,
    required this.onTravelLimitChanged,
  });

  static const List<int> travelOptions = [3, 5, 10, 25, 50, 100];
  static const List<String> quickCities = [
    'Visakhapatnam',
    'Vijayawada',
    'Rajahmundry',
    'Hyderabad',
    'Bengaluru',
    'Chennai',
    'Mumbai',
    'Delhi',
  ];

  @override
  Widget build(BuildContext context) {
    final currentCity = cityController.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: Iconsax.discover5,
          title: 'Emergency Travel Range',
          description:
              'BloodNorms works across all of India. Alerts are geo-filtered within your chosen radius.',
          badgeText: 'Pan-India GPS',
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'City / Town',
              style: BrandTypography.fieldLabel(color: BrandColors.textPrimary),
            ),
            TextButton.icon(
              onPressed: isDetectingGps ? null : onDetectGps,
              icon: isDetectingGps
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: BrandColors.primaryAction,
                      ),
                    )
                  : const Icon(
                      Iconsax.location,
                      size: 15,
                      color: BrandColors.primaryAction,
                    ),
              label: Text(
                isDetectingGps ? 'Locating...' : 'Use GPS',
                style: const TextStyle(
                  fontFamily: BrandTypography.fontFamily,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: BrandColors.primaryAction,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: BrandColors.background,
            borderRadius: BorderRadius.circular(BrandColors.radiusButton),
            border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
          ),
          child: TextFormField(
            controller: cityController,
            textCapitalization: TextCapitalization.words,
            onChanged: onCityChanged,
            style: BrandTypography.body(
              color: BrandColors.textPrimary,
            ).copyWith(fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: 'Enter any city or town (e.g. Tirupati, Pune, Vizag)',
              hintStyle: BrandTypography.body(color: BrandColors.textMuted),
              prefixIcon: const Icon(
                Iconsax.building_4,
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
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: quickCities.map((c) {
            final isSel = currentCity.toLowerCase() == c.toLowerCase();
            return GestureDetector(
              onTap: () {
                cityController.text = c;
                onCityChanged(c);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSel
                      ? BrandColors.primaryAction
                      : BrandColors.background,
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                  border: Border.all(
                    color: isSel
                        ? BrandColors.primaryAction
                        : BrandColors.borderSubtle,
                  ),
                ),
                child: Text(
                  c,
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 12,
                    fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                    color: isSel ? Colors.white : BrandColors.textPrimary,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        Text(
          'Area / Locality / Pincode',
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
            controller: areaController,
            textCapitalization: TextCapitalization.words,
            style: BrandTypography.body(
              color: BrandColors.textPrimary,
            ).copyWith(fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: 'e.g. MVP Colony, Danavaipeta, or 530017',
              hintStyle: BrandTypography.body(color: BrandColors.textMuted),
              prefixIcon: const Icon(
                Iconsax.location,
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
        const SizedBox(height: 10),
        if (currentCity.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: BrandColors.primaryTint,
              borderRadius: BorderRadius.circular(BrandColors.radiusPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Iconsax.location,
                  size: 14,
                  color: BrandColors.primaryAction,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Live Radar: Will geocode $currentCity on save',
                    style: const TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontSize: 12,
                      color: BrandColors.primaryAction,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 24),
        Text(
          'Maximum Travel Radius',
          style: BrandTypography.fieldLabel(color: BrandColors.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          'Emergency requests outside this radius will not disturb you.',
          style: BrandTypography.caption(color: BrandColors.textSecondary),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: travelOptions.map((km) {
            final isSel = travelLimitKm == km;
            return GestureDetector(
              onTap: () => onTravelLimitChanged(km),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: isSel
                      ? BrandColors.primaryAction
                      : BrandColors.background,
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                  border: Border.all(
                    color: isSel
                        ? BrandColors.primaryAction
                        : BrandColors.borderSubtle,
                  ),
                ),
                child: Text(
                  '$km KM',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 13,
                    fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                    color: isSel ? Colors.white : BrandColors.textPrimary,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
