// ============================================================================
// BloodNorms | shared/theme/brand_colors.dart
//
// Core design tokens: Rapido-inspired crisp high-contrast light palette with
// BloodNorms Medical Crimson primary identity, flat 1px bordered surfaces,
// soft-tinted squircle icon badges, and WCAG AA accessible typography colors.
// ============================================================================

import 'package:flutter/material.dart';

/// Central design tokens and color definitions for BloodNorms.
class BrandColors {
  // --- Rapido-Style Crisp Surface Hierarchy ---
  static const Color background = Color(0xFFFFFFFF);
  static const Color surfaceSoft = Color(0xFFF5F6F8); // Crisp Rapido canvas
  static const Color surfaceSubtle = Color(0xFFF9FAFB);
  static const Color surfaceMuted = Color(0xFFECEEF2);
  static const Color borderSubtle = Color(0xFFE5E7EB);
  static const Color borderStrong = Color(0xFFD1D5DB);

  // --- Medical Crimson Primary & Rose Tints ---
  static const Color primaryAction = Color(0xFFD92D20); // Blood Crimson
  static const Color primaryDark = Color(0xFFB42318); // Deep Crimson
  static const Color primaryTint = Color(0xFFFFF1F2); // Soft Rose Tint
  static const Color primaryBorderTint = Color(0xFFFECDD3);

  // --- Complementary High-Contrast Rapido & Semantic Accents ---
  static const Color brandInk = Color(0xFF111827); // Deep Charcoal CTA / Ink
  static const Color accent = primaryAction;
  static const Color accentTint = primaryTint;
  static const Color iosBlue = Color(0xFF0A66FF);
  static const Color iosBlueTint = Color(0xFFEFF6FF);
  static const Color iosPurple = Color(0xFF7C3AED);
  static const Color iosPurpleTint = Color(0xFFF5F3FF);
  static const Color rapidoAmber = Color(0xFFFFCA20);
  static const Color rapidoAmberTint = Color(0xFFFEF3C7);

  // --- Semantic Status Tokens (Color + Tint) ---
  static const Color statusSuccess = Color(0xFF15803D);
  static const Color statusSuccessTint = Color(0xFFECFDF5);
  static const Color statusWarning = Color(0xFFB45309);
  static const Color statusWarningTint = Color(0xFFFFFBEB);
  static const Color statusError = Color(0xFFD92D20);
  static const Color statusErrorTint = Color(0xFFFFF1F2);

  // --- Standardized Typography Colors (WCAG AA compliant) ---
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color textDisabled = Color(0xFF9CA3AF);
  static const Color surfaceDisabled = Color(0xFFF3F4F6);

  // --- Shape & Geometry Tokens ---
  static const double radiusPill = 999.0;
  static const double radiusCard = 18.0;
  static const double radiusButton = 999.0;
  static const double radiusInput = 14.0;
  static const double radiusSmall = 12.0;
  static const double radiusBadge = 12.0;
  static const double radiusDialog = 24.0;
  static const double minTouchTarget = 44.0;

  // --- Motion Timing Tokens ---
  static const Duration motionFast = Duration(milliseconds: 120);
  static const Duration motionBase = Duration(milliseconds: 220);
  static const Duration motionSlow = Duration(milliseconds: 320);

  // --- Subtle Rapido-Style Elevations ---
  static const List<BoxShadow> shadowFloating = [
    BoxShadow(
      color: Color(0x14000000),
      blurRadius: 14,
      offset: Offset(0, 4),
    ),
  ];
  static const List<BoxShadow> shadowCardHover = [
    BoxShadow(
      color: Color(0x10000000),
      blurRadius: 10,
      offset: Offset(0, 2),
    ),
  ];
  static const List<BoxShadow> shadowSubtle = [
    BoxShadow(
      color: Color(0x0A000000),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];
  static const List<BoxShadow> shadowCrimson = [
    BoxShadow(
      color: Color(0x33D92D20),
      blurRadius: 14,
      offset: Offset(0, 5),
    ),
  ];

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
  static const Color greenShadow = Color(0xFF166534);
  static const Color greenTint = statusSuccessTint;
  static const Color whatsApp = Color(0xFF25D366);
  static const Color whatsAppShadow = Color(0xFF1EAD52);
  static const double bevelHeight = 1.0;
}

/// Backward compatibility alias for existing code.
typedef DuoColors = BrandColors;
