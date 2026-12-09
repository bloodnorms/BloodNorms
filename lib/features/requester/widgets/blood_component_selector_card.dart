// ============================================================================
// BloodNorms | blood_component_selector_card.dart
// Interactive card triggering blood component bottom sheet picker
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/rapido_motion.dart';

class BloodComponentSelectorCard extends StatelessWidget {
  final BloodComponentType component;
  final VoidCallback onTap;

  const BloodComponentSelectorCard({
    super.key,
    required this.component,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return RapidoTapBounce(
      scaleDown: 0.98,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: BrandColors.background,
          borderRadius: BorderRadius.circular(BrandColors.radiusCard),
          border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
          boxShadow: BrandColors.shadowSubtle,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const RapidoIconBadge(
                  icon: Iconsax.drop3,
                  iconColor: BrandColors.statusError,
                  bgColor: BrandColors.statusErrorTint,
                  size: 38,
                  iconSize: 20,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Text(
                  component.label,
                  style: const TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: BrandColors.brandInk,
                  ),
                ),
              ],
            ),
            const Icon(
              Iconsax.arrow_down_1,
              size: 20,
              color: BrandColors.brandInk,
            ),
          ],
        ),
      ),
    );
  }
}
