// ============================================================================
// BloodNorms | code_display_dots.dart
// iOS-style 6-digit Code Display Boxes Component with crimson active state
// ============================================================================

import 'package:flutter/material.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

/// 6-digit Code Display Boxes
class DuoCodeDisplayDots extends StatelessWidget {
  final String code;
  final int length;

  const DuoCodeDisplayDots({super.key, required this.code, this.length = 6});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(length, (index) {
        final hasDigit = index < code.length;
        final isNext = index == code.length;
        final digit = hasDigit ? code[index] : '';

        return Flexible(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: 44,
            height: 52,
            decoration: BoxDecoration(
              color: hasDigit
                  ? BrandColors.primaryTint
                  : BrandColors.background,
              borderRadius: BorderRadius.circular(BrandColors.radiusInput),
              border: Border.all(
                color: hasDigit || isNext
                    ? BrandColors.primaryAction
                    : BrandColors.borderSubtle,
                width: hasDigit || isNext ? 1.5 : 1.0,
              ),
            ),
            child: Center(
              child: Text(
                digit,
                style: BrandTypography.metric(
                  color: hasDigit
                      ? BrandColors.primaryDark
                      : BrandColors.textPrimary,
                  fontSize: 22,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

typedef CodeDisplayDots = DuoCodeDisplayDots;
