// ============================================================================
// BloodNorms | shared/theme/brand_typography.dart
//
// Apple HIG / SF Pro-inspired typography hierarchy for crisp legibility,
// tight tracking on display headings, and tabular numeric metrics.
// ============================================================================

import 'package:flutter/material.dart';
import 'brand_colors.dart';

/// Central typography hierarchy for BloodNorms.
class BrandTypography {
  static const String fontFamily = 'SF Pro Text';
  static const List<String> fontFallbacks = [
    '.AppleSystemUIFont',
    'SF Pro Display',
    '-apple-system',
    'BlinkMacSystemFont',
    'Plus Jakarta Sans',
    'Segoe UI',
    'Roboto',
    'Noto Sans',
    'Noto Sans Telugu',
    'Noto Sans Devanagari',
    'sans-serif',
  ];

  // --- Core Apple HIG-Inspired Scale ---
  static TextStyle display({Color color = BrandColors.textPrimary}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 1.18,
        color: color,
      );

  static TextStyle headline({Color color = BrandColors.textPrimary}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.25,
        color: color,
      );

  static TextStyle title({Color color = BrandColors.textPrimary}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.32,
        color: color,
      );

  static TextStyle bodyLarge({Color color = BrandColors.textPrimary}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.1,
        height: 1.42,
        color: color,
      );

  static TextStyle body({Color color = BrandColors.textPrimary}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.42,
        color: color,
      );

  static TextStyle fieldLabel({Color color = BrandColors.textPrimary}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.05,
        height: 1.3,
        color: color,
      );

  static TextStyle label({Color color = BrandColors.textSecondary}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.33,
        color: color,
      );

  static TextStyle sectionHeader({Color color = BrandColors.textSecondary}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        height: 1.3,
        color: color,
      );

  static TextStyle metric({
    Color color = BrandColors.textPrimary,
    double fontSize = 24,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.15,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: color,
      );

  static TextStyle mono({Color color = BrandColors.textPrimary}) => TextStyle(
        fontFamily: 'SF Mono',
        fontFamilyFallback: const ['ui-monospace', 'Menlo', 'Consolas', 'monospace'],
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: color,
      );

  // --- Backward-Compatible Aliases ---
  static TextStyle titleHero({Color color = BrandColors.textPrimary}) => display(color: color);
  static TextStyle title1({Color color = BrandColors.textPrimary}) => headline(color: color);
  static TextStyle title2({Color color = BrandColors.textPrimary}) => title(color: color);
  static TextStyle title3({Color color = BrandColors.textPrimary}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: color,
      );
  static TextStyle button({Color color = Colors.white}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: color,
      );
  static TextStyle subhead({Color color = BrandColors.textSecondary}) => body(color: color);
  static TextStyle caption({Color color = BrandColors.textSecondary}) => label(color: color);
  static TextStyle numberHero({Color color = BrandColors.textPrimary}) =>
      metric(color: color, fontSize: 28);
}

/// Backward compatibility alias for existing code.
typedef DuoTypography = BrandTypography;
