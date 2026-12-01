// ============================================================================
// BloodNorms | onboarding_location_step.dart
// Clean, minimalist Location & Travel Radius Step matching the reference UI
// ============================================================================

import 'package:flutter/material.dart';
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
          icon: Icons.explore_outlined,
          title: 'Emergency Travel Range',
          description:
              'BloodNorms works across all of India. Alerts are geo-filtered within your chosen radius.',
          badgeText: 'Pan-India GPS',
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'City / Town',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E232A),
              ),
            ),
            TextButton.icon(
              onPressed: isDetectingGps ? null : onDetectGps,
              icon: isDetectingGps
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFE53935)),
                    )
                  : const Icon(Icons.my_location_rounded, size: 16, color: Color(0xFFE53935)),
              label: Text(
                isDetectingGps ? 'Locating...' : 'Use GPS',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFE53935),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE9ECEF), width: 1.0),
          ),
          child: TextFormField(
            controller: cityController,
            textCapitalization: TextCapitalization.words,
            onChanged: onCityChanged,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF181C2E),
            ),
            decoration: const InputDecoration(
              hintText: 'Enter any city or town (e.g. Tirupati, Pune, Vizag)',
              hintStyle: TextStyle(
                fontSize: 14,
                color: Color(0xFFADB5BD),
                fontWeight: FontWeight.normal,
              ),
              prefixIcon: Icon(
                Icons.location_city_rounded,
                size: 20,
                color: Color(0xFF757575),
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isSel ? const Color(0xFF181C2E) : const Color(0xFFF1F3F5),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  c,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                    color: isSel ? Colors.white : const Color(0xFF495057),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        const Text(
          'Area / Locality / Pincode',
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
            controller: areaController,
            textCapitalization: TextCapitalization.words,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF181C2E),
            ),
            decoration: const InputDecoration(
              hintText: 'e.g. MVP Colony, Danavaipeta, or 530017',
              hintStyle: TextStyle(
                fontSize: 14,
                color: Color(0xFFADB5BD),
                fontWeight: FontWeight.normal,
              ),
              prefixIcon: Icon(
                Icons.location_on_outlined,
                size: 20,
                color: Color(0xFF757575),
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (currentCity.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F3F5),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.my_location_rounded,
                  size: 15,
                  color: Color(0xFF181C2E),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Live Radar: Auto-mapped to $currentCity coordinates',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF495057),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 24),
        const Text(
          'Maximum Travel Radius',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E232A),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Emergency requests outside this radius will not disturb you.',
          style: TextStyle(
            fontSize: 12,
            color: Color(0xFF757575),
          ),
        ),
        const SizedBox(height: 12),
        // Pill chips matching Bathrooms: 1+ Bath, 2+ Bath from Screenshot 2
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: travelOptions.map((km) {
            final isSel = travelLimitKm == km;
            return GestureDetector(
              onTap: () => onTravelLimitChanged(km),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                decoration: BoxDecoration(
                  color: isSel ? const Color(0xFF181C2E) : const Color(0xFFF1F3F5),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$km KM',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                    color: isSel ? Colors.white : const Color(0xFF495057),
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
