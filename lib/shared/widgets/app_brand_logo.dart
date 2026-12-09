// ============================================================================
// BloodNorms | app_brand_logo.dart
// Reusable in-app EMGNCY logo badge rendered from assets/branding/EMGNCY.png
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../theme/brand_colors.dart';

class AppBrandLogo extends StatelessWidget {
  final double size;
  final double borderRadius;
  final bool showBorder;

  const AppBrandLogo({
    super.key,
    this.size = 32,
    this.borderRadius = 8,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all((size * 0.08).clamp(1.5, 4.0)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder
            ? Border.all(color: BrandColors.borderSubtle, width: 1.0)
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          (borderRadius - 2).clamp(2.0, 12.0),
        ),
        child: Image.asset(
          AppConstants.brandLogoAsset,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          semanticLabel: 'EMGNCY Application Logo',
          errorBuilder: (_, _, _) => Icon(
            Iconsax.drop,
            color: BrandColors.statusError,
            size: size * 0.65,
          ),
        ),
      ),
    );
  }
}
