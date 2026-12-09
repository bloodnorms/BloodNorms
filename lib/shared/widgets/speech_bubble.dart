// ============================================================================
// BloodNorms | speech_bubble.dart
// Clean iOS contextual prompt and helper banner with vector icon badge
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';
import 'rapido_motion.dart';

class SpeechBubble extends StatelessWidget {
  final String text;
  final String? emoji;
  final IconData icon;
  final Color iconColor;
  final Color badgeBgColor;

  const SpeechBubble({
    super.key,
    required this.text,
    this.emoji,
    this.icon = Iconsax.drop3,
    this.iconColor = BrandColors.primaryAction,
    this.badgeBgColor = BrandColors.primaryTint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          RapidoIconBadge(
            icon: icon,
            iconColor: iconColor,
            bgColor: badgeBgColor,
            borderColor: BrandColors.primaryBorderTint,
            size: 38,
            iconSize: 19,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: BrandTypography.body(color: BrandColors.brandInk),
            ),
          ),
        ],
      ),
    );
  }
}

/// Backward compatibility alias
typedef DuoSpeechBubble = SpeechBubble;
