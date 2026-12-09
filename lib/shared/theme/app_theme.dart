// ============================================================================
// BloodNorms | shared/theme/app_theme.dart
//
// Application theme configuration.
// Rapido-inspired crisp light theme with Blood Crimson emergency primary,
// Plus Jakarta Sans geometric typography, 1px hairline surfaces, and smooth
// page transitions across all platforms.
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'brand_colors.dart';
import 'brand_typography.dart';

/// Central theme provider for BloodNorms MaterialApp.
class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      primaryColor: BrandColors.primaryAction,
      scaffoldBackgroundColor: BrandColors.surfaceSoft,
      fontFamily: BrandTypography.fontFamily,
      fontFamilyFallback: BrandTypography.fontFallbacks,
      splashFactory: InkRipple.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      cupertinoOverrideTheme: const CupertinoThemeData(
        brightness: Brightness.light,
        primaryColor: BrandColors.primaryAction,
        scaffoldBackgroundColor: BrandColors.surfaceSoft,
      ),
      colorScheme: const ColorScheme.light(
        primary: BrandColors.primaryAction,
        onPrimary: Colors.white,
        primaryContainer: BrandColors.primaryTint,
        onPrimaryContainer: BrandColors.primaryDark,
        secondary: BrandColors.iosBlue,
        onSecondary: Colors.white,
        surface: BrandColors.background,
        onSurface: BrandColors.textPrimary,
        surfaceContainerHighest: BrandColors.surfaceSoft,
        outline: BrandColors.borderSubtle,
        error: BrandColors.statusError,
        onError: Colors.white,
      ),
      iconTheme: const IconThemeData(
        size: 20,
        color: BrandColors.textSecondary,
      ),
      primaryIconTheme: const IconThemeData(
        size: 20,
        color: BrandColors.textSecondary,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(BrandColors.minTouchTarget, BrandColors.minTouchTarget),
          ),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(8)),
          shape: const WidgetStatePropertyAll(CircleBorder()),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return BrandColors.textDisabled;
            }
            if (states.contains(WidgetState.pressed) ||
                states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused)) {
              return BrandColors.primaryAction;
            }
            return BrandColors.textSecondary;
          }),
        ),
      ),
      dividerColor: BrandColors.borderSubtle,
      dividerTheme: const DividerThemeData(
        color: BrandColors.borderSubtle,
        thickness: 1.0,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: BrandColors.primaryAction,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return BrandColors.statusSuccess;
          }
          return BrandColors.surfaceMuted;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return BrandColors.primaryAction;
          }
          return Colors.transparent;
        }),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      cardTheme: CardThemeData(
        color: BrandColors.background,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusCard),
          side: const BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: BrandColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusDialog),
          side: const BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: BrandColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusInput),
          side: const BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: BrandColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: BrandColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: BrandColors.borderStrong,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(BrandColors.radiusDialog),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: BrandColors.brandInk,
        contentTextStyle: BrandTypography.body(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusButton),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: BrandColors.surfaceSoft,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusInput),
          borderSide: const BorderSide(
            color: BrandColors.borderSubtle,
            width: 1.0,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusInput),
          borderSide: const BorderSide(
            color: BrandColors.borderSubtle,
            width: 1.0,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusInput),
          borderSide: const BorderSide(
            color: BrandColors.primaryAction,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusInput),
          borderSide: const BorderSide(
            color: BrandColors.statusError,
            width: 1.2,
          ),
        ),
        hintStyle: BrandTypography.body(color: BrandColors.textMuted),
        labelStyle: BrandTypography.label(color: BrandColors.textSecondary),
      ),
    );
  }

  // Pure light theme only — dark mode variants strictly removed
  static ThemeData get darkTheme => lightTheme;
}
