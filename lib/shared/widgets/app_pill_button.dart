// ============================================================================
// BloodNorms | shared/widgets/app_pill_button.dart
//
// Tactile, iOS-inspired crimson action button with press feedback.
// Primary medical crimson, secondary white outlined, tonal rose, destructive.
// Adheres strictly to the 44px minimum tap target constraint.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

enum AppPillButtonVariant { primary, secondary, tonal, destructive, text }

/// Tactile, accessible iOS-style pill-shaped button.
class AppPillButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppPillButtonVariant variant;
  final bool isLoading;
  final bool isFullWidth;
  final double height;
  final double? borderRadius;

  const AppPillButton({
    super.key,
    String? label,
    String? text,
    required this.onPressed,
    this.icon,
    this.variant = AppPillButtonVariant.primary,
    this.isLoading = false,
    this.isFullWidth = false,
    this.height = 46.0,
    this.borderRadius,
  }) : label = label ?? text ?? '';

  @override
  State<AppPillButton> createState() => _AppPillButtonState();
}

class _AppPillButtonState extends State<AppPillButton> {
  bool _isPressed = false;

  Color _getBackgroundColor() {
    if (widget.onPressed == null) return BrandColors.surfaceMuted;
    switch (widget.variant) {
      case AppPillButtonVariant.primary:
        return BrandColors.primaryAction;
      case AppPillButtonVariant.secondary:
        return BrandColors.background;
      case AppPillButtonVariant.tonal:
        return BrandColors.primaryTint;
      case AppPillButtonVariant.destructive:
        return BrandColors.statusErrorTint;
      case AppPillButtonVariant.text:
        return Colors.transparent;
    }
  }

  Color _getTextColor() {
    if (widget.onPressed == null) return BrandColors.textDisabled;
    switch (widget.variant) {
      case AppPillButtonVariant.primary:
        return Colors.white;
      case AppPillButtonVariant.secondary:
        return BrandColors.textPrimary;
      case AppPillButtonVariant.tonal:
        return BrandColors.primaryDark;
      case AppPillButtonVariant.destructive:
        return BrandColors.statusError;
      case AppPillButtonVariant.text:
        return BrandColors.primaryAction;
    }
  }

  BorderSide _getBorderSide() {
    if (widget.onPressed == null) return BorderSide.none;
    if (widget.variant == AppPillButtonVariant.secondary) {
      return const BorderSide(color: BrandColors.borderSubtle, width: 1.0);
    }
    if (widget.variant == AppPillButtonVariant.tonal ||
        widget.variant == AppPillButtonVariant.destructive) {
      return const BorderSide(color: BrandColors.primaryBorderTint, width: 1.0);
    }
    return BorderSide.none;
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = _getBackgroundColor();
    final textColor = _getTextColor();
    final borderSide = _getBorderSide();

    final content = Row(
      mainAxisSize: widget.isFullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.isLoading) ...[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2.0,
              valueColor: AlwaysStoppedAnimation<Color>(textColor),
            ),
          ),
          const SizedBox(width: 8),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 18, color: textColor),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrandTypography.button(
              color: textColor,
            ).copyWith(fontSize: 15),
          ),
        ),
      ],
    );

    final effectiveHeight = widget.height < BrandColors.minTouchTarget
        ? BrandColors.minTouchTarget
        : widget.height;

    final effectiveRadius = widget.borderRadius ?? BrandColors.radiusPill;

    return AnimatedScale(
      scale: _isPressed ? 0.97 : 1.0,
      duration: BrandColors.motionFast,
      curve: Curves.easeOutCubic,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(effectiveRadius),
          boxShadow:
              widget.variant == AppPillButtonVariant.primary &&
                  widget.onPressed != null &&
                  !widget.isLoading
              ? BrandColors.shadowCrimson
              : null,
        ),
        child: Material(
          color: bgColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(effectiveRadius),
            side: borderSide,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(effectiveRadius),
            onTap: widget.isLoading
                ? null
                : () {
                    if (widget.onPressed != null) {
                      HapticFeedback.lightImpact();
                      widget.onPressed!();
                    }
                  },
            onHighlightChanged: (pressed) {
              if (mounted) setState(() => _isPressed = pressed);
            },
            child: Container(
              height: effectiveHeight,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.center,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
