// ============================================================================
// BloodNorms | blood_component_sheet.dart
// Modal picker allowing requesters to select Whole Blood, Red Cells, Platelets, etc.
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

void showBloodComponentPickerSheet({
  required BuildContext context,
  required BloodComponentType selectedComponent,
  required ValueChanged<BloodComponentType> onSelected,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: BrandColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Component',
              style: BrandTypography.title2(color: BrandColors.textPrimary),
            ),
            const SizedBox(height: 16),
            ...BloodComponentType.values.map((c) {
              final isSel = c == selectedComponent;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isSel
                        ? BrandColors.primaryTint
                        : BrandColors.surfaceSoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSel
                          ? BrandColors.primaryBorderTint
                          : BrandColors.borderSubtle,
                    ),
                  ),
                  child: Icon(
                    isSel ? Iconsax.drop : Iconsax.drop,
                    size: 18,
                    color: isSel
                        ? BrandColors.primaryAction
                        : BrandColors.textSecondary,
                  ),
                ),
                title: Text(
                  c.label,
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                    color: isSel
                        ? BrandColors.primaryAction
                        : BrandColors.textPrimary,
                  ),
                ),
                trailing: isSel
                    ? const Icon(
                        Iconsax.tick_circle,
                        color: BrandColors.primaryAction,
                      )
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  onSelected(c);
                },
              );
            }),
          ],
        ),
      ),
    ),
  );
}
