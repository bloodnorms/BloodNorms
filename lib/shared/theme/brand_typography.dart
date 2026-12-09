// ============================================================================
// BloodNorms | shared/theme/brand_typography.dart
//
// Rapido-inspired geometric Plus Jakarta Sans typography hierarchy for instant
// scannability in emergencies, crisp bold headings, and tabular numbers.
// ============================================================================

import 'package:flutter/material.dart';
import 'brand_colors.dart';

/// Central typography hierarchy for BloodNorms.
class BrandTypography {
  static const String fontFamily = 'Plus Jakarta Sans';
  static const List<String> fontFallbacks = [
    'Inter',
    'Poppins',
    '.AppleSystemUIFont',
    'SF Pro Display',
    '-apple-system',
    'BlinkMacSystemFont',
    'Segoe UI',
    'Roboto',
    'Noto Sans',
    'Noto Sans Telugu',
    'Noto Sans Devanagari',
    'sans-serif',
  ];

  // --- Core Rapido-Inspired Geometric Scale ---
  static TextStyle display({Color color = BrandColors.textPrimary}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 27,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        height: 1.15,
        color: color,
      );

  static TextStyle headline({Color color = BrandColors.textPrimary}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        height: 1.22,
        color: color,
      );

  static TextStyle title({Color color = BrandColors.textPrimary}) => TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.25,
    height: 1.3,
    color: color,
  );

  static TextStyle bodyLarge({Color color = BrandColors.textPrimary}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 15.5,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.1,
        height: 1.42,
        color: color,
      );

  static TextStyle body({Color color = BrandColors.textPrimary}) => TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
    color: color,
  );

  static TextStyle fieldLabel({Color color = BrandColors.textPrimary}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        height: 1.3,
        color: color,
      );

  static TextStyle label({Color color = BrandColors.textSecondary}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.33,
        color: color,
      );

  static TextStyle sectionHeader({Color color = BrandColors.textMuted}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.7,
        height: 1.3,
        color: color,
      );

  static TextStyle metric({
    Color color = BrandColors.textPrimary,
    double fontSize = 24,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: fontSize,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    height: 1.12,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color,
  );

  static TextStyle mono({Color color = BrandColors.textPrimary}) => TextStyle(
    fontFamily: 'JetBrains Mono',
    fontFamilyFallback: const [
      'SF Mono',
      'ui-monospace',
      'Menlo',
      'Consolas',
      'monospace',
    ],
    fontSize: 13,
    fontWeight: FontWeight.w600,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color,
  );

  // --- Backward-Compatible Aliases ---
  static TextStyle titleHero({Color color = BrandColors.textPrimary}) =>
      display(color: color);
  static TextStyle title1({Color color = BrandColors.textPrimary}) =>
      headline(color: color);
  static TextStyle title2({Color color = BrandColors.textPrimary}) =>
      title(color: color);
  static TextStyle title3({Color color = BrandColors.textPrimary}) => TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 15.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: color,
  );
  static TextStyle button({Color color = Colors.white}) => TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.15,
    color: color,
  );
  static TextStyle subhead({Color color = BrandColors.textSecondary}) =>
      body(color: color);
  static TextStyle caption({Color color = BrandColors.textSecondary}) =>
      label(color: color);
  static TextStyle numberHero({Color color = BrandColors.textPrimary}) =>
      metric(color: color, fontSize: 28);
}

/// Backward compatibility alias for existing code.
typedef DuoTypography = BrandTypography;
