// ============================================================================
// BloodNorms | shared/theme/brand_colors.dart
//
// Core design tokens: Apple iOS / Cupertino-inspired light palette with
// BloodNorms Medical Crimson primary identity, grouped surfaces, subtle 1px
// hairlines, tactile corners, and high-contrast WCAG AA typography colors.
// ============================================================================

import 'package:flutter/material.dart';

/// Central design tokens and color definitions for BloodNorms.
class BrandColors {
  // --- iOS Grouped Surface Hierarchy ---
  static const Color background = Color(0xFFFFFFFF);
  static const Color surfaceSoft = Color(0xFFF7F8FA); // Clean minimal off-white
  static const Color surfaceSubtle = Color(0xFFF9F9FB);
  static const Color surfaceMuted = Color(0xFFE5E5EA); // iOS systemGray5
  static const Color borderSubtle = Color(0xFFE5E5EA);
  static const Color borderStrong = Color(0xFFC7C7CC); // iOS systemGray3

  // --- Medical Crimson Primary & Rose Tints ---
  static const Color primaryAction = Color(0xFFD92D20); // Blood Crimson
  static const Color primaryDark = Color(0xFFB42318); // Deep Crimson
  static const Color primaryTint = Color(0xFFFFF1F2); // Soft Rose Tint
  static const Color primaryBorderTint = Color(0xFFFECDD3);

  // --- Complementary iOS HIG Accent Tokens ---
  static const Color accent = primaryAction;
  static const Color accentTint = primaryTint;
  static const Color iosBlue = Color(0xFF007AFF);
  static const Color iosBlueTint = Color(0xFFEBF5FF);
  static const Color iosPurple = Color(0xFF8944AB);
  static const Color iosPurpleTint = Color(0xFFF5EBFA);

  // --- Semantic Status Tokens (Color + Tint) ---
  static const Color statusSuccess = Color(0xFF1E8E3E);
  static const Color statusSuccessTint = Color(0xFFE6F4EA);
  static const Color statusWarning = Color(0xFFC25E00);
  static const Color statusWarningTint = Color(0xFFFFF4E5);
  static const Color statusError = Color(0xFFD92D20);
  static const Color statusErrorTint = Color(0xFFFFF1F2);

  // --- Standardized Typography Colors (WCAG AA compliant) ---
  static const Color textPrimary = Color(0xFF1C1C1E); // iOS label
  static const Color textSecondary = Color(0xFF636366); // iOS secondaryLabel
  static const Color textMuted = Color(0xFF8E8E93); // iOS systemGray
  static const Color textDisabled = Color(0xFFAEAEB2);
  static const Color surfaceDisabled = Color(0xFFF2F2F7);

  // --- Shape & Geometry Tokens ---
  static const double radiusPill = 999.0;
  static const double radiusCard = 18.0;
  static const double radiusButton = 14.0;
  static const double radiusInput = 12.0;
  static const double radiusSmall = radiusInput;
  static const double radiusDialog = 24.0;
  static const double minTouchTarget = 44.0;

  // --- Flat Rapido-Style Elevations (No Shadows) ---
  static const List<BoxShadow> shadowFloating = [];
  static const List<BoxShadow> shadowCardHover = [];
  static const List<BoxShadow> shadowSubtle = [];
  static const List<BoxShadow> shadowCrimson = [];

  // --- Backward-Compatible Aliases ---
  static const Color surface = background;
  static const Color bg = background;
  static const Color bgGrouped = surfaceSoft;
  static const Color cardBg = background;
  static const Color border = borderSubtle;
  static const Color borderDark = borderStrong;
  static const Color divider = borderSubtle;
  static const Color red = primaryAction;
  static const Color redShadow = primaryDark;
  static const Color redTint = primaryTint;
  static const Color redSurface = primaryTint;
  static const Color green = statusSuccess;
  static const Color greenShadow = Color(0xFF146C2E);
  static const Color greenTint = statusSuccessTint;
  static const Color whatsApp = Color(0xFF25D366);
  static const Color whatsAppShadow = Color(0xFF1EAD52);
  static const double bevelHeight = 1.0;
}

/// Backward compatibility alias for existing code.
typedef DuoColors = BrandColors;
