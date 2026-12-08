// ============================================================================
// BloodNorms | speech_bubble.dart
// Clean iOS contextual prompt and helper banner with vector icon badge
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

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
    this.icon = CupertinoIcons.drop_fill,
    this.iconColor = BrandColors.primaryAction,
    this.badgeBgColor = BrandColors.primaryTint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: badgeBgColor,
              shape: BoxShape.circle,
              border: Border.all(color: BrandColors.primaryBorderTint, width: 1.0),
            ),
            child: Center(
              child: Icon(icon, size: 19, color: iconColor),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: BrandTypography.body(color: BrandColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Backward compatibility alias
typedef DuoSpeechBubble = SpeechBubble;
