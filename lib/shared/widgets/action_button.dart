// ============================================================================
// BloodNorms | action_button.dart
// Modern, tactile iOS-inspired crimson action button component
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

export 'hero_emergency_button.dart';
export 'speech_bubble.dart';

enum ActionButtonVariant {
  primary, // Confident crimson primary action
  success, // Done / Accepted
  secondary, // Clean outlined white secondary
  tinted, // Soft rose tint
  destructive, // Caution / Reject
  plain, // Minimal text only
}

class ActionButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final ActionButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final double height;
  final Color? customTint;

  const ActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ActionButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.height = 50.0,
    this.customTint,
  });

  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null && !widget.isLoading;

    Color backgroundColor;
    Color textColor;
    Border? border;
    List<BoxShadow>? shadow;

    switch (widget.variant) {
      case ActionButtonVariant.primary:
        backgroundColor = isEnabled
            ? BrandColors.primaryAction
            : BrandColors.surfaceDisabled;
        textColor = isEnabled ? Colors.white : BrandColors.textDisabled;
        border = null;
        if (isEnabled) shadow = BrandColors.shadowCrimson;
        break;

      case ActionButtonVariant.success:
        backgroundColor = isEnabled
            ? BrandColors.statusSuccess
            : BrandColors.surfaceDisabled;
        textColor = isEnabled ? Colors.white : BrandColors.textDisabled;
        border = null;
        break;

      case ActionButtonVariant.secondary:
        backgroundColor = Colors.white;
        textColor = widget.customTint ?? BrandColors.textPrimary;
        border = Border.all(color: BrandColors.borderSubtle, width: 1.0);
        break;

      case ActionButtonVariant.tinted:
        backgroundColor = widget.customTint != null
            ? widget.customTint!.withValues(alpha: 0.1)
            : BrandColors.primaryTint;
        textColor = widget.customTint ?? BrandColors.primaryDark;
        border = Border.all(
          color: (widget.customTint ?? BrandColors.primaryAction).withValues(
            alpha: 0.2,
          ),
          width: 1.0,
        );
        break;

      case ActionButtonVariant.destructive:
        backgroundColor = BrandColors.statusErrorTint;
        textColor = BrandColors.statusError;
        border = Border.all(color: BrandColors.primaryBorderTint, width: 1.0);
        break;

      case ActionButtonVariant.plain:
        backgroundColor = Colors.transparent;
        textColor = widget.customTint ?? BrandColors.primaryAction;
        border = null;
        break;
    }

    final effectiveHeight = widget.height < BrandColors.minTouchTarget
        ? BrandColors.minTouchTarget
        : widget.height;

    return Semantics(
      button: true,
      enabled: isEnabled,
      label: widget.label,
      child: AnimatedScale(
        duration: BrandColors.motionFast,
        scale: _isPressed ? 0.97 : 1.0,
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(BrandColors.radiusButton),
            onTap: isEnabled
                ? () {
                    HapticFeedback.lightImpact();
                    widget.onPressed?.call();
                  }
                : null,
            onHighlightChanged: (pressed) {
              if (mounted) setState(() => _isPressed = pressed);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              height: effectiveHeight,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: backgroundColor,
                borderRadius: BorderRadius.circular(BrandColors.radiusButton),
                border: border,
                boxShadow: shadow,
              ),
              child: Center(
                child: widget.isLoading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.0,
                          color: textColor,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (widget.icon != null) ...[
                            Icon(widget.icon, size: 18, color: textColor),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: BrandTypography.button(color: textColor),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Backward compatibility alias for existing code.
typedef DuoButton = ActionButton;
typedef DuoButtonVariant = ActionButtonVariant;
