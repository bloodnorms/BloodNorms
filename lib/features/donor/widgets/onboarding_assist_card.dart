// ============================================================================
// BloodNorms | onboarding_assist_card.dart
// iOS Crimson assist card with soft red badge and 18dp grouped styling
// ============================================================================

import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class Md3AssistCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String? badgeText;
  final Color? iconColor;

  const Md3AssistCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.badgeText,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = iconColor ?? BrandColors.primaryAction;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: BrandColors.primaryTint,
              borderRadius: BorderRadius.circular(BrandColors.radiusInput),
              border: Border.all(color: BrandColors.primaryBorderTint),
            ),
            child: Icon(icon, size: 22, color: effectiveColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: BrandTypography.title3(
                          color: BrandColors.textPrimary,
                        ),
                      ),
                    ),
                    if (badgeText != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: BrandColors.primaryTint,
                          borderRadius: BorderRadius.circular(
                            BrandColors.radiusPill,
                          ),
                        ),
                        child: Text(
                          badgeText!,
                          style: const TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: BrandColors.primaryAction,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: BrandTypography.caption(
                    color: BrandColors.textSecondary,
                  ).copyWith(fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
