// ============================================================================
// BloodNorms | location_search_header.dart
// Search bar and quick landmark chips for the location picker
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_text_field.dart';

class LocationSearchHeader extends StatelessWidget {
  final TextEditingController searchController;
  final String hintText;
  final List<Map<String, dynamic>> quickLocations;
  final ValueChanged<String> onSearchSubmitted;
  final ValueChanged<Map<String, dynamic>> onSelectQuickLocation;

  const LocationSearchHeader({
    super.key,
    required this.searchController,
    required this.hintText,
    required this.quickLocations,
    required this.onSearchSubmitted,
    required this.onSelectQuickLocation,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: BrandColors.background,
        border: Border(
          bottom: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          AppTextField(
            controller: searchController,
            hintText: hintText,
            prefixIcon: Iconsax.search_normal_1,
            suffix: IconButton(
              icon: const Icon(
                Iconsax.arrow_right_3,
                color: BrandColors.primaryAction,
              ),
              onPressed: () => onSearchSubmitted(searchController.text),
            ),
            onSubmitted: (val) => onSearchSubmitted(val),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: quickLocations.map((q) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => onSelectQuickLocation(q),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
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
                        q['name'],
                        style: const TextStyle(
                          fontFamily: BrandTypography.fontFamily,
                          color: BrandColors.brandInk,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
