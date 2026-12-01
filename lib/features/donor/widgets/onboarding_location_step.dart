// ============================================================================
// BloodNorms | onboarding_location_step.dart
// Clean, minimalist Location & Travel Radius Step matching the reference UI
// ============================================================================

import 'package:flutter/material.dart';
import 'onboarding_assist_card.dart';

class OnboardingLocationStep extends StatelessWidget {
  final String selectedCity;
  final TextEditingController areaController;
  final int travelLimitKm;
  final ValueChanged<String> onCityChanged;
  final ValueChanged<int> onTravelLimitChanged;

  const OnboardingLocationStep({
    super.key,
    required this.selectedCity,
    required this.areaController,
    required this.travelLimitKm,
    required this.onCityChanged,
    required this.onTravelLimitChanged,
  });

  static const List<int> travelOptions = [3, 5, 10, 25, 50, 100];
  static const List<String> cities = [
    'Hyderabad',
    'Bengaluru',
    'Chennai',
    'Mumbai',
    'Delhi',
    'Visakhapatnam',
    'Vijayawada',
    'Rajahmundry',
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Md3AssistCard(
          icon: Icons.explore_outlined,
          title: 'Emergency Travel Range',
          description:
              'BloodNorms filters alerts by geo-distance. You will never receive notifications outside your chosen travel limit.',
          badgeText: 'Geo-Targeted',
        ),
        const SizedBox(height: 24),
        const Text(
          'Primary City',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E232A),
          ),
        ),
        const SizedBox(height: 10),
        // Pill chips matching the exact Property Type chips in Screenshot 2
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: cities.map((c) {
            final isSel = selectedCity.toLowerCase() == c.toLowerCase();
            return GestureDetector(
              onTap: () => onCityChanged(c),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: isSel ? const Color(0xFF181C2E) : const Color(0xFFF1F3F5),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  c,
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
        const SizedBox(height: 24),
        const Text(
          'Area / Locality',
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
              hintText: 'e.g. Banjara Hills, Indiranagar, Andheri, Danavaipeta',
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
        // Live Radar Info Pill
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
                  'Live Radar: Auto-mapped to $selectedCity coordinates',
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
